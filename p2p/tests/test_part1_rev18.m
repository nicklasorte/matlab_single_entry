classdef test_part1_rev18 < matlab.unittest.TestCase
    %TEST_PART1_REV18 Tests for part1_calc_pathloss_clutter2108_dist_max64_rev18 (PLAN_part1_rev17.md).
    %   Synthetic location folders in Kansas, no link data. Real-ITM tests
    %   use matlab_itm (terrain cached after the first run). Stub tests put
    %   a stub itm_p2p_mechanism_rev1 first on the path (free-space loss plus
    %   offsets, a call counter, a planned failure), run serially, and need
    %   no terrain. SEADLib and pool cases are filtered when unavailable.
    %   Run with: runtests('test_part1_rev18')

    properties (Constant)
        Names = ["reliability", "confidence", "FreqMHz", "Tpol", "grid_spacing", "mitigation_dB", ...
            "tx_height_m", "bs_eirp_reductions", "sim_scale_factor", "tf_clutter", "max_itm_dist_km"]
        Rx = [38.50 -98.50 30]
        % Five base stations, about 5 to 25 km from the receiver, 25 m high
        Bs = [38.55 -98.45 25; 38.60 -98.55 25; 38.42 -98.38 25; 38.65 -98.35 25; 38.30 -98.60 25]
        SimNumber = 41
    end

    properties
        Tmp
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("itm:validity:Distance"));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
        end
    end

    methods
        function v = defaults(~)
            v = struct(reliability=50, confidence=50, FreqMHz=7125, Tpol=1, grid_spacing=20, mitigation_dB=0, ...
                tx_height_m=25, bs_eirp_reductions=62.5, sim_scale_factor=2, tf_clutter=0, max_itm_dist_km=500);
        end

        function L = loc(tc, label, varargin)
            % One location: name-value overrides of the row (or of rx, bs,
            % make_folder, write_bs, pp_file); part 0's files match the row
            L = struct(label=string(label), row=tc.defaults(), rx=tc.Rx, pp_file=[], bs=tc.Bs, ...
                make_folder=true, write_bs=true);
            for k = 1:2:numel(varargin)
                if isfield(L, varargin{k})
                    L.(varargin{k}) = varargin{k + 1};
                else
                    L.row.(varargin{k}) = varargin{k + 1};
                end
            end
            if isempty(L.pp_file)
                L.pp_file = L.rx;
            end
        end

        function [rev, csd] = make_rev(tc, locs, opts)
            % A Rev folder as part 0 rev13 leaves it: per location
            % _sim_inputs.mat (sim_inputs, part0_row, part0_rev), the points,
            % _base_protection_pts.mat, and part 0's marker (saved last)
            arguments
                tc
                locs struct
                opts.rev_reliability double = 50
                opts.name string = "Rev41"
            end
            rev = fullfile(tc.Tmp, opts.name);
            mkdir(rev);
            d = tc.defaults();
            d.reliability = opts.rev_reliability;
            for n = tc.Names
                S = struct(); S.(n) = d.(n);
                save(fullfile(rev, n + ".mat"), "-struct", "S");
            end
            hdr = [{'data_label1'}, cellstr(tc.Names), {'base_protection_pts'}];
            csd = hdr;
            for k = 1:numel(locs)
                L = locs(k);
                row = [{char(L.label)}, cellfun(@(n) L.row.(n), cellstr(tc.Names), UniformOutput=false), {L.rx}];
                csd(end + 1, :) = row; %#ok<AGROW>
                if L.make_folder
                    tc.write_part0(rev, L.label, row, hdr, L.bs, L.pp_file, L.write_bs);
                end
            end
        end

        function write_part0(tc, rev, label, row, hdr, bs, pp, write_bs)
            f = fullfile(rev, label);
            sim = tc.sim_of(rev);
            if ~isfolder(f), mkdir(f); end
            sim_inputs = location_sim_inputs_rev2(1, row, hdr.', struct()); %#ok<NASGU>
            part0_row = row; part0_rev = 'rev13'; %#ok<NASGU>
            save(fullfile(f, label + "_sim_inputs.mat"), "sim_inputs", "part0_row", "part0_rev");
            if write_bs
                sim_array_list_bs = [bs, repmat(62.5, size(bs, 1), 1), (1:size(bs, 1)).']; %#ok<NASGU>
                save(fullfile(f, label + "_sim_array_list_bs.mat"), "sim_array_list_bs");
            end
            base_protection_pts = pp; %#ok<NASGU>
            save(fullfile(f, label + "_base_protection_pts.mat"), "base_protection_pts");
            comp_list = NaN(1); %#ok<NASGU>
            save(fullfile(f, label + "_file_" + sim + "_grid_points_status.mat"), "comp_list");
        end

        function n = sim_of(~, rev)
            % Part 0 and part 1 name files by the Rev folder's number
            [~, name] = fileparts(string(rev));
            n = str2double(extractAfter(name, "Rev"));
        end

        function run_part1(~, rev, csd, varargin)
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 0, varargin{:});
        end

        function id = failure_id(tc, rev, csd, label)
            % Run, expect p2p:Part1Failed, return the location's recorded error identifier
            tc.verifyError(@() tc.run_part1(rev, csd, 0, 0), "p2p:Part1Failed");
            id = string(load(fullfile(rev, label, label + "_ITM_" + tc.sim_of(rev) + "_error.mat")).part1_error.identifier);
        end

        function v = loadvar(tc, rev, label, prefix, var, point)
            if nargin < 6, point = 1; end
            f = fullfile(rev, label, prefix + "_" + point + "_" + tc.sim_of(rev) + "_" + label + ".mat");
            v = load(f, var).(var);
        end

        function stub(tc, varargin)
            % Stub ITM: free-space loss + offset_db; rows at sentinel_lat get
            % sentinel_loss (absolute) or fspl + sentinel_offset, and
            % sentinel_mode; fail_on_call errors on that call number
            cfg = struct(offset_db=10, sentinel_lat=[], sentinel_loss=NaN, sentinel_offset=NaN, ...
                sentinel_mode=0, fail_on_call=0, count_file=string(fullfile(tc.Tmp, "stub_count.mat")));
            for k = 1:2:numel(varargin)
                cfg.(varargin{k}) = varargin{k + 1};
            end
            folder = fullfile(tc.Tmp, "stub_itm");
            if ~isfolder(folder)
                mkdir(folder);
                writelines([
                    "function [pl, pm] = itm_p2p_mechanism_rev1(bs, rx, rel, ~, f, ~, varargin)"
                    "cfg = load(getenv(""P2P_STUB_CFG""));"
                    "c = struct(calls=0, paths=0);"
                    "if isfile(cfg.count_file), c = load(cfg.count_file); end"
                    "c.calls = c.calls + 1; c.paths = c.paths + size(bs, 1);"
                    "save(cfg.count_file, ""-struct"", ""c"");"
                    "if cfg.fail_on_call == c.calls, error(""stub:fail"", ""planned failure""); end"
                    "d = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid(""km""));"
                    "fspl = 20*log10(max(hypot(d, (bs(:, 3) - rx(3))/1000), 1e-3)) + 20*log10(f) + 32.45;"
                    "pl = repmat(fspl + cfg.offset_db, 1, numel(rel)); pm = zeros(size(bs, 1), 1);"
                    "hit = ismember(round(bs(:, 1)*1e6), round(cfg.sentinel_lat*1e6));"
                    "if ~isnan(cfg.sentinel_loss), pl(hit, :) = cfg.sentinel_loss; end"
                    "if ~isnan(cfg.sentinel_offset), pl(hit, :) = repmat(fspl(hit) + cfg.sentinel_offset, 1, numel(rel)); end"
                    "pm(hit) = cfg.sentinel_mode;"
                    "end"], fullfile(folder, "itm_p2p_mechanism_rev1.m"));
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(folder));
            end
            cfg_file = fullfile(tc.Tmp, "stub_cfg.mat");
            save(cfg_file, "-struct", "cfg");
            tc.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture("P2P_STUB_CFG", cfg_file));
            rehash path
        end

        function c = stub_count(tc)
            f = fullfile(tc.Tmp, "stub_count.mat");
            c = struct(calls=0, paths=0);
            if isfile(f), c = load(f); end
        end

        function reset_count(tc)
            f = fullfile(tc.Tmp, "stub_count.mat");
            if isfile(f), delete(f); end
        end

        function bs = many_bs(~, n)
            % n synthetic base stations 5 to 40 km out, 25 m high (stub tests)
            ang = linspace(0, 360, n + 1).'; ang(end) = [];
            r = 5 + mod((1:n).', 36);
            [la, lo] = reckon(38.5, -98.5, km2deg(r), ang);
            bs = [la, lo, repmat(25, n, 1)];
        end
    end

    methods (Test)
        function folder_waitbar_covers_the_whole_part(tc)
            % One bar for the whole call, one tick per folder, failed and
            % already finished folders included (Nick, 2026-12-22). A stub
            % bar on the path writes down each call.
            tc.stub();
            locs = [tc.loc("LocA"), tc.loc("LocB"), tc.loc("LocC", "make_folder", false)];   % LocC fails
            [rev, csd] = tc.make_rev(locs);
            log = string(fullfile(tc.Tmp, "bar_log.txt"));
            folder = fullfile(tc.Tmp, "stub_bar"); mkdir(folder);
            writelines([
                "function h = p2p_waitbar_rev1(action, varargin)"
                "h = ""itm""; if action == ""start"" && varargin{1} == ""Multi-Folder Pathloss"", h = ""multi""; end"
                "if action ~= ""start"", h = varargin{1}; end"
                "last = """"; if action == ""start"", last = varargin{2} + "" "" + varargin{3}; elseif action == ""tick"", last = string(varargin{2}); end"
                "writelines(h + "" "" + action + "" "" + last, getenv(""P2P_BAR_LOG""), WriteMode=""append"");"
                "end"], fullfile(folder, "p2p_waitbar_rev1.m"));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(folder));
            tc.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture("P2P_BAR_LOG", log));
            rehash path
            tc.verifyError(@() tc.run_part1(rev, csd, 0, 0), "p2p:Part1Failed");
            all_calls = strtrim(readlines(log, EmptyLineRule="skip"));
            tc.verifyEqual([all_calls(1), all_calls(end)], ["multi start 3 0", "multi close"]);   % the outer bar
            tc.verifyEqual(all_calls(startsWith(all_calls, "itm")), ...                            % LocA and LocB: 5 paths, 5 chunks
                repmat(["itm start 5 0"; repmat("itm tick 0", 5, 1); "itm close"], 2, 1));
            bar_calls = @(t) erase(t(startsWith(t, "multi")), "multi ");
            L = bar_calls(all_calls);
            tc.verifyEqual(L(1), "start 3 0");
            tc.verifyEqual(L(end), "close");                   % closed on an error too
            tc.verifyEqual(nnz(startsWith(L, "tick")), 3);
            tc.verifyEqual(L(end - 1), "tick 1");              % one failed folder
            tc.verifyEqual(numel(L), 5);
            % A restart: 2 of 3 folders are finished, so only LocC ticks and
            % the time estimate covers it alone (as rev14 counted folders)
            delete(log);
            tc.verifyError(@() tc.run_part1(rev, csd, 0, 0), "p2p:Part1Failed");
            tc.verifyEqual(bar_calls(strtrim(readlines(log, EmptyLineRule="skip"))), ["start 3 2"; "tick 1"; "close"]);
            % tf_recalc_pathloss = 1 computes every folder again
            delete(log);
            tc.verifyError(@() tc.run_part1(rev, csd, 1, 0), "p2p:Part1Failed");
            L = bar_calls(strtrim(readlines(log, EmptyLineRule="skip")));
            tc.verifyEqual([L(1); string(nnz(startsWith(L, "tick")))], ["start 3 0"; "3"]);
        end

        % ---- inputs from the row ------------------------------------------
        function inputs_from_row_no_leakage(tc)
            % L1: 7125 MHz, 50 %, receive antenna 30 m, no clutter.
            % L2: 7300 MHz, 10 %, receive antenna 60 m, P.2108 clutter.
            [rev, csd] = tc.make_rev([tc.loc("L1"), ...
                tc.loc("L2", "FreqMHz", 7300, "reliability", 10, "tf_clutter", 1, "rx", [38.5 -98.5 60])], rev_reliability=50);
            % K must match the Rev folder (one value each), so L2's 10 % is one value
            tc.run_part1(rev, csd, 0, 0);
            ref1 = itm_p2p_mechanism_rev1(tc.Bs, tc.Rx, 50, 50, 7125, 1, validity="warn");
            ref2 = itm_p2p_mechanism_rev1(tc.Bs, [38.5 -98.5 60], 10, 50, 7300, 1, validity="warn");
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), ref1, AbsTol=1e-9);
            tc.verifyEqual(tc.loadvar(rev, "L2", "ITM_pathloss", "pathloss"), ref2, AbsTol=1e-9);
            tc.verifyEqual(tc.loadvar(rev, "L1", "P2108_clutter_loss", "clutter_loss"), zeros(5, 1));
            d = distance(38.5, -98.5, tc.Bs(:, 1), tc.Bs(:, 2), wgs84Ellipsoid("km"));
            tc.verifyEqual(tc.loadvar(rev, "L2", "P2108_clutter_loss", "clutter_loss"), ...
                p2108_terrestrial_rev1(7.3, d, 10), AbsTol=1e-9);
        end

        function part0_rerun_changes_points(tc)
            % Test 1 (RT-07). A part 0 rerun raises the base stations to 60 m:
            % the row, _sim_inputs.mat, the points, and the marker change together.
            % A rerun without tf_recalc recomputes; the loss equals ITM at 60 m.
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            cache = fullfile(rev, "L1", "L1_array_full_pl_data_ITM_20km.mat");
            array_full_pl_data = 1; save(cache, "array_full_pl_data");
            bs60 = tc.Bs; bs60(:, 3) = 60;
            csd{2, strcmp(csd(1, :), 'tx_height_m')} = 60;
            pause(1.1)
            tc.write_part0(rev, "L1", csd(2, :), csd(1, :), bs60, tc.Rx, true);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), ...
                itm_p2p_mechanism_rev1(bs60, tc.Rx, 50, 50, 7125, 1, validity="warn"), AbsTol=1e-9);
            tc.verifyFalse(isfile(cache), "part 2's cache wasn't deleted");
            % Receive antenna 30 m -> 45 m in the row and the file
            rx45 = [38.5 -98.5 45];
            csd{2, strcmp(csd(1, :), 'base_protection_pts')} = rx45;
            pause(1.1)
            tc.write_part0(rev, "L1", csd(2, :), csd(1, :), bs60, rx45, true);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), ...
                itm_p2p_mechanism_rev1(bs60, rx45, 50, 50, 7125, 1, validity="warn"), AbsTol=1e-9);
        end

        function stops_on_inconsistent_inputs(tc)
            % Test 4: each stops the location with p2p:Part1Inputs
            % (a) the row's receive point changed after part 0 (part0_row old)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            csd{2, strcmp(csd(1, :), 'base_protection_pts')} = [38.5 -98.5 45];
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part1Inputs");
            % (a2) only the row's FreqMHz changed after part 0 (every file
            % agrees with the old row); only the part0_row comparison sees it
            [rev, csd] = tc.make_rev(tc.loc("L1"), name="Rev45");
            csd{2, strcmp(csd(1, :), 'FreqMHz')} = 7300;
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part1Inputs");
            % (b) _base_protection_pts.mat differs from the row
            [rev, csd] = tc.make_rev(tc.loc("L1", "pp_file", [38.5 -98.5 45]), name="Rev42");
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part1Inputs");
            % (c) a sim point's height differs from the row's tx_height_m
            bs = tc.Bs; bs(2, 3) = 30;
            [rev, csd] = tc.make_rev(tc.loc("L1", "bs", bs), name="Rev43");
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part1Inputs");
            % (d) part 0's marker missing, then older than _sim_inputs.mat
            [rev, csd] = tc.make_rev(tc.loc("L1"), name="Rev44");
            marker = fullfile(rev, "L1", "L1_file_44_grid_points_status.mat");
            delete(marker);
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part1Inputs");
            comp_list = NaN(1); save(marker, "comp_list");
            pause(1.1)
            S = load(fullfile(rev, "L1", "L1_sim_inputs.mat")); save(fullfile(rev, "L1", "L1_sim_inputs.mat"), "-struct", "S");
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part1Inputs");
        end

        % ---- result checks (stub ITM) -------------------------------------
        function sentinels_rejected_on_matlab_itm(tc)
            % Test 5 (RT-09; Nick, 2026-12-23): 9999 dB, more, and mode 999 or 333 for one path each stop the location
            for c = {{"sentinel_loss", 9999}, {"sentinel_loss", 12000}, {"sentinel_mode", 333}, {"sentinel_mode", 999}}
                tc.reset_count();
                tc.stub("sentinel_lat", tc.Bs(3, 1), c{1}{:});
                [rev, csd] = tc.make_rev(tc.loc("L1"), name="Rev" + randi(1e6));
                tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:ItmEngine");
                tc.verifyFalse(isfile(fullfile(rev, "L1", "ITM_pathloss_1_" + tc.sim_of(rev) + "_L1.mat")), "path loss saved");
            end
        end

        function real_loss_over_1000_db_is_kept(tc)
            % Nick, 2026-12-23: a troposcatter path behind steep terrain came
            % back at about 1017 dB from matlab_itm; only 9999 dB is an error
            tc.stub("sentinel_lat", tc.Bs(3, 1), "sentinel_loss", 1016.6, "sentinel_mode", 10);
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            pl = tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss");
            tc.verifyEqual(pl(3), 1016.6);
        end

        function free_space_floor(tc)
            % Test 6 (RT-12): 6.1 dB below free space stops; 5.9 dB below is kept
            tc.stub("sentinel_lat", tc.Bs(3, 1), "sentinel_offset", -6.1);
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:ItmEngine");
            tc.stub("sentinel_lat", tc.Bs(3, 1), "sentinel_offset", -5.9);
            [rev, csd] = tc.make_rev(tc.loc("L1"), name="Rev42");
            tc.run_part1(rev, csd, 0, 0);
            pl = tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss");
            d = distance(tc.Rx(1), tc.Rx(2), tc.Bs(3, 1), tc.Bs(3, 2), wgs84Ellipsoid("km"));
            fspl = 20*log10(hypot(d, -5/1000)) + 20*log10(7125) + 32.45;   % base station 25 m, receiver 30 m
            tc.verifyEqual(pl(3), fspl - 5.9, AbsTol=1e-9);
        end

        function clutter_percentages(tc)
            % Test 7 (RT-12): reliability [10 50 90], each column equals P.2108 at that percentage
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1", "reliability", [10 50 90], "tf_clutter", 1), rev_reliability=[10 50 90]);
            tc.run_part1(rev, csd, 0, 0);
            c = tc.loadvar(rev, "L1", "P2108_clutter_loss", "clutter_loss");
            d = distance(tc.Rx(1), tc.Rx(2), tc.Bs(:, 1), tc.Bs(:, 2), wgs84Ellipsoid("km"));
            for k = 1:3
                p = [10 50 90];
                tc.verifyEqual(c(:, k), p2108_terrestrial_rev1(7.125, d, p(k)), AbsTol=1e-12);
            end
        end

        % ---- cache ----------------------------------------------------------
        function restart_after_crash(tc)
            % Test 8: 2,500 base stations in 24 chunks (104 or 108 paths); the
            % stub fails on its second call, so one chunk is on disk. The rerun
            % computes only the paths not in that chunk file.
            bs = tc.many_bs(2500);
            tc.stub("fail_on_call", 2);
            [rev, csd] = tc.make_rev(tc.loc("L1", "bs", bs));
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "stub:fail");
            f = dir(fullfile(rev, "L1", "pathloss_*", "chunk_*.mat"));
            tc.verifyNumElements(f, 1);
            stored = size(load(fullfile(f(1).folder, f(1).name)).key, 1);
            tc.verifyTrue(ismember(stored, [104 108]));
            tc.reset_count();
            tc.stub();
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.stub_count().paths, 2500 - stored);
            % Same result as an uninterrupted run in a fresh Rev folder
            [rev2, csd2] = tc.make_rev(tc.loc("L1", "bs", bs), name="Rev42");
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev2, 0, 1, csd2, 0, 0, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), ...
                load(fullfile(rev2, "L1", "ITM_pathloss_1_42_L1.mat")).pathloss, AbsTol=1e-12);
        end

        function fewer_receive_points(tc)
            % Test 9: two receive points, then one; point 2's files are deleted
            tc.stub();
            rx2 = [38.5 -98.5 30; 38.52 -98.48 30];
            [rev, csd] = tc.make_rev(tc.loc("L1", "rx", rx2));
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyTrue(isfile(fullfile(rev, "L1", "ITM_pathloss_2_41_L1.mat")));
            csd{2, strcmp(csd(1, :), 'base_protection_pts')} = rx2(1, :);
            pause(1.1)
            tc.write_part0(rev, "L1", csd(2, :), csd(1, :), tc.Bs, rx2(1, :), true);
            tc.run_part1(rev, csd, 0, 0);
            for pre = ["ITM_pathloss", "ITM_prop_mode", "P2108_clutter_loss"]
                tc.verifyFalse(isfile(fullfile(rev, "L1", pre + "_2_41_L1.mat")), pre + " for point 2 left behind");
            end
        end

        function cache_scope(tc)
            % Test 10: the cache lives in the location folder; locations don't
            % share it; a new FreqMHz starts a new cache; a moved point is the
            % only path recomputed
            tc.stub();
            [rev, csd] = tc.make_rev([tc.loc("L1"), tc.loc("L2")]);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEmpty(dir(fullfile(rev, "pathloss_*")), "a cache in the Rev folder");
            for lab = ["L1", "L2"]
                tc.verifyNotEmpty(dir(fullfile(rev, lab, "pathloss_*", "*.mat")), lab + " has no cache");
            end
            tc.verifyEqual(tc.stub_count().paths, 10);       % 5 paths each, nothing shared
            % Move base station 4 of L1 (part 0 rerun): one path computed
            tc.reset_count();
            bs = tc.Bs; bs(4, 1:2) = [38.66 -98.34];
            pause(1.1)
            tc.write_part0(rev, "L1", csd(2, :), csd(1, :), bs, tc.Rx, true);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.stub_count().paths, 1);
            % New FreqMHz for L1: a second cache folder
            csd{2, strcmp(csd(1, :), 'FreqMHz')} = 7300;
            pause(1.1)
            tc.write_part0(rev, "L1", csd(2, :), csd(1, :), bs, tc.Rx, true);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(numel(dir(fullfile(rev, "L1", "pathloss_*"))), 2);
        end

        function engine_in_cache_name(tc)
            % The engine is in the cache settings, so SEADLib and matlab_itm
            % never share a cache file. Without SEADLib, the tf_itm_dll = 1
            % run fails, but the cache has already made its settings folder.
            tc.assumeFalse(ispc && isfile(fullfile("C:\USGS", "SEADLib.dll")), "Runs where SEADLib isn't installed");
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);                                   % matlab_itm
            tc.verifyError(@() part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 1, 0, 0), "p2p:Part1Failed");
            tc.verifyEqual(numel(dir(fullfile(rev, "L1", "pathloss_*"))), 2, "both engines used one cache folder");
        end

        % ---- carried over from rev16 ---------------------------------------
        function contract_with_part2(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            f = fullfile(rev, "L1");
            S = load(fullfile(f, "ITM_pathloss_1_41_L1.mat")); tc.verifyEqual(sort(fieldnames(S)), sort({'pathloss'; 'part1_digest'})); tc.verifySize(S.pathloss, [5 1]);
            S = load(fullfile(f, "ITM_prop_mode_1_41_L1.mat")); tc.verifyEqual(sort(fieldnames(S)), sort({'prop_mode'; 'part1_digest'})); tc.verifySize(S.prop_mode, [5 1]);
            tc.verifyTrue(all(ismember(S.prop_mode, [0 5 6 9 10])));
            S = load(fullfile(f, "P2108_clutter_loss_1_41_L1.mat")); tc.verifyEqual(sort(fieldnames(S)), sort({'clutter_loss'; 'part1_digest'})); tc.verifySize(S.clutter_loss, [5 1]);
            tc.verifyTrue(isfile(fullfile(f, "L1_ITM_41_dll_status.mat")));
            tc.verifyTrue(isfile(fullfile(f, "L1_ITM_41_part1_inputs.mat")));
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(f));
            bs = load("L1_sim_array_list_bs.mat").sim_array_list_bs;
            [pl, pm] = load_full_pathloss_info_multi_rel_rev3(1, 'L1', 'ITM', 20, 1, tc.Rx, bs, 41, 0, 50);
            tc.verifyEqual(pl, load("ITM_pathloss_1_41_L1.mat").pathloss, AbsTol=1e-9);
            tc.verifySize(pm, [5 1]);
        end

        function multiple_reliabilities(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1", "reliability", [10 50 90], "tf_clutter", 1), rev_reliability=[10 50 90]);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), ...
                itm_p2p_mechanism_rev1(tc.Bs, tc.Rx, [10 50 90], 50, 7125, 1, validity="warn"), AbsTol=1e-9);
            tc.verifySize(tc.loadvar(rev, "L1", "P2108_clutter_loss", "clutter_loss"), [5 3]);
        end

        function reliability_length_must_match_rev(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1", "reliability", [10 50 90]));
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part1Inputs");
            tc.verifyFalse(isfile(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat")));
        end

        function engine_switch(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.verifyError(@() part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 2, 0, 0), "p2p:ItmEngine");
        end

        function seadlib_engine(tc)
            tc.assumeTrue(ispc && isfile(fullfile("C:\USGS", "SEADLib.dll")), "SEADLib needs Windows and C:\USGS");
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 1, 0, 0);
            pl = tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss");
            tc.verifyTrue(all(isfinite(pl) & pl < 9999));
        end

        function clutter_under_250_m(tc)
            bs = [tc.Bs; tc.Rx(1) + 0.0009, tc.Rx(2), 25];   % about 0.1 km away: 0 dB
            [rev, csd] = tc.make_rev(tc.loc("L1", "tf_clutter", 1, "bs", bs));
            tc.run_part1(rev, csd, 0, 0);
            c = tc.loadvar(rev, "L1", "P2108_clutter_loss", "clutter_loss");
            tc.verifyEqual(c(6), 0);
            tc.verifyTrue(all(c(1:5) > 0));
        end

        function small_and_empty(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1", "bs", tc.Bs(1, :)));
            tc.run_part1(rev, csd, 0, 0);
            tc.verifySize(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), [1 1]);
            % No sim points (simulation area inside 1 km, Nick 2026-12-21):
            % empty files and the marker, no path loss computed
            [rev, csd] = tc.make_rev(tc.loc("L1", "bs", zeros(0, 3)), name="Rev42");
            tc.reset_count();
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 0, 0, 0);
            tc.verifyEqual(tc.stub_count().calls, 0, "ITM called for an empty grid");
            S = load(fullfile(rev, "L1", "ITM_pathloss_1_42_L1.mat"));
            tc.verifySize(S.pathloss, [0 1]);
            tc.verifySize(load(fullfile(rev, "L1", "ITM_prop_mode_1_42_L1.mat")).prop_mode, [0 1]);
            tc.verifySize(load(fullfile(rev, "L1", "P2108_clutter_loss_1_42_L1.mat")).clutter_loss, [0 1]);
            tc.verifyTrue(isfile(fullfile(rev, "L1", "L1_ITM_42_dll_status.mat")));
            % A bs file with too few columns still fails
            [rev, csd] = tc.make_rev(tc.loc("L1"), name="Rev43");
            sim_array_list_bs = zeros(0, 2); %#ok<NASGU>
            save(fullfile(rev, "L1", "L1_sim_array_list_bs.mat"), "sim_array_list_bs");
            tc.verifyError(@() part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 0, 0, 0), "p2p:Part1Failed");
        end

        function failure_is_recorded_not_hidden(tc)
            [rev, csd] = tc.make_rev([tc.loc("L1"), tc.loc("L2", "write_bs", false)]);
            tc.verifyError(@() tc.run_part1(rev, csd, 0, 0), "p2p:Part1Failed");
            tc.verifyTrue(isfile(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat")));
            tc.verifyFalse(isfile(fullfile(rev, "L2", "L2_ITM_41_dll_status.mat")));
            tc.verifyTrue(isfile(fullfile(rev, "L2", "L2_ITM_41_error.mat")));
            cs = load(fullfile(rev, "cell_ITM_41_dll_status.mat")).cell_status;
            tc.verifyEqual(cs(:, 1), {'L1'; 'L2'});
            tc.verifyEqual(cs(:, 2), {1; 0});
        end

        function restart_and_recompute(tc)
            % Test 2: an unchanged rerun computes nothing and changes no file;
            % tf_recalc_pathloss = 1 recomputes from scratch (cache cleared)
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            f = fullfile(rev, "L1", "ITM_pathloss_1_41_L1.mat");
            t1 = dir(f).datenum;
            tc.reset_count();
            pause(1.1)
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(dir(f).datenum, t1);
            tc.verifyEqual(tc.stub_count().calls, 0);
            cache = fullfile(rev, "L1", "L1_array_full_pl_data_ITM_20km.mat");
            array_full_pl_data = 1; save(cache, "array_full_pl_data");
            tc.run_part1(rev, csd, 1, 0);
            tc.verifyGreaterThan(dir(f).datenum, t1);
            tc.verifyFalse(isfile(cache));
            tc.verifyEqual(tc.stub_count().paths, 5, "tf_recalc_pathloss = 1 reused the cache");
        end

        function folders_and_current_folder(tc)
            [rev, csd] = tc.make_rev([tc.loc("L1"), tc.loc("L9", "make_folder", false)]);
            mkdir(fullfile(rev, "X_EXTRA"));
            here = pwd;
            tc.verifyError(@() tc.run_part1(rev, csd, 0, 0), "p2p:Part1Failed");
            tc.verifyEqual(pwd, here);
            tc.verifyEmpty(dir(fullfile(rev, "X_EXTRA", "*.mat")));
            tc.verifyTrue(isfile(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat")));
            tc.verifyEmpty(dir(fullfile(rev, "**", "*.part_*")));
        end

        function trailing_separator(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev + filesep, csd, 0, 0);
            tc.verifyTrue(isfile(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat")));
        end

        function two_servers(tc)
            pool = gcp("nocreate");
            tc.assumeNotEmpty(pool, "No parallel pool open");
            [rev, csd] = tc.make_rev([tc.loc("L1"), tc.loc("L2", "FreqMHz", 7300)]);
            parfevalOnAll(pool, @path, 0, path);
            fun = @part1_calc_pathloss_clutter2108_dist_max64_rev18;
            f(1) = parfeval(pool, fun, 0, 1, rev, 0, 1, csd, 0, 0, 0);
            f(2) = parfeval(pool, fun, 0, 1, rev, 0, 1, csd, 0, 0, 0);
            wait(f);
            tc.verifyEmpty([f.Error]);
            tc.verifyEqual(tc.loadvar(rev, "L2", "ITM_pathloss", "pathloss"), ...
                itm_p2p_mechanism_rev1(tc.Bs, tc.Rx, 50, 50, 7300, 1, validity="warn"), AbsTol=1e-9);
            tc.verifyEmpty(dir(fullfile(rev, "**", "*.part_*")));
        end

        function parallel_equals_serial(tc)
            pool = gcp("nocreate");
            tc.assumeNotEmpty(pool, "No parallel pool open");
            parfevalOnAll(pool, @path, 0, path);
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            serial = tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss");
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 1, pool.NumWorkers, csd, 0, 1, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), serial, AbsTol=1e-9);
        end
        function finished_points_skipped(tc)
            % Milestone 2: final files carry the location's digest. With the
            % location marker gone (a crash after the points finished), a
            % rerun skips both points: no ITM call, final files untouched.
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1", "rx", [tc.Rx; 38.45 -98.55 30]));
            tc.run_part1(rev, csd, 0, 0);
            f = fullfile(rev, "L1", "ITM_pathloss_2_41_L1.mat");
            d = load(f, "part1_digest").part1_digest;
            tc.verifyEqual(strlength(string(d)), 64);
            for prefix = ["ITM_prop_mode", "P2108_clutter_loss"]
                tc.verifyEqual(tc.loadvar(rev, "L1", prefix, "part1_digest", 2), d);
            end
            t1 = dir(f).datenum;
            delete(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat"));
            tc.reset_count();
            pause(1.1)
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.stub_count().calls, 0);
            tc.verifyEqual(dir(f).datenum, t1, "a finished point's final file was rewritten");
            tc.verifyTrue(isfile(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat")));
        end

        function stale_or_corrupt_final_files_replaced(tc)
            % Milestone 2: a final file from another digest is recomputed and
            % replaced, never used; a corrupt one is deleted and recomputed.
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            good = tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss");
            f = fullfile(rev, "L1", "ITM_pathloss_1_41_L1.mat");
            pathloss = good + 99; part1_digest = "old"; %#ok<NASGU>
            save(f, "pathloss", "part1_digest");
            g = fullfile(rev, "L1", "ITM_prop_mode_1_41_L1.mat");
            fid = fopen(g, "w"); fwrite(fid, uint8(mod(1:3000, 251))); fclose(fid);
            delete(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat"));
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), good);
            tc.verifyEqual(numel(tc.loadvar(rev, "L1", "ITM_prop_mode", "prop_mode")), 5);
        end

        function part2_status_reset_on_recompute(tc)
            % RT-07: when part 1 recomputes a location (here part 0 moved its
            % points), part 2's marker for it is deleted and its entry in the
            % Rev folder's status cell goes to 0; other locations keep theirs.
            tc.stub();
            [rev, csd] = tc.make_rev([tc.loc("L1"), tc.loc("L2", "FreqMHz", 7300)]);
            tc.run_part1(rev, csd, 0, 0);
            comp_list = NaN(1); %#ok<NASGU>
            for L = ["L1" "L2"]
                save(fullfile(rev, L, L + "_ITM_41_contour_pop_status.mat"), "comp_list");
                % part 2 rev16's outputs (P2-01): the scrap step reads
                % cell_bound without a marker, so a recompute must delete it
                save(fullfile(rev, L, "cell_bound_ITM_41_" + L + ".mat"), "comp_list");
                save(fullfile(rev, L, L + "_ITM_41_zones.mat"), "comp_list");
            end
            cell_status = {'L1', 1; 'L2', 1}; %#ok<NASGU>
            status_file = fullfile(rev, "cell_ITM_41_contour_pop_status.mat");
            save(status_file, "cell_status");
            tc.write_part0(rev, "L1", csd(2, :), csd(1, :), tc.Bs + [0.01 0 0], tc.Rx, true);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyFalse(isfile(fullfile(rev, "L1", "L1_ITM_41_contour_pop_status.mat")));
            tc.verifyTrue(isfile(fullfile(rev, "L2", "L2_ITM_41_contour_pop_status.mat")));
            tc.verifyFalse(isfile(fullfile(rev, "L1", "cell_bound_ITM_41_L1.mat")));
            tc.verifyFalse(isfile(fullfile(rev, "L1", "L1_ITM_41_zones.mat")));
            tc.verifyTrue(isfile(fullfile(rev, "L2", "cell_bound_ITM_41_L2.mat")));
            tc.verifyTrue(isfile(fullfile(rev, "L2", "L2_ITM_41_zones.mat")));
            s = load(status_file).cell_status;
            tc.verifyEqual(s(:, 2), {0; 1});
            tc.verifyFalse(isfile(fullfile(rev, "TF_checkout_ITM_41_contour_pop_status.mat")));
        end
        function each_point_gets_its_own_loss(tc)
            % RT-13 (M02): two receive points; each point's saved loss must
            % equal a direct stub call for that point (stub: free space + 10 dB)
            tc.stub();
            rx2 = [38.45 -98.55 30];
            [rev, csd] = tc.make_rev(tc.loc("L1", "rx", [tc.Rx; rx2]));
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss", 1), ...
                itm_p2p_mechanism_rev1(tc.Bs, tc.Rx, 50, 50, 7125, 1), AbsTol=1e-12);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss", 2), ...
                itm_p2p_mechanism_rev1(tc.Bs, rx2, 50, 50, 7125, 1), AbsTol=1e-12);
        end

        function no_marker_after_failure_midway(tc)
            % RT-13 (M07): 5 base stations make 5 chunks of 1; the stub fails
            % on call 2, inside the first point. No marker may exist, so a
            % rerun can't skip the location.
            tc.stub("fail_on_call", 2);
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "stub:fail");
            tc.verifyFalse(isfile(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat")));
            tc.verifyFalse(isfile(fullfile(rev, "L1", "L1_ITM_41_part1_inputs.mat")));
        end

        function clutter_change_recomputes(tc)
            % RT-13 (M09): tf_clutter 0 -> 1 (part 0 rerun with the new row).
            % Expected: clutter_loss goes from all 0 to positive for these
            % 5 to 25 km paths, and the final files carry a new digest.
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "P2108_clutter_loss", "clutter_loss"), zeros(5, 1));
            d0 = tc.loadvar(rev, "L1", "ITM_pathloss", "part1_digest");
            col = find(strcmp(csd(1, :), "tf_clutter"));
            csd{2, col} = 1;
            tc.write_part0(rev, "L1", csd(2, :), csd(1, :), tc.Bs, tc.Rx, true);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyTrue(all(tc.loadvar(rev, "L1", "P2108_clutter_loss", "clutter_loss") > 0));
            tc.verifyNotEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "part1_digest"), d0);
        end

        function error_file_cleared_after_success(tc)
            % RT-09 / RT-13 (M15): a failure leaves the error file; a later
            % success removes it. A finished location that's skipped also
            % loses a leftover error file.
            tc.stub("fail_on_call", 1);
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            err_file = fullfile(rev, "L1", "L1_ITM_41_error.mat");
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "stub:fail");
            tc.verifyTrue(isfile(err_file));
            tc.stub();
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyFalse(isfile(err_file));
            part1_error = struct(identifier="x:y", message="old"); %#ok<NASGU>
            save(err_file, "part1_error");
            tc.run_part1(rev, csd, 0, 0);                 % skipped: finished
            tc.verifyFalse(isfile(err_file));
        end

        function missing_final_file_restored(tc)
            % RT-10: the location's marker exists but a final file is gone.
            % The rerun must restore it (from the cache: no ITM call).
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            good = tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss");
            delete(fullfile(rev, "L1", "ITM_pathloss_1_41_L1.mat"));
            tc.reset_count();
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss"), good);
            tc.verifyEqual(tc.stub_count().calls, 0);
        end

        function corrupt_inputs_record_recovers(tc)
            % RT-11: garbage in <label>_ITM_<sim>_part1_inputs.mat must not
            % fail the location on every run; it's treated as missing.
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part1(rev, csd, 0, 0);
            f = fullfile(rev, "L1", "L1_ITM_41_part1_inputs.mat");
            fid = fopen(f, "w"); fwrite(fid, uint8(mod(1:3000, 251))); fclose(fid);
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyTrue(isfield(load(f), "part1_inputs"));
            tc.verifyTrue(isfile(fullfile(rev, "L1", "L1_ITM_41_dll_status.mat")));
        end

        function duplicate_and_missing_locations_rejected(tc)
            % RT-12 and RT-15: duplicate labels, a header-only cell_sim_data,
            % and an empty one stop the call with p2p:Part1Inputs
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.verifyError(@() tc.run_part1(rev, [csd; csd(2, :)], 0, 0), "p2p:Part1Inputs");
            tc.verifyError(@() tc.run_part1(rev, csd(1, :), 0, 0), "p2p:Part1Inputs");
            tc.verifyError(@() tc.run_part1(rev, {}, 0, 0), "p2p:Part1Inputs");
        end

        function status_file_from_markers(tc)
            % RT-08: the Rev folder status file follows the location markers
            % on disk, not one server's own list. L2 finished earlier (its
            % marker is on disk); this run fails L2 before touching it
            % (part 0's marker is gone). L3 has a row but no folder, so it
            % never finishes. Expected: L1 = 1, L2 = 1, L3 = 0, and no error
            % file beside L2's finished files.
            tc.stub();
            [rev, csd] = tc.make_rev([tc.loc("L1"), tc.loc("L2", "FreqMHz", 7300), tc.loc("L3", "make_folder", false)]);
            tc.verifyError(@() tc.run_part1(rev, csd, 0, 0), "p2p:Part1Failed");
            delete(fullfile(rev, "L2", "L2_file_41_grid_points_status.mat"));
            tc.verifyError(@() tc.run_part1(rev, csd, 0, 0), "p2p:Part1Failed");
            s = load(fullfile(rev, "cell_ITM_41_dll_status.mat")).cell_status;
            tc.verifyEqual(s(:, 2), {1; 1; 0});
            tc.verifyFalse(isfile(fullfile(rev, "L2", "L2_ITM_41_error.mat")));
        end
        function clutter_switch_values(tc)
            % Nick, 2026-12-19: P.2108 clutter for tf_clutter == 1 (itu_p2108).
            % 0 means no clutter, and 3 is in test_part1_heights_clutter_rev1.
            % Any other value stops the location with p2p:Part1Inputs instead
            % of silently giving 0 dB.
            tc.stub();
            [rev, csd] = tc.make_rev(tc.loc("L1", "tf_clutter", 2));
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part1Inputs");
            [rev2, csd2] = tc.make_rev(tc.loc("L1", "tf_clutter", 1), name="Rev42");
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev2, 0, 1, csd2, 0, 0, 0);
            d_km = distance(tc.Rx(1), tc.Rx(2), tc.Bs(:, 1), tc.Bs(:, 2), wgs84Ellipsoid("km"));
            c = load(fullfile(rev2, "L1", "P2108_clutter_loss_1_42_L1.mat")).clutter_loss;
            tc.verifyEqual(c, p2108_terrestrial_rev1(7.125, d_km, 50), AbsTol=1e-12);   % all 5 sites 5 to 25 km
        end
        function free_space_under_1_km(tc)
            % Nick, 2026-12-19: "Just do fspl for paths under 1km. No warn."
            % Two sites 0.5 km and 0.9 km from the receiver, three 5 to 25 km
            % out. Expected: the two close paths never reach ITM (the stub
            % sees 3 paths), their loss is free space on the slant range,
            %   20 log10(sqrt(d^2 + (dh/1000)^2)) + 20 log10(7125) + 32.45 dB,
            % in every reliability column, with mode 0 (line of sight).
            tc.stub();
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg([0.5; 0.9]), [45; 200]);
            bs = [la, lo, [25; 25]; tc.Bs(1:3, :)];
            [rev, csd] = tc.make_rev(tc.loc("L1", "bs", bs, "reliability", [10 50]), rev_reliability=[10 50]);
            tc.reset_count();
            tc.run_part1(rev, csd, 0, 0);
            tc.verifyEqual(tc.stub_count().paths, 3);
            d = distance(tc.Rx(1), tc.Rx(2), bs(1:2, 1), bs(1:2, 2), wgs84Ellipsoid("km"));
            fspl = 20*log10(hypot(d, (25 - tc.Rx(3))/1000)) + 20*log10(7125) + 32.45;
            pl = tc.loadvar(rev, "L1", "ITM_pathloss", "pathloss");
            tc.verifyEqual(pl(1:2, :), [fspl fspl], AbsTol=1e-12);
            pm = tc.loadvar(rev, "L1", "ITM_prop_mode", "prop_mode");
            tc.verifyEqual(pm(1:2), [0; 0]);
        end

        function no_itm_warning_under_1_km(tc)
            % Real matlab_itm (terrain cached by the other real-ITM tests):
            % a 0.5 km path must not raise itm:validity:Distance
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg(0.5), 45);
            bs = [la, lo, 25; tc.Bs(1, :)];
            [rev, csd] = tc.make_rev(tc.loc("L1", "bs", bs));
            w = warning("on", "itm:validity:Distance");
            restore = onCleanup(@() warning(w));
            tc.verifyWarningFree(@() tc.run_part1(rev, csd, 0, 0));
        end
    end
end
