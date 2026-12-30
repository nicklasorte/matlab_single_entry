classdef test_part2_rev16 < matlab.unittest.TestCase
    %TEST_PART2_REV16 Framework tests for part 2 rev16 (PLAN_part2.md, milestone 4).
    %   Synthetic Rev folders only: part 0's and part 1's files are written
    %   directly, with path loss that grows 3 dB per km from the receive
    %   point, so the zones and population are known by hand. No ITM, no
    %   terrain, no link data. Run with: runtests('test_part2_rev16')
    %
    %   Layout: sim points on rings of 1 to 30 km, every 5 degrees (72 by 30
    %   = 2,160 points). Path loss = 120 + 3 r dB at ring r (written from the
    %   nominal r, so margins are exact). Required path loss is 150 dB on
    %   every azimuth, so margin = 30 - 3 r dB and, with mitigation m, a
    %   point is kept when r <= (30 - m)/3.

    properties (Constant)
        Rx = [38.5 -98.5 30]
        SimNumber = 41
        Names = ["reliability", "confidence", "FreqMHz", "Tpol", "grid_spacing", "mitigation_dB", ...
            "tx_height_m", "bs_eirp_reductions", "sim_scale_factor", "tf_clutter", "max_itm_dist_km"]
    end

    properties
        Tmp
        Census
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
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            % Three tracts: 3 km at 45 deg (100 people), 8 km at 100 deg
            % (20), 20 km at 200 deg (5). Geo IDs 1, 2, 3.
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg([3; 8; 20]), [45; 100; 200]);
            new_full_census_2020 = [[1; 2; 3], la, lo, [100; 20; 5], zeros(3, 1)]; %#ok<NASGU>
            tc.Census = fullfile(tc.Tmp, "census.mat");
            save(tc.Census, "new_full_census_2020");
        end
    end

    methods
        function v = defaults(~)
            v = struct(reliability=50, confidence=50, FreqMHz=7125, Tpol=1, grid_spacing=1, mitigation_dB=[0 10], ...
                tx_height_m=25, bs_eirp_reductions=62.5, sim_scale_factor=2, tf_clutter=0, max_itm_dist_km=500);
        end

        function [bs, r] = sim_points(tc)
            [az, r] = meshgrid(0:5:355, 1:30);
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg(r(:)), az(:));
            bs = [la, lo, repmat(25, numel(la), 1)];
            r = r(:);
        end

        function L = loc(tc, label, varargin)
            % Name-value: row fields, or offsets (1 by K, dB added per
            % reliability), clutter_db, reach_km, part1 (false: no part 1
            % marker), clutter_digest (a different digest in the clutter file),
            L = struct(label=string(label), row=tc.defaults(), offsets=[], clutter_db=0, reach_km=100, ...
                part1=true, clutter_digest="", empty_grid=false, site_spacing_km=[]);
            for k = 1:2:numel(varargin)
                if isfield(L, varargin{k})
                    L.(varargin{k}) = varargin{k + 1};
                else
                    L.row.(varargin{k}) = varargin{k + 1};
                end
            end
            if isempty(L.offsets)
                L.offsets = zeros(1, numel(L.row.reliability));
            end
        end

        function [rev, csd] = make_rev(tc, locs, rev_reliability)
            if nargin < 3, rev_reliability = locs(1).row.reliability; end
            rev = fullfile(tc.Tmp, "Rev" + tc.SimNumber);
            if ~isfolder(rev), mkdir(rev); end
            d = tc.defaults();
            d.reliability = rev_reliability;
            for n = tc.Names
                S = struct(); S.(n) = d.(n);
                save(fullfile(rev, n + ".mat"), "-struct", "S");
            end
            hdr = [{'data_label1'}, cellstr(tc.Names), {'base_protection_pts'}];
            csd = hdr;
            for k = 1:numel(locs)
                L = locs(k);
                row = [{char(L.label)}, cellfun(@(n) L.row.(n), cellstr(tc.Names), UniformOutput=false), {tc.Rx}];
                csd(end + 1, :) = row; %#ok<AGROW>
                tc.write_location(rev, L, row, hdr);
            end
        end

        function write_location(tc, rev, L, row, hdr)
            f = fullfile(rev, L.label);
            if ~isfolder(f), mkdir(f); end
            sim = tc.SimNumber;
            % Part 0
            sim_inputs = location_sim_inputs_rev2(1, row, hdr.', struct()); %#ok<NASGU>
            part0_row = row; part0_rev = 'rev13'; %#ok<NASGU>
            save(fullfile(f, L.label + "_sim_inputs.mat"), "sim_inputs", "part0_row", "part0_rev");
            [bs, r] = tc.sim_points();
            if L.empty_grid                  % no sim points (area inside 1 km)
                bs = zeros(0, 3); r = zeros(0, 1);
            end
            sim_array_list_bs = [bs, repmat(62.5, size(bs, 1), 1), (1:size(bs, 1)).']; %#ok<NASGU>
            save(fullfile(f, L.label + "_sim_array_list_bs.mat"), "sim_array_list_bs");
            base_protection_pts = tc.Rx; %#ok<NASGU>
            save(fullfile(f, L.label + "_base_protection_pts.mat"), "base_protection_pts");
            azi_required_pathloss = [(0:359).', repmat(150, 360, 1), repmat(L.reach_km, 360, 1)]; %#ok<NASGU>
            if ~isempty(L.site_spacing_km)   % part 0's saved site spacing (2026-12-22)
                site_spacing = struct(spacing_km=L.site_spacing_km, run_spacing_km=L.row.grid_spacing, ...
                    d_max_km=NaN, steps_per_distance=15, min_spacing_km=0.25); %#ok<NASGU>
                save(fullfile(f, L.label + "_site_spacing.mat"), "site_spacing");
            end
            save(fullfile(f, L.label + "_azi_required_pathloss.mat"), "azi_required_pathloss");
            comp_list = NaN(1);
            save(fullfile(f, L.label + "_file_" + sim + "_grid_points_status.mat"), "comp_list");
            % Part 1
            digest = "d_" + L.label;
            pathloss = (120 + 3*r) + L.offsets; %#ok<NASGU>
            prop_mode = ones(size(bs, 1), 1); %#ok<NASGU>
            clutter_loss = repmat(L.clutter_db, size(bs, 1), numel(L.offsets)); %#ok<NASGU>
            part1_digest = digest; %#ok<NASGU>
            save(fullfile(f, "ITM_pathloss_1_" + sim + "_" + L.label + ".mat"), "pathloss", "part1_digest");
            save(fullfile(f, "ITM_prop_mode_1_" + sim + "_" + L.label + ".mat"), "prop_mode", "part1_digest");
            if L.clutter_digest ~= ""
                part1_digest = L.clutter_digest; %#ok<NASGU>
            end
            save(fullfile(f, "P2108_clutter_loss_1_" + sim + "_" + L.label + ".mat"), "clutter_loss", "part1_digest");
            part1_inputs = struct(digest=digest, engine="matlab_itm"); %#ok<NASGU>
            save(fullfile(f, L.label + "_ITM_" + sim + "_part1_inputs.mat"), "part1_inputs");
            if L.part1
                save(fullfile(f, L.label + "_ITM_" + sim + "_dll_status.mat"), "comp_list");
            end
        end

        function run_part2(tc, rev, csd, varargin)
            part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(1, rev, csd, 0, 0, ...
                "census_file", tc.Census, varargin{:});
        end

        function f = out(tc, rev, label, kind)
            sim = tc.SimNumber;
            switch kind
                case "cell_bound", f = fullfile(rev, label, "cell_bound_ITM_" + sim + "_" + label + ".mat");
                case "zones",      f = fullfile(rev, label, label + "_ITM_" + sim + "_zones.mat");
                case "marker",     f = fullfile(rev, label, label + "_ITM_" + sim + "_contour_pop_status.mat");
                case "error",      f = fullfile(rev, label, label + "_ITM_" + sim + "_part2_error.mat");
                case "status",     f = fullfile(rev, "cell_ITM_" + sim + "_contour_pop_status.mat");
                case "checkout",   f = fullfile(rev, "TF_checkout_ITM_" + sim + "_contour_pop_status.mat");
                case "summary",    f = fullfile(rev, "part2_summary_ITM_" + sim + ".csv");
            end
        end

        function id = failure_id(tc, rev, csd, label, varargin)
            tc.verifyError(@() tc.run_part2(rev, csd, varargin{:}), "p2p:Part2Failed");
            id = string(load(tc.out(rev, label, "error")).part2_error.identifier);
        end
    end

    methods (Test)
        function zones_and_population(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part2(rev, csd);
            cb = load(tc.out(rev, "L1", "cell_bound")).cell_bound_miti;
            tc.verifySize(cb, [2 10]);                       % 2 mitigations by 10 columns, K = 1
            tc.verifyEqual(cb{1, 1}, 0);
            tc.verifyEqual(cb{2, 1}, 10);
            tc.verifyEqual(cb{1, 5}, '50%');                 % P2-02: reliability as text
            % miti 0 keeps r <= 10 km: max knn 10 km (11 if the ellipsoid
            % distance rounds past 10), largest margin 30 - 3 = 27 dB
            tc.verifyTrue(ismember(cb{1, 2}, [10 11]));
            tc.verifyEqual(cb{1, 4}, 27);
            % miti 0 zone (10 km) holds the 3 km and 8 km tracts: 120 people,
            % geo IDs 1 and 2; miti 10 keeps r <= 6.67, so only the 3 km
            % tract: 100 people. Both shapes.
            tc.verifyEqual([cb{1, 8}, cb{1, 10}], [120 120]);
            tc.verifyEqual([cb{2, 8}, cb{2, 10}], [100 100]);
            tc.verifyEqual(sort(cb{1, 7}(:)).', [1 2]);
            z = load(tc.out(rev, "L1", "zones")).zones;
            tc.verifyEqual(height(z), 2);
            tc.verifyEqual(z.n_kept.', [720 432]);           % 72 x 10 and 72 x 6
            tc.verifyEqual(z.pop_convex.', [120 100]);
            tc.verifyEqual(z.reliability.', [50 50]);
            tc.verifyTrue(all(z.convex_simple & z.convex_contains_rx & z.radial_simple & z.radial_contains_rx));
            tc.verifyFalse(any(z.buffer_exceeded_convex | z.buffer_exceeded_radial));   % reach 100 km
            tc.verifyTrue(isfile(tc.out(rev, "L1", "marker")));
            st = load(tc.out(rev, "L1", "status")).cell_status;
            tc.verifyEqual(st, {'L1', 1});
            tc.verifyFalse(isfile(tc.out(rev, "L1", "checkout")));
            tc.verifyTrue(isfile(tc.out(rev, "L1", "summary")));
        end

        function reliabilities_from_row(tc)
            % P2-05: the row's reliabilities (20 50 80) win over the Rev
            % folder's (10 50 90); offsets 0, 3, 6 dB keep r <= 10, 9, 8:
            % 720, 648, 576 points at miti 0.
            L = tc.loc("L1", "reliability", [20 50 80], "offsets", [0 3 6], "mitigation_dB", 0);
            [rev, csd] = tc.make_rev(L, [10 50 90]);
            tc.run_part2(rev, csd);
            cb = load(tc.out(rev, "L1", "cell_bound")).cell_bound_miti;
            tc.verifySize(cb, [1 10 3]);
            tc.verifyEqual(squeeze(cb(1, 5, :)).', {'20%', '50%', '80%'});
            z = load(tc.out(rev, "L1", "zones")).zones;
            tc.verifyEqual(z.reliability.', [20 50 80]);
            tc.verifyEqual(z.n_kept.', [720 648 576]);
        end

        function clutter_added_when_on(tc)
            % tf_clutter 1 with 6 dB clutter keeps r <= 8: 576 points at miti 0
            L = tc.loc("L1", "tf_clutter", 1, "clutter_db", 6, "mitigation_dB", 0);
            [rev, csd] = tc.make_rev(L);
            tc.run_part2(rev, csd);
            tc.verifyEqual(load(tc.out(rev, "L1", "zones")).zones.n_kept, 576);
            % tf_clutter 0 ignores the same file: 720
            L = tc.loc("L2", "tf_clutter", 0, "clutter_db", 6, "mitigation_dB", 0);
            [rev, csd] = tc.make_rev(L);
            tc.run_part2(rev, csd);
            tc.verifyEqual(load(tc.out(rev, "L2", "zones")).zones.n_kept, 720);
        end

        function clutter_added_for_urban_and_suburban(tc)
            % tf_clutter 3: part 1 writes clutter for urban and suburban
            % points and 0 dB for the rest, so the file is added as it is.
            % 6 dB on every point keeps 576, as with tf_clutter 1. 0 dB on
            % every point (all rural) keeps 720, as with tf_clutter 0
            [rev, csd] = tc.make_rev(tc.loc("L1", "tf_clutter", 3, "clutter_db", 6, "mitigation_dB", 0));
            tc.run_part2(rev, csd);
            tc.verifyEqual(load(tc.out(rev, "L1", "zones")).zones.n_kept, 576);
            [rev, csd] = tc.make_rev(tc.loc("L2", "tf_clutter", 3, "clutter_db", 0, "mitigation_dB", 0));
            tc.run_part2(rev, csd);
            tc.verifyEqual(load(tc.out(rev, "L2", "zones")).zones.n_kept, 720);
            % The clutter file has to be from part 1's run, and has to exist
            [rev, csd] = tc.make_rev(tc.loc("L3", "tf_clutter", 3, "clutter_db", 6, "clutter_digest", "other"));
            tc.verifyEqual(tc.failure_id(rev, csd, "L3"), "p2p:Part2Inputs");
            [rev, csd] = tc.make_rev(tc.loc("L4", "tf_clutter", 3, "clutter_db", 6));
            delete(fullfile(rev, "L4", "P2108_clutter_loss_1_*.mat"));
            tc.verifyEqual(tc.failure_id(rev, csd, "L4"), "p2p:Part2Inputs");
        end

        function mitigation_list_isnt_part_of_the_row(tc)
            % Part 0 leaves array_mitigation out of part0_row, so Part 2's
            % loader has to leave it out too, or the rows would differ
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            L = p2_load_site_rev1(1, fullfile(rev, "L1"), "L1", tc.SimNumber, [csd, {'array_mitigation'; 0:10:30}]);
            tc.verifyEqual(L.rx_pts(1, 1:2), tc.Rx(1, 1:2));
        end

        function other_clutter_values_stop(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1", "tf_clutter", 2, "clutter_db", 6));
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part2Inputs");
        end

        function clutter_digest_mismatch_fails(tc)
            L = tc.loc("L1", "tf_clutter", 1, "clutter_db", 6, "clutter_digest", "other");
            [rev, csd] = tc.make_rev(L);
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part2Inputs");
            tc.verifyFalse(isfile(tc.out(rev, "L1", "marker")));
            tc.verifyFalse(isfile(tc.out(rev, "L1", "cell_bound")));
        end

        function needs_part1_marker(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1", "part1", false));
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part2Inputs");
            tc.verifyFalse(isfile(tc.out(rev, "L1", "zones")));
        end

        function part1_marker_removed_midrun(tc)
            % P2-01: part 1 starts a recompute (deletes its marker) while
            % part 2 runs the location: part 2 doesn't mark it complete
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            m1 = fullfile(rev, "L1", "L1_ITM_" + tc.SimNumber + "_dll_status.mat");
            id = tc.failure_id(rev, csd, "L1", before_mark_fn=@() delete(m1));
            tc.verifyEqual(id, "p2p:Part2Inputs");
            tc.verifyFalse(isfile(tc.out(rev, "L1", "marker")));
            tc.verifyFalse(isfile(tc.out(rev, "L1", "cell_bound")));
        end

        function part1_file_replaced_midrun(tc)
            % RT-14: a path loss file rewritten with a new digest mid-run
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            f = fullfile(rev, "L1", "ITM_pathloss_1_" + tc.SimNumber + "_L1.mat");
            id = tc.failure_id(rev, csd, "L1", before_mark_fn=@() tc.redigest(f));
            tc.verifyEqual(id, "p2p:Part2Inputs");
            tc.verifyFalse(isfile(tc.out(rev, "L1", "marker")));
        end

        function skip_recalc_and_corrupt(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part2(rev, csd);
            t1 = dir(tc.out(rev, "L1", "zones")).datenum;
            pause(1.1)
            tc.run_part2(rev, csd);                                  % unchanged: skipped
            tc.verifyEqual(dir(tc.out(rev, "L1", "zones")).datenum, t1);
            part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(1, rev, csd, 1, 0, census_file=tc.Census);   % tf_recalculate 1
            t2 = dir(tc.out(rev, "L1", "zones")).datenum;
            tc.verifyGreaterThan(t2, t1);
            fid = fopen(tc.out(rev, "L1", "cell_bound"), "w"); fwrite(fid, "junk"); fclose(fid);
            pause(1.1)
            tc.run_part2(rev, csd);                                  % corrupt output: recomputed
            tc.verifyEqual(load(tc.out(rev, "L1", "cell_bound")).cell_bound_miti{1, 8}, 120);
            % A changed mitigation in the row changes the digest: recomputed
            L = tc.loc("L1", "mitigation_dB", 5);
            [rev, csd] = tc.make_rev(L);
            tc.run_part2(rev, csd);
            tc.verifyEqual(load(tc.out(rev, "L1", "zones")).zones.mitigation_dB, 5);
        end

        function stale_outputs_deleted_on_failure(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part2(rev, csd);
            tc.verifyTrue(isfile(tc.out(rev, "L1", "cell_bound")));
            % Part 1 recomputes with clutter on and a bad clutter digest:
            % the old outputs must not survive the failed rerun
            [rev, csd] = tc.make_rev(tc.loc("L1", "tf_clutter", 1, "clutter_digest", "other"));
            tc.verifyEqual(tc.failure_id(rev, csd, "L1"), "p2p:Part2Inputs");
            tc.verifyFalse(isfile(tc.out(rev, "L1", "cell_bound")));
            tc.verifyFalse(isfile(tc.out(rev, "L1", "zones")));
            tc.verifyFalse(isfile(tc.out(rev, "L1", "marker")));
        end

        function failure_isolated(tc)
            [rev, csd] = tc.make_rev([tc.loc("L1"), tc.loc("L2", "part1", false)]);
            tc.verifyEqual(tc.failure_id(rev, csd, "L2"), "p2p:Part2Inputs");
            tc.verifyTrue(isfile(tc.out(rev, "L1", "marker")));
            st = load(tc.out(rev, "L1", "status")).cell_status;
            tc.verifyEqual(sortrows(st), {'L1', 1; 'L2', 0});
            s = readtable(tc.out(rev, "L1", "summary"), TextType="string");
            tc.verifyEqual(sort(s.data_label1).', ["L1" "L2"]);
            tc.verifyEqual(s.status(s.data_label1 == "L2"), "failed");
        end

        function no_sim_points_gives_empty_zones(tc)
            % Part 0 found no grid point (area inside 1 km): every zones row
            % keeps nothing, so step 5 draws the 1 km circle (Nick, 2026-12-21)
            [rev, csd] = tc.make_rev([tc.loc("E1", empty_grid=true), tc.loc("L2")]);
            tc.run_part2(rev, csd);
            z = load(tc.out(rev, "E1", "zones")).zones;
            tc.verifyEqual(height(z), 2);
            tc.verifyEqual(z.n_kept, [0; 0]);
            tc.verifyTrue(isfile(tc.out(rev, "E1", "marker")));
            tc.verifyGreaterThan(sum(load(tc.out(rev, "L2", "zones")).zones.n_kept), 0, "the other location is unaffected");
        end

        function empty_row_when_nothing_kept(tc)
            % P2-12: miti 100 keeps nothing; the row stays empty
            [rev, csd] = tc.make_rev(tc.loc("L1", "mitigation_dB", [0 100]));
            tc.run_part2(rev, csd);
            cb = load(tc.out(rev, "L1", "cell_bound")).cell_bound_miti;
            tc.verifyTrue(all(cellfun(@isempty, cb(2, :))));
            z = load(tc.out(rev, "L1", "zones")).zones;
            tc.verifyEqual(z.n_kept(2), 0);
            tc.verifyEqual(z.pop_convex(2), 0);
        end

        function buffer_flag_recorded(tc)
            % Reach 8 km: the miti 0 zone (10 km) passes 90% of it (7.2 km);
            % the miti 10 zone (6 km) doesn't. The location still completes.
            [rev, csd] = tc.make_rev(tc.loc("L1", "reach_km", 8));
            tc.run_part2(rev, csd);
            z = load(tc.out(rev, "L1", "zones")).zones;
            tc.verifyEqual(z.buffer_exceeded_radial.', [true false]);
            tc.verifyEqual(z.buffer_exceeded_convex.', [true false]);
            tc.verifyTrue(isfile(tc.out(rev, "L1", "marker")));
            s = readtable(tc.out(rev, "L1", "summary"), TextType="string");
            tc.verifyTrue(logical(s.buffer_exceeded(1)));
        end

        function boundary_check_recorded(tc)
            % Part 0's reach is 30 km on every azimuth and its points run out
            % to it (1 km grid); the margin is 84 - 3r dB with path loss 54 dB
            % lower. Miti 0 keeps r <= 28 km: 28/30 = 0.933, past the limit
            % min(0.9*30, 30 - 1) = 27 km, so insufficient. Miti 10 keeps
            % r <= 24 km: 24/30 = 0.8, passes.
            [rev, csd] = tc.make_rev(tc.loc("L1", "offsets", -54, "reach_km", 30));
            tc.run_part2(rev, csd);
            z = load(tc.out(rev, "L1", "zones")).zones;
            tc.verifyEqual(z.boundary_status.', ["insufficient" "pass"]);
            % The fixture lays points on a sphere and the check measures on
            % WGS84 (part 0's grid), so the ratios match to about 0.3%
            tc.verifyEqual(z.boundary_worst_ratio.', [28/30 24/30], AbsTol=0.01);
            tc.verifyTrue(isfile(tc.out(rev, "L1", "marker")), "the location still completes");
            s = readtable(tc.out(rev, "L1", "summary"), TextType="string");
            tc.verifyTrue(logical(s.boundary_insufficient(1)));
        end

        function boundary_check_uses_site_spacing(tc)
            % PLAN_sim_size.md 2026-12-22, test 4. Same zone as
            % boundary_check_recorded (reach 30 km; miti 10 keeps r <= 24 km),
            % but part 0 saved a 7 km site spacing: the limit is
            % min(0.9*30, 30 - 7) = 23 km, so 24 km is insufficient; with the
            % row's 1 km it was min(27, 29) = 27 km and passed.
            [rev, csd] = tc.make_rev(tc.loc("L1", "offsets", -54, "reach_km", 30, "site_spacing_km", 7));
            tc.run_part2(rev, csd);
            z = load(tc.out(rev, "L1", "zones")).zones;
            tc.verifyEqual(z.boundary_status.', ["insufficient" "insufficient"]);
        end

        function boundary_check_has_no_probes(tc)
            % The check reads only the grid's points: the zones table has
            % no probe column (Nick, 2026-12-22: no added path loss or points)
            [rev, csd] = tc.make_rev(tc.loc("L1", "reach_km", 30));
            tc.run_part2(rev, csd);
            z = load(tc.out(rev, "L1", "zones")).zones;
            tc.verifyFalse(ismember("boundary_probes_kept", string(z.Properties.VariableNames)));
            tc.verifyEqual(z.boundary_status.', ["pass" "pass"]);
        end

        function no_cd_and_lock_bounded(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            here = pwd;
            tc.run_part2(rev, csd);
            tc.verifyEqual(pwd, here);
            % A checkout file held by another process: the status save
            % waits, then stops with p2p:Part2Load (no endless wait)
            fclose(fopen(tc.out(rev, "L1", "checkout"), "w"));
            tc.verifyError(@() tc.run_part2(rev, csd, lock_wait_s=1), "p2p:Part2Load");
            delete(tc.out(rev, "L1", "checkout"));
        end

        function plots_when_asked(tc)
            [rev, csd] = tc.make_rev(tc.loc("L1"));
            tc.run_part2(rev, csd, tf_plot=1);
            tc.verifyNotEmpty(dir(fullfile(rev, "L1", "*.png")));
            close all force
        end

        function two_servers(tc)
            pool = gcp("nocreate");
            tc.assumeNotEmpty(pool, "needs a parallel pool");
            [rev, csd] = tc.make_rev([tc.loc("L1"), tc.loc("L2"), tc.loc("L3")]);
            root = fileparts(fileparts(mfilename("fullpath")));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            c = cellstr(folders);
            wait(parfevalOnAll(pool, @addpath, 0, fullfile(root, "src"), root, c{:}));
            f = @() part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(1, rev, csd, 0, 0, census_file=tc.Census);
            j = [parfeval(pool, f, 0), parfeval(pool, f, 0)];
            wait(j);
            tc.verifyEmpty([j.Error]);
            for L = ["L1" "L2" "L3"]
                tc.verifyEqual(load(tc.out(rev, L, "cell_bound")).cell_bound_miti{1, 8}, 120);
            end
            tc.verifyEmpty(dir(fullfile(rev, "**", "*.part_*")));
            st = load(tc.out(rev, "L1", "status")).cell_status;
            tc.verifyEqual(sum(cell2mat(st(:, 2))), 3);
        end
    end

    methods (Static)
        function redigest(f)
            S = load(f);
            S.part1_digest = "changed";
            save(f, "-struct", "S");
        end
    end
end
