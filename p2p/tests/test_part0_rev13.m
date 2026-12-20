classdef test_part0_rev13 < matlab.unittest.TestCase
    %TEST_PART0_REV13 Part 0 rev13 sizing modes end to end (PLAN_sim_size.md, tests 5-7).
    %   Synthetic links only (test_part0_rev12_e2e.links). Part 0 rev12 and
    %   rev13 run on copies of the same Rev folder. Long: run in a batch job.
    %   Run with: runtests('test_part0_rev13')

    properties
        Tmp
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
        function r = reach_at(keyhole, az)
            % Reach of the keyhole row nearest each azimuth (wrap-aware)
            off = abs(mod(az(:) - keyhole(:, 1).' + 180, 360) - 180);
            [~, i] = min(off, [], 2);
            r = keyhole(i, 3);
        end
    end

    methods (Test)
        function factor_mode_matches_rev12(tc)
            % Test 6. Default mode 0: rev13 writes the same keyhole, required
            % path loss, and points as rev12 on the same Rev folder.
            rev = tc.make_rev("Rev91", struct());
            copyfile(rev, fullfile(tc.Tmp, "Rev92"));
            rev12 = fullfile(tc.Tmp, "Rev92");
            movefile(fullfile(rev12, "Rev91_array_dist_pl.mat"), fullfile(rev12, "Rev92_array_dist_pl.mat"));
            p2p_run_part0_rev1(1, rev);                       % calls rev13
            t = load(fullfile(rev12, "cell_sim_data.mat")).cell_sim_data;
            a = load(fullfile(rev12, "Rev92_array_dist_pl.mat")).array_dist_pl;
            old = cd(rev12); restore = onCleanup(@() cd(old));
            part0_grid_pts_azi_pathloss_folders_rev12_custant(1, 92, 25, 62.5, 20, rev12, 0, t, a, 2, 0, 7125, 0);
            clear restore
            for f = ["wider_keyhole", "azi_required_pathloss", "sim_array_list_bs"]
                tc.verifyEqual(tc.loadv(rev, f, f), tc.loadv(rev12, f, f), f, AbsTol=1e-9);
            end
            tc.verifyFalse(isfile(fullfile(rev, "R1_A", "R1_A_reach_bound.mat")), "mode 0 wrote a reach bound");
        end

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
            tc.verifyLessThanOrEqual(d, tc.reach_at(k, az) * 1.01, "a point lies past the bound");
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
