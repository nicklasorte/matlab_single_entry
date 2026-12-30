classdef test_rt_part1_rev18 < matlab.unittest.TestCase
    %TEST_RT_PART1_REV18 Tests from the red team review of Part 1 rev18.
    %   The first four failed before the fixes (reviews/red-team/
    %   2026-12-29-part1-rev18.md, RT-09 to RT-12). Made-up site in
    %   Kansas, a stub ITM, no terrain. DRAFT//PRE-DECISIONAL.

    properties
        Tmp
        Stub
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
            tc.Stub = fullfile(tc.Tmp, "stub");
            mkdir(tc.Stub);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(tc.Stub));
            tc.write_stub("10");
        end
    end

    methods
        function write_stub(tc, extra)
            % Free-space loss plus extra (dB), or 9999 dB
            writelines(["function [pl, pm] = itm_p2p_mechanism_rev1(bs, rx, rel, ~, f, ~, varargin)"
                "d = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid(""km""));"
                "pl = repmat(20*log10(d) + 20*log10(f) + 32.45 + " + extra + ", 1, numel(rel)); pm = zeros(size(bs, 1), 1);"
                "end"], fullfile(tc.Stub, "itm_p2p_mechanism_rev1.m"));
            clear itm_p2p_mechanism_rev1
            rehash path
        end

        function [rev, csd] = make_rev(tc, source, freq, with_list)
            % Three towers of 20 m, tf_clutter 3. The row is saved whole, as part 0 rev13 does
            rev = fullfile(tc.Tmp, "Rev1");
            names = {'reliability', 'confidence', 'FreqMHz', 'Tpol', 'grid_spacing', 'mitigation_dB', 'tx_height_m', ...
                'bs_eirp_reductions', 'sim_scale_factor', 'tf_clutter', 'max_itm_dist_km'};
            v = {50, 50, freq, 1, 20, 0, 20, 65, 2, 3, 500};
            f = fullfile(rev, "SiteA");
            mkdir(f);
            reliability = 50;
            save(fullfile(rev, "reliability.mat"), "reliability");
            base_protection_pts = [38.5 -98.5 10];
            csd = [{'data_label1'}, names, {'base_protection_pts', 'tx_source'}; {'SiteA'}, v, {base_protection_pts, source}];
            if with_list
                csd = [csd, {'array_mitigation'; 0:10:30}];
            end
            part0_row = csd(2, :);
            sim_array_list_bs = [38.6 -98.5 20; 38.7 -98.4 20; 38.4 -98.7 20];
            sim_array_list_bs = [sim_array_list_bs, repmat([30 1 1 0 0 1], 3, 1)];
            comp_list = NaN;
            save(fullfile(f, "SiteA_sim_inputs.mat"), "part0_row");
            save(fullfile(f, "SiteA_base_protection_pts.mat"), "base_protection_pts");
            save(fullfile(f, "SiteA_sim_array_list_bs.mat"), "sim_array_list_bs");
            save(fullfile(f, "SiteA_file_1_grid_points_status.mat"), "comp_list");
        end

        function run18(~, rev, csd)
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 0, 0, 0);
        end
    end

    methods (Test)
        function rt09_engine_edit_is_noticed(tc)
            % An uncommitted 7 dB edit in the ITM function. Expected: computed again
            [rev, csd] = tc.make_rev('base_stations', 2000, false);
            tc.run18(rev, csd);
            file = fullfile(rev, "SiteA", "ITM_pathloss_1_1_SiteA.mat");
            was = load(file).pathloss;
            tc.write_stub("17");
            tc.run18(rev, csd);
            tc.verifyEqual(load(file).pathloss, was + 7, AbsTol=1e-9);
        end

        function rt10_rejected_loss_is_not_kept(tc)
            % A loss that the check refuses must not come back from the cache
            [rev, csd] = tc.make_rev('base_stations', 2000, false);
            tc.write_stub("9999");
            tc.verifyError(@() tc.run18(rev, csd), "p2p:Part1Failed");
            tc.write_stub("10");
            tc.verifyWarningFree(@() tc.run18(rev, csd));
        end

        function rt11_mitigation_list_never_stops_a_grid(tc)
            [rev, csd] = tc.make_rev('grid', 2000, true);
            tc.verifyWarningFree(@() tc.run18(rev, csd));
        end

        function rt12_frequency_checked_before_path_loss(tc)
            % P.2108 starts at 0.5 GHz. Expected: p2p:Part1Inputs, and no path computed
            [rev, csd] = tc.make_rev('base_stations', 400, false);
            tc.verifyError(@() tc.run18(rev, csd), "p2p:Part1Failed");
            e = load(fullfile(rev, "SiteA", "SiteA_ITM_1_error.mat")).part1_error;
            tc.verifyEqual(string(e.identifier), "p2p:Part1Inputs");
            tc.verifyEmpty(dir(fullfile(rev, "SiteA", "pathloss_*")));
        end

        function p2108_edit_is_noticed(tc)
            % RT-09, clutter: 5 dB more in P.2108 is computed again, and the
            % path loss comes from the cache: the stub isn't called
            [rev, csd] = tc.make_rev('base_stations', 2000, false);
            own = fullfile(tc.Tmp, "p2108_stub");             % its own folder: the ITM folder's text names the path loss cache
            mkdir(own);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(own));
            stub = fullfile(own, "p2108_terrestrial_rev1.m");
            writelines(["function L = p2108_terrestrial_rev1(~, d, p)"; "L = repmat(20, numel(d), numel(p));"; "end"], stub);
            rehash path
            tc.run18(rev, csd);
            chunk = dir(fullfile(rev, "SiteA", "pathloss_*", "*.mat"));
            writelines(["function L = p2108_terrestrial_rev1(~, d, p)"; "L = repmat(25, numel(d), numel(p));"; "end"], stub);
            clear p2108_terrestrial_rev1
            rehash path
            tc.run18(rev, csd);
            tc.verifyEqual(load(fullfile(rev, "SiteA", "P2108_clutter_loss_1_1_SiteA.mat")).clutter_loss, [25; 25; 25]);
            after = dir(fullfile(rev, "SiteA", "pathloss_*", "*.mat"));
            tc.verifyEqual({after.name}, {chunk.name});
            tc.verifyEqual([after.datenum], [chunk.datenum]);
        end

        function changed_mitigation_list_computes_nothing(tc)
            % RT-14, m5
            [rev, csd] = tc.make_rev('grid', 2000, true);
            tc.run18(rev, csd);
            marker = fullfile(rev, "SiteA", "SiteA_ITM_1_dll_status.mat");
            was = dir(marker).datenum;
            pause(1.1);
            csd{2, end} = 0;
            tc.run18(rev, csd);
            tc.verifyEqual(dir(marker).datenum, was);
        end

        function clutter_starts_at_250_m(tc)
            % RT-14, m6: 0 dB at 240 m, and P.2108's value at 260 m
            [rev, csd] = tc.make_rev('base_stations', 2000, false);
            file = fullfile(rev, "SiteA", "SiteA_sim_array_list_bs.mat");
            sim_array_list_bs = load(file).sim_array_list_bs;
            [lat, lon] = reckon(38.5, -98.5, [0.24; 0.26], [90; 90], wgs84Ellipsoid("km"));
            sim_array_list_bs(1:2, 1:2) = [lat, lon];
            save(file, "sim_array_list_bs");
            tc.run18(rev, csd);
            c = load(fullfile(rev, "SiteA", "P2108_clutter_loss_1_1_SiteA.mat")).clutter_loss;
            tc.verifyEqual(c(1), 0);
            tc.verifyEqual(c(2), p2108_terrestrial_rev1(2, 0.26, 50), AbsTol=1e-6);
            tc.verifyGreaterThan(c(2), 0);
        end
    end
end
