classdef test_part0_free_space_reach_rev1 < matlab.unittest.TestCase
    %TEST_PART0_FREE_SPACE_REACH_REV1 The free-space cut of part 0's reach, and how part 2 reads it.
    %   Synthetic sites only. Run with: runtests('test_part0_free_space_reach_rev1')

    methods (TestMethodSetup)
        function paths(tc)
            here = fileparts(mfilename("fullpath"));
            root = fileparts(here);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(here));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", "MATLAB:table:ModifiedAndSavedVarnames"]));
        end
    end

    methods (Test)
        function hand_values(tc)
            % At 7125 MHz, 20 log10(7125) = 77.0557 dB. Free-space loss at
            % 100 km is 40 + 77.0557 + 32.45 = 149.5057 dB.
            % Row 1: needs 148.5057 with 1 dB allowance: cut at 100 km.
            % Row 2: the same need, but a 50 km reach: not cut.
            % Row 3: needs 200 dB: far past the 300 km reach, not cut.
            % Row 4: needs 90 dB: 0.13 km, raised to the 2 km floor.
            need = 40 + 20*log10(7125) + 32.45 - 1;
            t = part0_free_space_reach_rev1([0 need 300; 90 need 50; 180 200 300; 270 90 30], 7125, 1);
            tc.verifyEqual(t(:, 3), [100; 50; 300; 2], AbsTol=1e-9);
            tc.verifyEqual(t(:, 4), [300; 50; 300; 30]);
            tc.verifyEqual(t(:, 1:2), [0 need; 90 need; 180 200; 270 90]);
        end

        function check_ignores_the_cut_edge_only_where_cut(tc)
            % Reach 200 km. Azimuths 0 to 179 are cut at 95 km and kept to
            % the cut; azimuth 270 is kept to 195 km of 200: past min(180,
            % 195) = 180, so only 270 is insufficient. Ratios use 200 km.
            rx = [40 -100 10];
            az = (0:359).';
            reach = 200 - 105*(az < 180);
            table = [az, zeros(360, 1), reach, repmat(200, 360, 1)];
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, 0:359, 200, 5);
            in = d <= 200 - 105*(a < 180) + 1e-6;
            bs = bs(in, :); d = d(in); a = a(in);
            margin = -10 + 20*(a < 180);
            b = p2_boundary_check_rev1(bs, rx, margin, 0, table, 5);
            tc.verifyEqual(b.status, "pass");
            tc.verifyEqual(b.worst_ratio, 95/200, AbsTol=1e-6);
            margin(a == 270 & d <= 195 + 1e-6) = 10;
            b = p2_boundary_check_rev1(bs, rx, margin, 0, table, 5);
            tc.verifyEqual(b.status, "insufficient");
            tc.verifyEqual(b.bins.azimuth_deg(b.bins.insufficient), 270);
            % Without the fourth column, the cut edge is an edge
            b = p2_boundary_check_rev1(bs, rx, -10 + 20*(a < 180), 0, table(:, 1:3), 5);
            tc.verifyEqual(b.status, "insufficient");
        end

        function zone_buffer_ignores_the_cut_edge(tc)
            rx = [40 -100 10];
            table = [(0:359).', zeros(360, 1), repmat(95, 360, 1), repmat(200, 360, 1)];
            bs = test_p2_boundary_check_rev1.radials(rx, 0:359, 95, 5);
            m = repmat(10, size(bs, 1), 1);
            z = p2_zones_rev1(bs, rx, m, m, 0, table);
            tc.verifyFalse(z.buffer_exceeded_radial || z.buffer_exceeded_convex);
            z = p2_zones_rev1(bs, rx, m, m, 0, table(:, 1:3));
            tc.verifyTrue(z.buffer_exceeded_radial);
        end

        function part0_with_the_cut_keeps_the_same_points_inside_it(tc)
            % The same site with the cut off and on: the grid with the cut is
            % the grid without it, less the points past the cut
            tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            wb = test_p2p_links_rev1.write_workbook(tmp, test_part0_rev12_e2e.links(), "Revised Table for FCC");
            for cut = [0 1]
                [c, skipped, run] = p2p_cell_sim_data_rev1(1, wb, grid_spacing=20, sim_scale_factor=7, fdr_dB=15, tf_fspl_cut=cut);   % 200 dB on boresight, 148 behind
                c = select_cell_sim_data_rev1(1, c, "R1_A");
                rev = fullfile(tmp, "Rev" + (90 + cut));
                p2p_write_rev_folder_rev1(1, rev, c, run, skipped);
                p2p_run_part0_rev1(1, rev);
                g{cut + 1} = load(fullfile(rev, "R1_A", "R1_A_sim_array_list_bs.mat")).sim_array_list_bs; %#ok<AGROW>
                t{cut + 1} = load(fullfile(rev, "R1_A", "R1_A_azi_required_pathloss.mat")).azi_required_pathloss; %#ok<AGROW>
            end
            tc.verifySize(t{1}, [size(t{1}, 1) 3], "no fourth column when the cut is off");
            tc.verifyEqual(t{2}(:, [1 2 4]), t{1});
            tc.verifyTrue(any(t{2}(:, 3) < t{2}(:, 4)) && any(t{2}(:, 3) == t{2}(:, 4)));
            rx = load(fullfile(tmp, "Rev90", "R1_A", "R1_A_base_protection_pts.mat")).base_protection_pts;
            [d, az] = distance(rx(1), rx(2), g{1}(:, 1), g{1}(:, 2), wgs84Ellipsoid("km"));
            in = d <= p2_nearest_reach_rev1(t{2}, az) + 1e-6;
            tc.verifyLessThan(nnz(in), numel(in));
            tc.verifyEqual(sortrows(round(g{2}(:, 1:3), 9)), sortrows(round(g{1}(in, 1:3), 9)));
        end

        function allowance_follows_the_reliability(tc)
            tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            wb = test_p2p_links_rev1.write_workbook(tmp, test_part0_rev12_e2e.links(), "Revised Table for FCC");
            v = @(c, n) unique(cell2mat(c(2:end, strcmp(c(1, :), n))));
            c = p2p_cell_sim_data_rev1(1, wb, fdr_dB=0);
            tc.verifyEqual([v(c, 'tf_fspl_cut') v(c, 'fspl_allowance_db')], [1 1]);
            c = p2p_cell_sim_data_rev1(1, wb, fdr_dB=0, reliability=[1 50]);
            tc.verifyEqual(v(c, 'fspl_allowance_db'), 6);
            c = p2p_cell_sim_data_rev1(1, wb, fdr_dB=0, reliability=1, fspl_allowance_db=3, tf_fspl_cut=0);
            tc.verifyEqual([v(c, 'tf_fspl_cut') v(c, 'fspl_allowance_db')], [0 3]);
        end
    end
end
