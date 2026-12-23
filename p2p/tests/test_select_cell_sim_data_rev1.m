classdef test_select_cell_sim_data_rev1 < matlab.unittest.TestCase
    %TEST_SELECT_CELL_SIM_DATA_REV1 Tests for select_cell_sim_data_rev1 and the build, select, write split.
    %   Synthetic links only. Run with: runtests('test_select_cell_sim_data_rev1')

    properties
        Workbook
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.Workbook = test_p2p_links_rev1.write_workbook(folder, test_p2p_links_rev1.synthetic_links(), ...
                "Revised Table for FCC");
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:SitesSkipped"));
        end
    end

    methods (Test)
        function keeps_requested_rows(tc)
            c = {'data_label1', 'x'; 'A', 1; 'B', 2; 'C', 3};
            tc.verifyEqual(select_cell_sim_data_rev1(1, c, "B"), c([1 3], :));
            % Order follows cell_sim_data, not the request
            tc.verifyEqual(select_cell_sim_data_rev1(1, c, ["C" "A"]), c([1 2 4], :));
        end

        function select_errors(tc)
            c = {'data_label1', 'x'; 'A', 1; 'B', 2};
            tc.verifyError(@() select_cell_sim_data_rev1(1, c, "Z"), "p2p:Select");
            tc.verifyError(@() select_cell_sim_data_rev1(1, [c; {'A', 3}], "A"), "p2p:Select");
            tc.verifyError(@() select_cell_sim_data_rev1(1, {'label', 'x'; 'A', 1}, "A"), "p2p:Select");
        end

        function build_select_write_matches_init(tc)
            % The split steps give the same Rev folder as init with data_label1
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            [all_sites, skipped, run] = p2p_cell_sim_data_rev1(1, tc.Workbook, grid_spacing=20, fdr_dB=0, max_rx_freq_mhz=Inf);
            tc.verifyEqual(size(all_sites, 1) - 1, 5);          % every site the synthetic links give
            one = select_cell_sim_data_rev1(1, all_sites, "L1_A");
            p2p_write_rev_folder_rev1(1, fullfile(tmp, "Rev3"), one, run, skipped, tf_array_dist_pl=false);
            c_init = init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev4"), data_label1="L1_A", ...
                grid_spacing=20, fdr_dB=0, max_rx_freq_mhz=Inf, tf_array_dist_pl=false);
            split = load(fullfile(tmp, "Rev3", "cell_sim_data.mat")).cell_sim_data;
            tc.verifyEqual(split, c_init);
            tc.verifyEqual(readtable(fullfile(tmp, "Rev3", "skipped_sites.csv")), ...
                readtable(fullfile(tmp, "Rev4", "skipped_sites.csv")));
        end
    end
end
