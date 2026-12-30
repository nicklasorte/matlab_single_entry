classdef test_rt_part0_rev15 < matlab.unittest.TestCase
    %TEST_RT_PART0_REV15 Red team tests of the shared Part 0 (2026-12-30).
    %   One method for each confirmed finding of
    %   reviews/red-team/2026-12-30-part0-rev15.md, and for the mutants that
    %   the first tests missed (RT-28). Made-up sites. Needs MATLAB_SINGLE_ENTRY.
    %   Run with: runtests('test_rt_part0_rev15')
    %   DRAFT//PRE-DECISIONAL.

    properties
        Tmp
    end

    methods (TestClassSetup)
        function paths(tc)
            mse = string(getenv("MATLAB_SINGLE_ENTRY"));
            tc.assumeTrue(mse ~= "" && isfolder(mse), "Set MATLAB_SINGLE_ENTRY.");
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(mse, "p2p")));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = [folders; fullfile(mse, "p2p", "src")].'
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
                csd = [csd; struct2cell(s).']; %#ok<AGROW> a few sites
            end
        end
        function v = value(rev, label, name)
            v = load(fullfile(rev, label, label + "_" + name + ".mat")).(name);
        end
    end
    methods
        function rev = rev_folder(tc)
            rev = fullfile(tc.Tmp, "Rev7");
            if ~isfolder(rev)
                mkdir(rev);
            end
        end
    end

    methods (Test)
        function rt18_flat_gain_is_a_named_pattern(tc)
            % Nick, 2026-12-30: a flat gain is a custom pattern, flat_gain.
            % 30 dBi: -138.7 + 0 + 20 - 6 + 0 - 30 + 0 = -154.7 dBm, and the
            % required path loss is ceil(65 + 154.7) = 220 dB on every azimuth.
            % An older row (TF_Custom_Ant_Pattern 0, no name) gives the same files
            rev = tc.rev_folder();
            part0_sim_points_rev15(1, rev, tc.rows(struct(rx_ant_gain_mb=30, TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='flat_gain'), struct(rx_ant_gain_mb=30)));
            tc.verifyEqual(tc.value(rev, "S1", "dpa_threshold"), -154.7, AbsTol=1e-9);
            azi = tc.value(rev, "S1", "azi_required_pathloss");
            tc.verifyEqual(unique(azi(:, 2)), 220);
            for name = ["dpa_threshold", "azi_required_pathloss", "custom_antenna_pattern", "sim_array_list_bs", "site_spacing"]
                tc.verifyEqual(tc.value(rev, "S1", name), tc.value(rev, "S2", name), name);
            end
        end

        function rt18_flat_row_with_a_dish_name_stops(tc)
            % TF_Custom_Ant_Pattern 0 says flat, and the name says dish. The
            % limit went by the name, so it lost the flat gain
            for name = ["itu_antenna_aperec015v01", "itu_antenna_appendix8_annex3"]
                csd = tc.rows(struct(rx_ant_gain_mb=30, Antenna_Pattern_Str=char(name)));
                tc.verifyError(@() part0_dpa_threshold_rev1(1, csd(2, :), csd(1, :).', 65), "p2p:Part0Threshold", name);
            end
        end

        function rt305_flat_name_with_a_beamwidth_stops(tc)
            % flat_gain and a 10 degree beamwidth say two things
            rev = tc.rev_folder();
            tc.verifyError(@() part0_sim_points_rev15(1, rev, tc.rows(struct(Antenna_Pattern_Str='flat_gain', ant_hor_beamwidth=10, min_ant_loss=20))), "agg:Part0Failed");
            tc.verifyEqual(load(fullfile(rev, "S1", "S1_part0_error.mat")).part0_error.identifier, 'p2p:Part0Pattern');
        end

        function rt19_new_code_ignores_older_codes_caches(tc)
            % An older version of the buffer code made a 15 km circle and
            % left it in the cache. The code hash differs, so the site is
            % computed again, and the buffer belongs at 30 km: the farthest
            % point is within one 2 km step of 30 km
            csd = tc.rows(struct());
            rev = tc.rev_folder();
            part0_sim_points_rev15(1, rev, csd);
            d = dir(fullfile(rev, "S1", "S1_base_buffer_*.mat"));
            tc.assertNumElements(d, 1);
            [lat, lon] = scircle1(38.5, -98.5, km2deg(15));
            base_buffer = [lat, lon];
            save(fullfile(d.folder, d.name), "base_buffer");
            f = fullfile(rev, "S1", "S1_sim_inputs.mat");
            s = load(f);
            s.part0_code_sha256 = "an older version";
            save(f, "-struct", "s");
            r = part0_sim_points_rev15(1, rev, csd);
            tc.assertEqual(r.status, "computed");
            bs = tc.value(rev, "S1", "sim_array_list_bs");
            tc.verifyGreaterThan(max(distance(38.5, -98.5, bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"))), 27.9);
        end

        function rt20_a_changed_filter_recomputes(tc)
            % The same filter text with another limit: points north of 38.5,
            % then north of 38.6. The function's text doesn't hold the limit,
            % so the caller has to give a hash, and a call without one stops
            csd = tc.rows(struct());
            rev = tc.rev_folder();
            part0_sim_points_rev15(1, rev, csd, point_filter_fn=north_of(38.5), point_filter_sha="38.5");
            r = part0_sim_points_rev15(1, rev, csd, point_filter_fn=north_of(38.6), point_filter_sha="38.6");
            tc.verifyEqual(r.status, "computed");
            bs = tc.value(rev, "S1", "sim_array_list_bs");
            tc.verifyGreaterThan(min(bs(:, 1)), 38.6);
            tc.verifyError(@() part0_sim_points_rev15(1, rev, csd, point_filter_fn=north_of(38.6)), "agg:Part0");
        end

        function rt21_compiled_app_records_its_build(tc)
            % A compiled app can't read its source. The commit in its build
            % info tells one build from the next. isdeployed is replaced
            fake = fullfile(tc.Tmp, "fake");
            mkdir(fake);
            writelines(["function tf = isdeployed()"; "tf = true;"; "end"], fullfile(fake, "isdeployed.m"));
            info = fullfile(fake, "p2p_build_info_rev1.csv");
            writelines(["name,commit"; "matlab_single_entry,1111111"], info);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fake));
            tc.assertTrue(isdeployed());
            for mode = ["grid", "base_stations", "ue_grid"]
                tc.verifyEqual(part0_code_sha256_rev1(mode), "compiled app 1111111", mode);
            end
            writelines(["name,commit"; "matlab_single_entry,2222222"], info);
            tc.verifyEqual(part0_code_sha256_rev1("grid"), "compiled app 2222222");
        end

        function rt22_other_sites_first(tc)
            % A server on another computer holds S1, and never finishes. S2
            % and S3 are done before this server waits for S1: when the wait
            % starts, both have their markers. The claim is 3 s old when it
            % counts as left over, so S1 is taken over
            rev = tc.rev_folder();
            mkdir(fullfile(rev, "S1"));
            writelines("another computer, process 1, 2026-01-01 00:00:00", fullfile(rev, "S1", "S1_part0_claim.txt"));
            r = part0_sim_points_rev15(1, rev, tc.rows(struct(), struct(), struct()), table(), claim_wait_s=60, claim_stale_s=3);
            tc.verifyEqual(r.status.', ["computed", "computed", "computed"]);
            when = @(s) dir(fullfile(rev, s, s + "_file_7_grid_points_status.mat")).datenum;
            tc.verifyGreaterThan(when("S1"), max(when("S2"), when("S3")));
        end

        function rt22_default_wait_outlasts_a_dead_servers_claim(tc)
            % A server on another computer died just after it made its claim.
            % The claim counts as left over after claim_stale_s (900 s), so a
            % server that waits less (300 s) fails the site and never takes it
            text = fileread(which("part0_sim_points_rev15"));
            default = @(name) str2double(regexp(text, "opts\." + name + " [^\n]*= (\d+)", "tokens", "once"));
            tc.verifyGreaterThan(default("claim_wait_s"), default("claim_stale_s"));
        end

        function rt23_a_folder_that_cant_be_written_leaves_the_others(tc)
            % S2's folder is read-only. S1, S3, and S4 still run, and the
            % error at the end names S2
            tc.assumeTrue(isunix, "Uses chmod");
            rev = tc.rev_folder();
            mkdir(fullfile(rev, "S2"));
            system("chmod 555 '" + fullfile(rev, "S2") + "'");
            tc.addTeardown(@() system("chmod 755 '" + fullfile(rev, "S2") + "'"));
            id = ""; msg = "";
            try
                part0_sim_points_rev15(1, rev, tc.rows(struct(), struct(), struct(), struct()));
            catch e
                id = string(e.identifier); msg = string(e.message);
            end
            tc.verifyEqual(id, "agg:Part0Failed");
            tc.verifySubstring(msg, "S2");
            for s = ["S1", "S3", "S4"]
                tc.verifyTrue(isfile(fullfile(rev, s, s + "_file_7_grid_points_status.mat")), s);
            end
        end

        function rt24_old_entry_names_the_failed_sites(tc)
            % S1 and S3 have a blank bandwidth. The old entry function's
            % error must name both sites
            rev = tc.rev_folder();
            csd = tc.rows(struct(rx_if_bw_mhz=NaN), struct(), struct(rx_if_bw_mhz=NaN));
            msg = "";
            try
                part0_grid_pts_azi_pathloss_folders_rev13_custant(1, 7, 35, 65, 5, rev, 0, csd, [], 1, 0, 2000, 0, 0);
            catch e
                msg = string(e.message);
            end
            tc.verifySubstring(msg, "S1");
            tc.verifySubstring(msg, "S3");
        end

        function rt25_a_corrected_column_name_recomputes(tc)
            % sim_radius_km stays 30, and tf_fspl_cut = 1 was typed
            % tf_fspl_cutt, so the first run had no cut. With the name
            % corrected, the reach stops at the free-space distance:
            % 180 dB + 1 dB is 13,381 km at 2,000 MHz, so use a low EIRP:
            % 65 - 100 = -35 dBm needs ceil(-35 + 114.7) = 80 dB, and 81 dB
            % of free-space loss is 0.134 km (free space at 1 km is 98.47 dB).
            % part0_free_space_reach_rev1 never goes below 2 km
            csd = tc.rows(struct(bs_eirp_reductions=-35));
            csd = [csd, {'tf_fspl_cutt'; 1}];
            rev = tc.rev_folder();
            part0_sim_points_rev15(1, rev, csd);
            csd{1, end} = 'tf_fspl_cut';
            r = part0_sim_points_rev15(1, rev, csd);
            tc.verifyEqual(r.status, "computed");
            azi = tc.value(rev, "S1", "azi_required_pathloss");
            tc.verifyEqual(max(azi(:, 3)), 2);
        end

        function rt27_blank_tx_source_is_the_grid(tc)
            % The help says that a blank tx_source is the grid. Part 1
            % (own_heights) takes [], NaN, and missing for blank too
            for v = {[], NaN, missing}
                rev = fullfile(tc.Tmp, "Rev" + (100 + randi(1e6)));
                mkdir(rev);
                csd = [tc.rows(struct()), {'tx_source'; v{1}}];
                status = "stopped";
                try
                    status = part0_sim_points_rev15(1, rev, csd).status;
                catch
                end
                tc.verifyEqual(status, "computed", class(v{1}));
            end
        end

        function rt26_no_optional_file_of_the_older_inputs(tc)
            % sizing_mode 1 writes _reach_bound.mat, and a named pattern
            % writes _rx_pattern.mat. After a change to sizing_mode 2 and a
            % flat gain, neither describes the site any more
            rev = tc.rev_folder();
            s = struct(sizing_mode=1, TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='itu_antenna_f1245', rx_ant_gain_mb=38, bs_eirp_reductions=20);
            part0_sim_points_rev15(1, rev, tc.rows(s));
            tc.assertTrue(isfile(fullfile(rev, "S1", "S1_reach_bound.mat")));
            part0_sim_points_rev15(1, rev, tc.rows(struct()));
            tc.verifyFalse(isfile(fullfile(rev, "S1", "S1_reach_bound.mat")));
            tc.verifyFalse(isfile(fullfile(rev, "S1", "S1_rx_pattern.mat")));
        end

        function rt28_dish_radials_start_at_the_highest_gain(tc)
            % The two satellites in either order give the same grid: the
            % radials start at 240 degrees, the lower satellite, both times
            s = struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='itu_antenna_aperec015v01', gs_azimuth=[121 240], gs_elevation=[30 20], rx_ant_gain_mb=38);
            rev = tc.rev_folder();
            part0_sim_points_rev15(1, rev, tc.rows(s));
            a = tc.value(rev, "S1", "sim_array_list_bs");
            s.gs_azimuth = [240 121]; s.gs_elevation = [20 30];
            part0_sim_points_rev15(1, rev, tc.rows(s));
            tc.verifyEqual(tc.value(rev, "S1", "sim_array_list_bs"), a);
        end

        function rt28_dish_takes_one_receive_point(tc)
            s = struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='itu_antenna_aperec015v01', gs_azimuth=120, gs_elevation=30, ...
                base_protection_pts=[38.5 -98.5 10; 38.51 -98.5 10]);
            rev = tc.rev_folder();
            tc.verifyError(@() part0_sim_points_rev15(1, rev, tc.rows(s)), "agg:Part0Failed");
            err = load(fullfile(rev, "S1", "S1_part0_error.mat")).part0_error;
            tc.verifyEqual(err.identifier, 'p2p:Part0Pattern');
        end

        function rt28_one_radius_ignores_the_table(tc)
            % sizing_mode 2 with 30 km and a table that reaches the 180 dB at
            % 80 km. Spacing: 30 km / 15 steps = 2 km. From the table it would
            % be 80/15 = 5.3 km, so the run's 5 km
            rev = tc.rev_folder();
            part0_sim_points_rev15(1, rev, tc.rows(struct()), table(), array_dist_pl=[(1:500).', 100 + (1:500).']);
            tc.verifyEqual(tc.value(rev, "S1", "site_spacing").spacing_km, 2, AbsTol=1e-12);
        end

        function rt28_copied_folder_gets_a_new_marker(tc)
            % A copy can leave the marker older than _sim_inputs.mat, and
            % Part 1 wants it no older. The site is skipped, with a new marker
            rev = tc.rev_folder();
            part0_sim_points_rev15(1, rev, tc.rows(struct()));
            marker = fullfile(rev, "S1", "S1_file_7_grid_points_status.mat");
            tc.assertTrue(java.io.File(char(marker)).setLastModified(1.0e12));       % 2001
            r = part0_sim_points_rev15(1, rev, tc.rows(struct()));
            tc.verifyEqual(r.status, "skipped");
            tc.verifyGreaterThanOrEqual(dir(marker).datenum, dir(fullfile(rev, "S1", "S1_sim_inputs.mat")).datenum);
        end
    end
end

function f = north_of(limit)
f = @(~, bs, ~) bs(bs(:, 1) > limit, :);
end
