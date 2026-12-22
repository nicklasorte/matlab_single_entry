classdef test_part0_rev13 < matlab.unittest.TestCase
    %TEST_PART0_REV13 Part 0 rev13 sizing modes end to end (PLAN_sim_size.md, tests 5-7).
    %   Synthetic links only (test_part0_rev12_e2e.links). Part 0 rev12 and
    %   rev13 run on copies of the same Rev folder. Long: run in a batch job.
    %   Run with: runtests('test_part0_rev13')

    properties
        Tmp
    end

    properties (TestParameter)
        pname = struct(f699='itu_antenna_f699', fcc='fcc_101_115_cat_a', ntia='ntia_5_3_5');
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(pwd));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", "MATLAB:table:ModifiedAndSavedVarnames"]));
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
        end
    end

    methods
        function rev = make_rev(tc, name, extra)
            % One location (R1_A); extra is a struct of columns to set in its row
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, test_part0_rev12_e2e.links(), "Revised Table for FCC");
            [c, skipped, run] = p2p_cell_sim_data_rev1(1, wb, grid_spacing=20, sim_scale_factor=2, fdr_dB=0, tf_itm_dll=0);
            c = select_cell_sim_data_rev1(1, c, "R1_A");
            for f = string(fieldnames(extra)).'
                k = find(string(c(1, :)) == f);
                if isempty(k)
                    c(:, end + 1) = {char(f); extra.(f)}; %#ok<AGROW> a few columns; headers are char
                else
                    c{2, k} = extra.(f);
                end
            end
            rev = fullfile(tc.Tmp, name);
            p2p_write_rev_folder_rev1(1, rev, c, run, skipped);
        end
    end

    methods (Static)
        function v = loadv(rev, file, var)
            v = load(fullfile(rev, "R1_A", "R1_A_" + file + ".mat"), var).(var);
        end
        function [az, d] = az_dist(pp, pts)
            ell = wgs84Ellipsoid("km");
            az = azimuth(pp(1), pp(2), pts(:, 1), pts(:, 2), ell);
            d = distance(pp(1), pp(2), pts(:, 1), pts(:, 2), ell);
        end
        function step = radial_step(rev)
            % Spacing between points on the radial with the most points
            pp = test_part0_rev13.loadv(rev, "base_protection_pts", "base_protection_pts");
            b = test_part0_rev13.loadv(rev, "sim_array_list_bs", "sim_array_list_bs");
            [az, d] = test_part0_rev13.az_dist(pp, b);
            [u, ~, g] = uniquetol(mod(az, 360), 1e-6, DataScale=1);
            [~, top] = max(accumarray(g, 1));
            dd = sort(d(g == top));
            step = median(diff(dd));
            assert(numel(u) > 1 && numel(dd) > 2, "too few points on a radial");
        end
        function r = reach_at(keyhole, az)
            % Reach of the keyhole row nearest each azimuth (wrap-aware)
            off = abs(mod(az(:) - keyhole(:, 1).' + 180, 360) - 180);
            [~, i] = min(off, [], 2);
            r = keyhole(i, 3);
        end
    end

    methods (Test)
        function bound_mode_limits_points(tc)
            % Test 7. Mode 1: wider_keyhole(:,3) is the saved bound, the bound
            % used 2 x 25 m and 2 x the receive height, and no point lies past
            % the bound on its azimuth.
            rev = tc.make_rev("Rev93", struct(sizing_mode=1));
            p2p_run_part0_rev1(1, rev);
            rb = tc.loadv(rev, "reach_bound", "reach_bound");
            k = tc.loadv(rev, "wider_keyhole", "wider_keyhole");
            pp = tc.loadv(rev, "base_protection_pts", "base_protection_pts");
            tc.verifyEqual(k(:, 3), rb.bound_km, AbsTol=1e-12);
            tc.verifyEqual(rb.heights_m, [50, 2*pp(1, 3)]);
            tc.verifyEqual(rb.bound_margin_db, 20);
            b = tc.loadv(rev, "sim_array_list_bs", "sim_array_list_bs");
            [az, d] = tc.az_dist(pp, b);
            % Every sim point is a grid point inside the bound: part 0 adds
            % no points past the reach and writes no probe file (Nick,
            % 2026-12-22: the boundary check adds no path loss or points).
            tc.verifyLessThanOrEqual(d, tc.reach_at(k, az) * 1.01, "a sim point lies past the bound");
            tc.verifyFalse(isfile(fullfile(rev, "R1_A", "R1_A_probe_idx.mat")), "part 0 wrote a probe file");
            s = tc.loadv(rev, "sim_inputs", "sim_inputs");
            tc.verifyEqual(s.sizing_mode, 1);
        end

        function receive_points_rewritten_from_row(tc)
            % RT-08: an edited receive height in the row reaches
            % _base_protection_pts.mat on the next part 0 run (rev13 wrote
            % the file only when it was missing). Row height 30 m -> 45 m.
            rev = tc.make_rev("Rev96", struct());
            p2p_run_part0_rev1(1, rev);
            cs = load(fullfile(rev, "cell_sim_data.mat")).cell_sim_data;
            k = find(string(cs(1, :)) == "base_protection_pts");
            pp = cs{2, k}; pp(:, 3) = 45; cs{2, k} = pp;
            cell_sim_data = cs; save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
            p2p_run_part0_rev1(1, rev);                 % the row changed, so part 0 recomputes (RT-03)
            tc.verifyEqual(tc.loadv(rev, "base_protection_pts", "base_protection_pts"), pp);
        end

        function site_spacing_from_area_mode(tc)
            % PLAN_sim_size.md 2026-12-22, test 3. The fixture runs at 20 km
            % with factor 2, so the area-mode distance on each azimuth is
            % reach / 2. The site's spacing is min(20, max(0.25, d_max/15)),
            % saved in _site_spacing.mat, and the grid uses it: points on a
            % radial are that far apart.
            rev = tc.make_rev("Rev97", struct());
            p2p_run_part0_rev1(1, rev);
            k = tc.loadv(rev, "wider_keyhole", "wider_keyhole");
            ss = tc.loadv(rev, "site_spacing", "site_spacing");
            d_max = max(k(:, 3)) / 2;
            tc.assertLessThan(d_max, 300, "the synthetic site needs d_max under 15 x 20 km for this test");
            tc.verifyEqual(ss.d_max_km, d_max, AbsTol=1e-9);
            tc.verifyEqual(ss.run_spacing_km, 20);
            tc.verifyEqual([ss.steps_per_distance ss.min_spacing_km], [15 0.25]);
            tc.verifyEqual(ss.spacing_km, max(0.25, d_max / 15), AbsTol=1e-12);
            tc.verifyEqual(tc.radial_step(rev), ss.spacing_km, AbsTol=1e-6);
        end

        function site_spacing_floor_keeps_run_spacing(tc)
            % PLAN_sim_size.md 2026-12-22, test 2. A floor at the run
            % spacing (min_spacing_km = 20) keeps today's 20 km grid.
            rev = tc.make_rev("Rev98", struct(min_spacing_km=20));
            p2p_run_part0_rev1(1, rev);
            ss = tc.loadv(rev, "site_spacing", "site_spacing");
            tc.verifyEqual(ss.spacing_km, 20);
            tc.verifyEqual(tc.radial_step(rev), 20, AbsTol=1e-6);
        end

        function manufacturer_fb_end_to_end(tc)
            % PLAN_antenna_backlobe.md pass condition 8: the pattern is
            % normalized, so boresight needs exactly required_pathloss and
            % behind the antenna (140 to 180 degrees) required_pathloss - FB
            % (the back gain Gmax - FB minus Gmax); the record names it.
            rev = tc.make_rev("Rev99", struct(Antenna_Pattern_Str='manufacturer_fb', ant_fb_db=60, ...
                fb_from_deg=140, pattern_base='itu_antenna_f1245'));
            p2p_run_part0_rev1(1, rev);
            a = tc.loadv(rev, "azi_required_pathloss", "azi_required_pathloss");
            rp = tc.loadv(rev, "dpa_threshold", "required_pathloss");
            rec = tc.loadv(rev, "rx_pattern", "rx_pattern");
            c = load(fullfile(rev, "cell_sim_data.mat")).cell_sim_data;
            gs = c{2, strcmp(c(1, :), 'gs_azimuth')};
            at = @(az) a(find(abs(mod(a(:, 1) - az + 180, 360) - 180) == min(abs(mod(a(:, 1) - az + 180, 360) - 180)), 1), 2);
            tc.verifyEqual(at(gs), rp, AbsTol=1e-9);
            tc.verifyEqual(at(gs + 180), rp - 60, AbsTol=1e-9);
            tc.verifyEqual(rec.used, "manufacturer_fb");
            tc.verifyFalse(rec.fallback);
        end

        function each_new_name_end_to_end(tc, pname)
            % Red team RT-03: pass condition 8 for every new name, not only
            % manufacturer_fb. Boresight needs exactly required_pathloss;
            % behind the antenna required_pathloss + (back gain - Gmax).
            rev = tc.make_rev("Rev" + (9000 + strlength(pname)), struct(Antenna_Pattern_Str=pname, ...
                pattern_base='itu_antenna_f1245'));
            p2p_run_part0_rev1(1, rev);
            a = tc.loadv(rev, "azi_required_pathloss", "azi_required_pathloss");
            rp = tc.loadv(rev, "dpa_threshold", "required_pathloss");
            rec = tc.loadv(rev, "rx_pattern", "rx_pattern");
            c = load(fullfile(rev, "cell_sim_data.mat")).cell_sim_data;
            gs = c{2, strcmp(c(1, :), 'gs_azimuth')};
            gmax = c{2, strcmp(c(1, :), 'rx_ant_gain_mb')};
            dist = @(az) abs(mod(a(:, 1) - az + 180, 360) - 180);
            at = @(az) a(find(dist(az) == min(dist(az)), 1), 2);
            tc.verifyEqual(at(gs), rp, AbsTol=1e-9);
            tc.verifyEqual(at(gs + 180), rp + rec.back_gain_dbi - gmax, AbsTol=1e-9);
            tc.verifyTrue(rec.cap_applied || pname == "itu_antenna_f699");
            tc.verifyEqual(rec.used, string(pname));
        end

        function bound_points_match_factor_points(tc)
            % Test 5. Mode 1 and mode 0 (factor 8) make the same points inside
            % the shorter of the two reaches on each azimuth.
            r1 = tc.make_rev("Rev94", struct(sizing_mode=1));
            r0 = tc.make_rev("Rev95", struct(sizing_mode=0, sim_scale_factor=8));
            p2p_run_part0_rev1(1, r1); p2p_run_part0_rev1(1, r0);
            pp = tc.loadv(r1, "base_protection_pts", "base_protection_pts");
            k1 = tc.loadv(r1, "wider_keyhole", "wider_keyhole"); k0 = tc.loadv(r0, "wider_keyhole", "wider_keyhole");
            b1 = tc.loadv(r1, "sim_array_list_bs", "sim_array_list_bs"); b0 = tc.loadv(r0, "sim_array_list_bs", "sim_array_list_bs");
            [a1, d1] = tc.az_dist(pp, b1); [a0, d0] = tc.az_dist(pp, b0);
            keep1 = d1 <= 0.99 * min(tc.reach_at(k1, a1), tc.reach_at(k0, a1));
            keep0 = d0 <= 0.99 * min(tc.reach_at(k1, a0), tc.reach_at(k0, a0));
            tc.verifyGreaterThan(nnz(keep1), 10);
            p1 = sortrows(b1(keep1, 1:2)); p0 = sortrows(b0(keep0, 1:2));
            tc.verifyEqual(size(p1), size(p0), "different numbers of points inside the shorter reach");
            tc.verifyTrue(all(ismembertol(p1, p0, 1e-9, ByRows=true, DataScale=1)), "a point differs between modes");
        end
    end
end
