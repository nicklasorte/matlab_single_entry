classdef test_part1_heights_clutter_rev1 < matlab.unittest.TestCase
    %TEST_PART1_HEIGHTS_CLUTTER_REV1 Tests for part1_calc_pathloss_clutter2108_dist_max64_rev18.
    %   tf_clutter 3, transmitters with their own heights (tx_source), a
    %   single-entry grid with tf_clutter 3, and the hash of Part 1's own
    %   file. Made-up sites in Kansas.
    %   A stub ITM keeps most tests off terrain; real_itm_mixed_heights uses
    %   matlab_itm and is filtered unless MATLAB_ITM_TERRAIN_DIR is a folder.
    %   Run with: runtests('test_part1_heights_clutter_rev1')

    properties (Constant)
        Names = ["reliability", "confidence", "FreqMHz", "Tpol", "grid_spacing", "mitigation_dB", ...
            "tx_height_m", "bs_eirp_reductions", "sim_scale_factor", "tf_clutter", "max_itm_dist_km"]
        Rx = [38.50 -98.50 10]
        Rel = [1 10 50 90 99]
        % lat, lon, height, area code. The last two are about 0.5 km and 0.1 km away
        Towers = [38.55 -98.45 20 1; 38.60 -98.55 25 2; 38.42 -98.38 35 3; 38.65 -98.35 35 3; ...
            38.30 -98.60 20 1; 38.5045 -98.50 25 2; 38.5009 -98.50 20 1]
    end

    properties
        Tmp
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = [folders; fullfile(root, "src")].'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("itm:validity:Distance"));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods
        function [rev, csd] = make_rev(tc, name, tf_clutter, tx_source, towers, opts)
            % A one-site Rev folder as part 0 leaves it. tx_source missing:
            % no such column. towers: lat, lon, height, area code
            arguments
                tc
                name (1, 1) string
                tf_clutter (1, 1) double
                tx_source
                towers double
                opts.tx_height_m double = 20
                opts.width (1, 1) double = 9
                opts.leave_out string = strings(0)
            end
            rev = fullfile(tc.Tmp, name);
            mkdir(rev);
            v = struct(reliability=tc.Rel, confidence=50, FreqMHz=2000, Tpol=1, grid_spacing=20, mitigation_dB=0, ...
                tx_height_m=opts.tx_height_m, bs_eirp_reductions=65, sim_scale_factor=2, tf_clutter=tf_clutter, max_itm_dist_km=500);
            names = setdiff(tc.Names, opts.leave_out, "stable");
            for n = names
                S = struct(); S.(n) = v.(n);
                save(fullfile(rev, n + ".mat"), "-struct", "S");
            end
            hdr = [{'data_label1'}, cellstr(names), {'base_protection_pts'}];
            row = [{'SiteA'}, cellfun(@(n) v.(n), cellstr(names), UniformOutput=false), {tc.Rx}];
            if ~ismissing(tx_source)
                hdr{end + 1} = 'tx_source';
                row{end + 1} = char(tx_source);
            end
            csd = [hdr; row];
            f = fullfile(rev, "SiteA");
            mkdir(f);
            sim = extractAfter(name, "Rev");
            part0_row = row;
            save(fullfile(f, "SiteA_sim_inputs.mat"), "part0_row");
            tc.write_towers(rev, towers, opts.width);
            base_protection_pts = tc.Rx;
            save(fullfile(f, "SiteA_base_protection_pts.mat"), "base_protection_pts");
            comp_list = NaN;
            save(fullfile(f, "SiteA_file_" + sim + "_grid_points_status.mat"), "comp_list");
        end

        function write_towers(~, rev, towers, width)
            n = size(towers, 1);
            sim_array_list_bs = [towers(:, 1:3), repmat(65, n, 1), (1:n).', ones(n, 1), zeros(n, 1), NaN(n, 1), towers(:, 4)];
            sim_array_list_bs = sim_array_list_bs(:, 1:width);
            save(fullfile(rev, "SiteA", "SiteA_sim_array_list_bs.mat"), "sim_array_list_bs");
        end

        function v = result(~, rev, prefix, var)
            [~, name] = fileparts(rev);
            v = load(fullfile(rev, "SiteA", prefix + "_1_" + extractAfter(name, "Rev") + "_SiteA.mat")).(var);
        end

        function run18(~, rev, csd, parallel_flag)
            if nargin < 4, parallel_flag = 0; end
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, parallel_flag, 2, csd, 0, 0, 0);
        end

        function msg = failure(tc, rev, csd)
            % Run, expect the site to fail with p2p:Part1Inputs, return why
            tc.verifyError(@() tc.run18(rev, csd), "p2p:Part1Failed");
            [~, name] = fileparts(rev);
            e = load(fullfile(rev, "SiteA", "SiteA_ITM_" + extractAfter(name, "Rev") + "_error.mat")).part1_error;
            tc.verifyEqual(string(e.identifier), "p2p:Part1Inputs");
            msg = string(e.message);
        end

        function folder = stub(tc)
            % Stub ITM: free-space loss + 10 dB + the tower height in m
            folder = fullfile(tc.Tmp, "stub_itm");
            mkdir(folder);
            writelines([
                "function [pl, pm] = itm_p2p_mechanism_rev1(bs, rx, rel, ~, f, ~, varargin)"
                "d = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid(""km""));"
                "fspl = 20*log10(hypot(d, (bs(:, 3) - rx(3))/1000)) + 20*log10(f) + 32.45;"
                "pl = repmat(fspl + 10 + bs(:, 3), 1, numel(rel)); pm = zeros(size(bs, 1), 1);"
                "end"], fullfile(folder, "itm_p2p_mechanism_rev1.m"));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(folder));
            rehash path
        end

        function file = first_on_path(tc, folder, name, text)
            % text as <name>.m in a new folder, in front of everything
            folder = fullfile(tc.Tmp, folder);
            mkdir(folder);
            file = fullfile(folder, name + ".m");
            id = fopen(file, "w"); fwrite(id, char(text)); fclose(id);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(folder));
            clear(name);
            rehash path
        end

        function L = expected_clutter(tc, towers, coded)
            % By hand: P.2108 for codes 1 and 2 from 0.25 km, 0 dB otherwise
            d = distance(tc.Rx(1), tc.Rx(2), towers(:, 1), towers(:, 2), wgs84Ellipsoid("km"));
            L = zeros(size(towers, 1), numel(tc.Rel));
            on = d >= 0.25 & (~coded | towers(:, 4) < 3);
            L(on, :) = p2108_terrestrial_rev1(2, d(on), tc.Rel);
        end
    end

    methods (Test)
        function clutter3_urban_and_suburban_only(tc)
            tc.stub();
            [rev, csd] = tc.make_rev("Rev1", 3, "base_stations", tc.Towers);
            tc.run18(rev, csd);
            c = tc.result(rev, "P2108_clutter_loss", "clutter_loss");
            tc.verifyEqual(c, tc.expected_clutter(tc.Towers, true), AbsTol=1e-9);
            tc.verifyEqual(c(tc.Towers(:, 4) == 3, :), zeros(2, 5));       % rural
            tc.verifyGreaterThan(c([1 2 5 6], 3), 10);                     % median, urban and suburban
            tc.verifyEqual(c(7, :), zeros(1, 5));                          % under 0.25 km
        end

        function clutter3_matches_rev14_formula(tc)
            % The numbers rev14 gets: p2108_terrestrial_clutter_loss_vector
            % (general_terrestrial_pathloss 62b1925), written out here with
            % rev14's spherical distance and rural rule. One difference:
            % P.2108 eqn 6 caps the loss at its 2 km value, and rev14 caps
            % only the distance. That matters under 2 km at high percentages
            % (1.0 dB for the 0.5 km tower at 99 percent).
            tc.stub();
            [rev, csd] = tc.make_rev("Rev1", 3, "base_stations", tc.Towers);
            tc.run18(rev, csd);
            T = tc.Towers;
            d = min(deg2km(distance(T(:, 1), T(:, 2), tc.Rx(1), tc.Rx(2))), 2);
            f = 2;
            Tl = (10.^(-5*log10(f) - 12.5) + 10^(-16.5)).^0.4;
            Ts = 10.^(-0.2*(32.98 + 23.9*log10(max(d, 0.25)) + 3*log10(f)));
            sigma = sqrt((16*Tl + 36*Ts)./(Tl + Ts));
            old = -5*log10(Tl + Ts) - sigma.*(sqrt(2)*erfcinv(2*tc.Rel/100));
            old = min(old, old(1, :));                     % eqn 6; row 1 is past 2 km
            old(d < 0.25, :) = 0;
            old(T(:, 4) == 3, :) = 0;
            % The ellipsoid moves the 0.5 km tower's distance by about 0.2 percent
            tc.verifyEqual(tc.result(rev, "P2108_clutter_loss", "clutter_loss"), old, AbsTol=0.05);
        end

        function clutter3_with_only_rural_towers(tc)
            % No tower gets clutter, so the P.2108 call has nothing to
            % do. Expected: zeros for 1 rural tower and 5 percentages
            tc.stub();
            T = tc.Towers(tc.Towers(:, 4) == 3, :);
            [rev, csd] = tc.make_rev("Rev1", 3, "base_stations", T(1, :));
            tc.run18(rev, csd);
            tc.verifyEqual(tc.result(rev, "P2108_clutter_loss", "clutter_loss"), zeros(1, 5));
        end

        function clutter1_still_covers_every_tower(tc)
            tc.stub();
            [rev, csd] = tc.make_rev("Rev1", 1, "base_stations", tc.Towers);
            tc.run18(rev, csd);
            tc.verifyEqual(tc.result(rev, "P2108_clutter_loss", "clutter_loss"), tc.expected_clutter(tc.Towers, false), AbsTol=1e-9);
        end

        function each_tower_keeps_its_height(tc)
            % The stub adds the height to the loss, so a wrong height shows
            tc.stub();
            [rev, csd] = tc.make_rev("Rev1", 0, "base_stations", tc.Towers);
            tc.run18(rev, csd);
            far = 1:5;
            T = tc.Towers(far, :);
            d = distance(tc.Rx(1), tc.Rx(2), T(:, 1), T(:, 2), wgs84Ellipsoid("km"));
            want = 20*log10(hypot(d, (T(:, 3) - tc.Rx(3))/1000)) + 20*log10(2000) + 32.45 + 10 + T(:, 3);
            pl = tc.result(rev, "ITM_pathloss", "pathloss");
            tc.verifyEqual(pl(far, :), repmat(want, 1, 5), AbsTol=1e-9);
        end

        function handset_sources_use_listed_heights(tc)
            % Handsets at 1.5 m, area code 1, so clutter covers all of them
            tc.stub();
            T = tc.Towers; T(:, 3) = 1.5; T(:, 4) = 1;
            k = 0;
            for src = ["ue_grid", "ue_per_sector"]
                k = k + 1;
                [rev, csd] = tc.make_rev("Rev" + k, 3, src, T);        % tx_height_m is 20
                tc.run18(rev, csd);
                d = distance(tc.Rx(1), tc.Rx(2), T(1:5, 1), T(1:5, 2), wgs84Ellipsoid("km"));
                want = 20*log10(hypot(d, (1.5 - tc.Rx(3))/1000)) + 20*log10(2000) + 32.45 + 10 + 1.5;
                pl = tc.result(rev, "ITM_pathloss", "pathloss");
                tc.verifyEqual(pl(1:5, :), repmat(want, 1, 5), AbsTol=1e-9);
                tc.verifyEqual(tc.result(rev, "P2108_clutter_loss", "clutter_loss"), tc.expected_clutter(T, true), AbsTol=1e-9);
            end
        end

        function base_stations_need_no_grid_inputs(tc)
            tc.stub();
            [rev, csd] = tc.make_rev("Rev1", 3, "base_stations", tc.Towers, ...
                leave_out=["tx_height_m", "grid_spacing", "sim_scale_factor", "max_itm_dist_km"]);
            tc.run18(rev, csd);
            tc.verifySize(tc.result(rev, "ITM_pathloss", "pathloss"), [7 5]);
        end

        function mixed_heights_still_stop_a_grid_run(tc)
            tc.stub();
            k = 0;
            for src = {string(missing), "grid", ""}
                k = k + 1;
                [rev, csd] = tc.make_rev("Rev" + k, 0, src{1}, tc.Towers);
                tc.verifySubstring(tc.failure(rev, csd), "heights differ");
            end
        end

        function bad_inputs_stop_the_site(tc)
            tc.stub();
            T = tc.Towers; T(4, 4) = 0;
            [rev, csd] = tc.make_rev("Rev1", 3, "base_stations", T);
            tc.verifySubstring(tc.failure(rev, csd), "1 towers have an area code");
            T(4, 4) = NaN;
            [rev, csd] = tc.make_rev("Rev2", 3, "base_stations", T);
            tc.verifySubstring(tc.failure(rev, csd), "1 towers have an area code");
            [rev, csd] = tc.make_rev("Rev3", 3, "base_stations", tc.Towers, width=7);
            tc.verifySubstring(tc.failure(rev, csd), "column 9");
            [rev, csd] = tc.make_rev("Rev4", 2, "base_stations", tc.Towers);
            tc.verifySubstring(tc.failure(rev, csd), "tf_clutter must be");
            [rev, csd] = tc.make_rev("Rev5", 0, "towers", tc.Towers);
            tc.verifySubstring(tc.failure(rev, csd), "tx_source must be");
            T = tc.Towers; T(2, 3) = NaN;
            [rev, csd] = tc.make_rev("Rev6", 0, "base_stations", T);
            tc.verifySubstring(tc.failure(rev, csd), "isn't finite");
        end

        function changed_area_code_recomputes_clutter(tc)
            tc.stub();
            [rev, csd] = tc.make_rev("Rev1", 3, "base_stations", tc.Towers);
            tc.run18(rev, csd);
            T = tc.Towers; T(1, 4) = 3;                    % urban to rural, nothing else
            tc.write_towers(rev, T, 9);
            tc.run18(rev, csd);
            tc.verifyEqual(tc.result(rev, "P2108_clutter_loss", "clutter_loss"), tc.expected_clutter(T, true), AbsTol=1e-9);
        end

        function settings_are_saved_and_added_to_an_older_result(tc)
            % Part 2 compares these with the site's row. A record without
            % them, and with the same digest, gets them on the next call, and
            % no path loss file is written again
            tc.stub();
            [rev, csd] = tc.make_rev("Rev30", 3, "base_stations", tc.Towers);
            tc.run18(rev, csd);
            file = fullfile(rev, "SiteA", "SiteA_ITM_30_part1_inputs.mat");
            want = struct(FreqMHz=2000, reliability=tc.Rel, confidence=50, Tpol=1, tf_clutter=3);
            s = load(file);
            tc.verifyEqual(orderfields(s.part1_inputs.settings), orderfields(want));
            s.part1_inputs = rmfield(s.part1_inputs, "settings");
            save(file, "-struct", "s");
            others = dir(fullfile(rev, "SiteA", "**", "*.mat"));
            others = others(string({others.name}) ~= "SiteA_ITM_30_part1_inputs.mat");
            tc.assertGreaterThan(nnz(contains({others.name}, "pathloss")), 0);
            pause(1.1);
            tc.run18(rev, csd);
            tc.verifyEqual(orderfields(load(file).part1_inputs.settings), orderfields(want));
            tc.verifyEqual(arrayfun(@(d) dir(fullfile(d.folder, d.name)).datenum, others), [others.datenum].');
        end

        function edited_part1_code_is_noticed(tc)
            % A copy of Part 1 with 10 dB added where it computes a
            % path stands first on the path, as an edit would. Expected,
            % with nothing asked for: a message, and every loss 10 dB up. The
            % same text with other line ends is the same code: no file changes
            tc.stub();
            [rev, csd] = tc.make_rev("Rev1", 3, "base_stations", tc.Towers);
            tc.run18(rev, csd);
            was = tc.result(rev, "ITM_pathloss", "pathloss");
            name = "part1_calc_pathloss_clutter2108_dist_max64_rev18";
            text = string(fileread(which(name)));
            line = "elev_deg = NaN(n, 2);";
            tc.assertEqual(count(text, line), 1);
            edited = tc.first_on_path("crlf", name, replace(erase(text, char(13)), newline, [char(13) newline]));
            files = dir(fullfile(rev, "SiteA", "**", "*.mat"));
            pause(1.1);
            tc.assertEqual(string(which(name)), edited);
            tc.verifyFalse(contains(evalc("tc.run18(rev, csd)"), "changed since"));
            tc.verifyEqual(arrayfun(@(d) dir(fullfile(d.folder, d.name)).datenum, files), [files.datenum].');
            edited = tc.first_on_path("plus10", name, replace(text, line, "loss_db = loss_db + 10; " + line));
            tc.assertEqual(string(which(name)), edited);
            tc.verifySubstring(evalc("tc.run18(rev, csd)"), "changed since");
            tc.verifyEqual(tc.result(rev, "ITM_pathloss", "pathloss"), was + 10, AbsTol=1e-9);
        end

        function pool_equals_serial(tc)
            tc.assumeTrue(license("test", "Distrib_Computing_Toolbox") == 1, "no Parallel Computing Toolbox");
            folder = tc.stub();
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg(5 + mod((1:200).', 36)), (1:200).'*1.8);
            T = [la, lo, 20 + 5*mod((1:200).', 3), 1 + mod((1:200).', 3)];
            [a, csd] = tc.make_rev("Rev21", 3, "base_stations", T);
            b = fullfile(tc.Tmp, "pool", "Rev21");
            copyfile(a, b);
            tc.run18(a, csd);
            pool = gcp("nocreate");
            if isempty(pool)
                pool = parpool(2);
                tc.addTeardown(@() delete(pool));
            end
            wait(parfevalOnAll(pool, @addpath, 0, folder));
            tc.run18(b, csd, 1);
            for v = ["ITM_pathloss", "P2108_clutter_loss"; "pathloss", "clutter_loss"]
                tc.verifyEqual(tc.result(b, v(1), v(2)), tc.result(a, v(1), v(2)));
            end
        end

        function real_itm_mixed_heights(tc)
            tc.assumeTrue(isfolder(getenv("MATLAB_ITM_TERRAIN_DIR")), "no terrain folder set");
            [rev, csd] = tc.make_rev("Rev1", 3, "base_stations", tc.Towers);
            tc.run18(rev, csd);
            want = itm_p2p_mechanism_rev1(tc.Towers(1:5, 1:3), tc.Rx, tc.Rel, 50, 2000, 1, validity="warn");
            pl = tc.result(rev, "ITM_pathloss", "pathloss");
            tc.verifyEqual(pl(1:5, :), want, AbsTol=1e-9);
            tc.verifyTrue(all(isfinite(pl), "all"));
        end

        function grid_takes_its_area_type_from_its_height(tc)
            % Single entry: no tx_source, no column 9, one height. 20 and
            % 25 m have the clutter of tf_clutter 1, and 35 m has none.
            % Another height stops, and says which ones work
            tc.stub();
            for h = [20 25 35]
                T = tc.Towers; T(:, 3) = h;
                [rev, csd] = tc.make_rev("Rev" + (50 + h), 3, missing, T, tx_height_m=h, width=7);
                tc.run18(rev, csd);
                got = tc.result(rev, "P2108_clutter_loss", "clutter_loss");
                [one, csd1] = tc.make_rev("Rev" + (90 + h), 1, missing, T, tx_height_m=h, width=7);
                tc.run18(one, csd1);
                want = tc.result(one, "P2108_clutter_loss", "clutter_loss");
                tc.verifyGreaterThan(max(want, [], "all"), 0);
                tc.verifyEqual(got, want*(h < 35));
            end
            T = tc.Towers; T(:, 3) = 30;
            [rev, csd] = tc.make_rev("Rev49", 3, missing, T, tx_height_m=30, width=7);
            tc.verifySubstring(tc.failure(rev, csd), "tx_height_m of 20 (urban), 25 (suburban), or 35 (rural), not 30");
        end
    end
end
