classdef test_part0_grid_site_rev1 < matlab.unittest.TestCase
    %TEST_PART0_GRID_SITE_REV1 The shared Part 0's single-entry mode: what is new in it.
    %   sizing_mode 2 (one radius), a height for each site, the satellite
    %   dish, and how a finished site is skipped. The other Part 0 tests
    %   cover what it took over. Made-up sites.
    %   DRAFT//PRE-DECISIONAL.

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
        end
    end
    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Static)
        function csd = rows(varargin)
            % One struct of changes for each site, labeled S1, S2, ...
            base = struct(data_label1='S', base_protection_pts=[38.5 -98.5 10], base_polygon=[38.5 -98.5], reliability=50, confidence=50, ...
                FreqMHz=2000, Tpol=1, grid_spacing=5, mitigation_dB=0, tx_height_m=35, bs_eirp_reductions=65, sim_scale_factor=1, ...
                tf_clutter=0, max_itm_dist_km=500, sizing_mode=2, sim_radius_km=30, rx_if_bw_mhz=1, Noise_TempK=100, in_ratio=-6, X_POL_dB=0, ...
                rx_ant_gain_mb=-10, fdr_dB=0, required_pathloss=0, min_azimuth=0, max_azimuth=360, ant_hor_beamwidth=360, min_ant_loss=0, ...
                TF_Custom_Ant_Pattern=0, tf_ant_square=0, Antenna_Pattern_Str='', gs_azimuth=0, gs_elevation=0, ant_diamter_m=5, ant_efficiency=0.6);
            csd = fieldnames(base).';
            for k = 1:nargin
                s = base;
                s.data_label1 = sprintf('S%d', k);
                for f = string(fieldnames(varargin{k})).'
                    s.(f) = varargin{k}.(f);
                end
                csd = [csd; struct2cell(s).']; %#ok<AGROW> one or two sites
            end
        end
        function v = value(rev, label, name)
            v = load(fullfile(rev, label, label + "_" + name + ".mat"));
            if isfield(v, name)
                v = v.(name);
            end
        end
    end

    methods
        function [rev, r] = go(tc, csd, varargin)
            rev = fullfile(tc.Tmp, "Rev7");
            if ~isfolder(rev)
                mkdir(rev);
            end
            r = part0_sim_points_rev15(1, rev, csd, table(), varargin{:});
        end
    end

    methods (Test)
        function one_radius_needs_no_table(tc)
            % sizing_mode 2 with 30 km: the reach is 30 km on every azimuth.
            % Spacing: 30 km / 15 steps = 2 km, less than the run's 5 km.
            % Threshold: -138.7 + 0 + 20 - 6 + 0 + 10 + 0 = -114.7 dBm, so the
            % required path loss is ceil(65 + 114.7) = 180 dB
            [rev, r] = tc.go(tc.rows(struct()));
            tc.verifyEqual(r.status, "computed");
            azi = tc.value(rev, "S1", "azi_required_pathloss");
            tc.verifyEqual(azi, [(0:360).', repmat([180 30], 361, 1)]);
            tc.verifyEqual(tc.value(rev, "S1", "site_spacing").spacing_km, 2, AbsTol=1e-12);
            bs = tc.value(rev, "S1", "sim_array_list_bs");
            d = distance(38.5, -98.5, bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
            tc.verifyLessThanOrEqual(max(d), 30.1);
            tc.verifyGreaterThan(max(d), 27.9);              % within one step of the edge
            tc.verifyEqual(bs(:, 5), (1:size(bs, 1)).');
        end

        function each_site_has_its_height(tc)
            % Nick, 2026-12-29: height is an input of each site
            rev = tc.go(tc.rows(struct(tx_height_m=20), struct(tx_height_m=35)), rev_inputs=struct(tx_height_m=25));
            a = tc.value(rev, "S1", "sim_array_list_bs");
            b = tc.value(rev, "S2", "sim_array_list_bs");
            tc.verifyEqual(unique(a(:, 3)), 20);
            tc.verifyEqual(unique(b(:, 3)), 35);
            tc.verifyEqual(a(:, 1:2), b(:, 1:2));
        end

        function table_modes_still_refuse_another_height(tc)
            % The area-mode table was made for the Rev folder's height
            dist_pl = [(1:500).', 100 + (1:500).'];
            f = @() tc.go(tc.rows(struct(sizing_mode=0)), array_dist_pl=dist_pl, rev_inputs=struct(tx_height_m=25));
            tc.verifyError(f, "agg:Part0Failed");
            err = load(fullfile(tc.Tmp, "Rev7", "S1", "S1_part0_error.mat")).part0_error;
            tc.verifyEqual(err.identifier, 'p2p:AreaTable');
        end

        function missing_radius_stops(tc)
            tc.verifyError(@() tc.go(tc.rows(struct(sim_radius_km=NaN))), "agg:Part0Failed");
            err = load(fullfile(tc.Tmp, "Rev7", "S1", "S1_part0_error.mat")).part0_error;
            tc.verifyEqual(err.identifier, 'p2p:SimInputs');
        end

        function dish_has_the_aggregates_gain(tc)
            % A dish on two satellites. The gain by azimuth is the aggregate's
            % (rx_horizon_gain_rev3), the higher of the two, and it isn't
            % taken out twice: the threshold has 0 dBi, -138.7 + 20 - 6 =
            % -124.7 dBm, so the required path loss is ceil(65 + 124.7) = 190
            % dB plus the gain toward each azimuth
            s = struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='itu_antenna_aperec015v01', gs_azimuth=[120 240], gs_elevation=[30 20], ...
                rx_ant_gain_mb=38);
            rev = tc.go(tc.rows(s));
            az = (0:360).';
            g = max(rx_horizon_gain_rev3(1, az, [120 240], [30 20], 5, 2000, 0.6), [], 2);
            azi = tc.value(rev, "S1", "azi_required_pathloss");
            tc.verifyEqual(azi(:, 2), 190 + g, AbsTol=1e-9);
            tc.verifyLessThan(max(azi(:, 2)), 200);           % not 190 + 38: the dish looks above the horizon
            [~, k] = max(azi(:, 2));
            tc.verifyEqual(azi(k, 1), 240);                   % the lower satellite is nearer the horizon
        end

        function skip_and_what_undoes_it(tc)
            % Same inputs: skipped. Another table, another run input for a
            % blank cell, and an edited row: computed again. A changed
            % array_mitigation list: skipped
            csd = tc.rows(struct());
            t1 = [(1:500).', 100 + (1:500).'];
            tc.go(csd, array_dist_pl=t1);
            [~, r] = tc.go(csd, array_dist_pl=t1);
            tc.verifyEqual(r.status, "skipped");
            [~, r] = tc.go([csd, {'array_mitigation'; 0:10:30}], array_dist_pl=t1);
            tc.verifyEqual(r.status, "skipped");
            [~, r] = tc.go(csd, array_dist_pl=t1 + 1);
            tc.verifyEqual(r.status, "computed");
            [~, r] = tc.go(csd, array_dist_pl=t1 + 1, rev_inputs=struct(Tpol=0));
            tc.verifyEqual(r.status, "computed");
            [~, r] = tc.go(tc.rows(struct(sim_radius_km=20)), array_dist_pl=t1 + 1, rev_inputs=struct(Tpol=0));
            tc.verifyEqual(r.status, "computed");
        end

        function grid_can_start_under_1_km(tc)
            % min_dist_km 0.1 with a 0.1 km spacing and a 3 km radius: the
            % closest point is 0.1 km out. Without the column, it's 1 km out
            csd = tc.rows(struct(grid_spacing=0.1, sim_radius_km=3));
            csd = [csd, {'min_spacing_km', 'min_dist_km'; 0.1, 0.1}];
            rev = tc.go(csd);
            km = @(bs) distance(38.5, -98.5, bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
            tc.verifyEqual(min(km(tc.value(rev, "S1", "sim_array_list_bs"))), 0.1, AbsTol=1e-6);
            rev = tc.go(csd(:, 1:end - 1));
            tc.verifyEqual(min(km(tc.value(rev, "S1", "sim_array_list_bs"))), 1, AbsTol=1e-6);
            tc.verifyError(@() part0_min_dist_rev1("min_dist_km", {2}), "p2p:SimInputs");
            tc.verifyEqual(part0_min_dist_rev1(["a", "min_dist_km"], {1, []}), 1);
        end

        function other_parts_results_stay(tc)
            % The aggregate's Part 0 deletes files it doesn't know. The grid's
            % doesn't: a path loss cache and a zone file stay
            rev = tc.go(tc.rows(struct()));
            keep = fullfile(rev, "S1", ["S1_zone.mat", "ITM_pathloss_1_7_S1.mat"]);
            x = 1;
            save(keep(1), "x"); save(keep(2), "x");
            [~, r] = tc.go(tc.rows(struct(sim_radius_km=20)));
            tc.verifyEqual(r.status, "computed");
            tc.verifyTrue(all(isfile(keep)));
        end

        function points_go_through_the_filter(tc)
            % A filter that keeps the points north of the site
            north = @(~, bs, info) bs(bs(:, 1) > info.base_protection_pts(1), :);
            rev = tc.go(tc.rows(struct()), point_filter_fn=north, point_filter_sha="north");
            bs = tc.value(rev, "S1", "sim_array_list_bs");
            tc.verifyGreaterThan(size(bs, 1), 10);
            tc.verifyGreaterThan(min(bs(:, 1)), 38.5);
        end

        function one_bad_site_leaves_the_others(tc)
            here = pwd;
            tc.verifyError(@() tc.go(tc.rows(struct(sim_radius_km=NaN), struct())), "agg:Part0Failed");
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "Rev7", "S2", "S2_file_7_grid_points_status.mat")));
            tc.verifyFalse(isfile(fullfile(tc.Tmp, "Rev7", "S1", "S1_file_7_grid_points_status.mat")));
            tc.verifyEqual(pwd, here);
        end

        function code_lists_are_complete(tc)
            % Every function of p2p/src and src that each mode runs is hashed
            src = string(fileparts(which("part0_grid_site_rev1")));
            near = [src, fullfile(fileparts(fileparts(src)), "src")];
            used = @(f) names_in(string(matlab.codetools.requiredFilesAndProducts(cellstr(fullfile(src, f)))), near);
            [~, grid] = part0_code_sha256_rev1("grid");
            [~, towers] = part0_code_sha256_rev1("base_stations");
            tc.verifyEmpty(setdiff(used("part0_grid_site_rev1.m"), grid));
            tc.verifyEmpty(setdiff(used("part0_base_stations_rev3.m"), towers));
            tc.verifyEmpty(setdiff(used("part0_ue_grid_rev1.m"), towers));
            tc.verifyEmpty(setdiff(used("part0_sim_points_rev15.m"), [grid; towers]));
            tc.verifyNotEqual(part0_code_sha256_rev1("grid"), part0_code_sha256_rev1("base_stations"));
        end

        function two_servers_on_one_folder(tc)
            % Two workers start on the same three sites. Expected: no error,
            % no temporary or claim file left, and one server's results
            tc.assumeNotEmpty(ver("parallel"));
            pool = gcp("nocreate");
            if isempty(pool)
                pool = parpool("Processes", 2);
                tc.addTeardown(@() delete(pool));
            end
            p = path;
            parfevalOnAll(pool, @() path(p), 0);
            csd = tc.rows(struct(), struct(tx_height_m=20), struct(sim_radius_km=20));
            rev = fullfile(tc.Tmp, "Rev8"); mkdir(rev);
            job = [parfeval(pool, @part0_sim_points_rev15, 1, 1, rev, csd, table()), parfeval(pool, @part0_sim_points_rev15, 1, 1, rev, csd, table())];
            r = [fetchOutputs(job(1)); fetchOutputs(job(2))];
            tc.verifyTrue(all(ismember(r.status, ["computed", "skipped"])));
            one = tc.go(csd);
            for s = ["S1", "S2", "S3"]
                left = string({dir(fullfile(rev, s)).name});
                tc.verifyFalse(any(endsWith(left, ".part.mat") | contains(left, "claim")));
                tc.verifyEqual(tc.value(rev, s, "sim_array_list_bs"), tc.value(one, s, "sim_array_list_bs"));
            end
        end
    end
end

function n = names_in(files, folders)
[f, n] = fileparts(files(:));
n = unique(n(ismember(f, folders)));
end
