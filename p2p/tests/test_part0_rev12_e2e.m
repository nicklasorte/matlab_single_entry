classdef test_part0_rev12_e2e < matlab.unittest.TestCase
    %TEST_PART0_REV12_E2E Part 0 rev12 end to end on synthetic links (red team RT-03, RT-04).
    %   Builds cell_sim_data from a synthetic workbook, writes a Rev folder,
    %   and runs part 0 through p2p_run_part0_rev1. Checks per-location inputs
    %   and EIRP, that an edited row is recomputed on rerun, and that
    %   tf_recalc = 1 recomputes an unchanged folder. Synthetic data only.
    %   Run with: runtests('test_part0_rev12_e2e')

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

    methods (Static)
        function links = links()
            % Synthetic interior points, no study link values
            links = table();
            links.("Study LINK ID") = ["R1"; "R2"];
            links.A_LAT_WGS84 = [38.5; 41.0];
            links.A_LON_WGS84 = [-98.5; -100.0];
            links.B_LAT_WGS84 = [38.9; 41.3];
            links.B_LON_WGS84 = [-98.1; -100.5];
            links.A_RAD_BW = [30; 30];
            links.B_RAD_BW = [30; 30];
            links.("A_Original Freq1") = [7150; 7200];
            links.("B_Original Freq1") = [7450; 7440];
            links.A_ANT_GAIN = [40.8; 38.0];
            links.B_ANT_GAIN = [40.8; 38.0];
            links.A_ANT_DIA = [1.8; 1.2];
            links.B_ANT_DIA = [1.8; 1.2];
            links.A_ANT_HT = [30; 20];
            links.B_ANT_HT = [30; 20];
            links.A_ANT_3DBBW = [1.5; 2.4];
            links.B_ANT_3DBBW = [1.5; 2.4];
            links.A_SITE_GND_HT = [400; 800];
            links.B_SITE_GND_HT = [400; 800];
        end
    end

    methods
        function [rev, c] = make_rev(tc, name, labels)
            wb = test_p2p_links_rev1.write_workbook(fullfile(tc.Tmp), test_part0_rev12_e2e.links(), "Revised Table for FCC");
            [c, skipped, run] = p2p_cell_sim_data_rev1(1, wb, grid_spacing=20, sim_scale_factor=2, fdr_dB=0, tf_itm_dll=0);
            c = select_cell_sim_data_rev1(1, c, labels);
            rev = fullfile(tc.Tmp, name);
            p2p_write_rev_folder_rev1(1, rev, c, run, skipped);
        end
    end

    methods (Test)
        function per_location_inputs_and_eirp(tc)
            [rev, c] = tc.make_rev("Rev81", ["R1_A", "R2_A"]);
            hdr = string(c(1, :));
            r = find(string(c(:, 1)) == "R2_A");
            c{r, hdr == "grid_spacing"} = 30;          % R2_A's own values; R1_A keeps 20 and the default EIRP
            c{r, hdr == "bs_eirp_reductions"} = 52.5;
            cell_sim_data = c; save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
            p2p_run_part0_rev1(1, rev);
            % default EIRP: 42.5 + 10log10(275) = 66.8933 dBm (base stations on 7125-7400 MHz)
            want = struct(R1_A=[20, 42.5 + 10*log10(275)], R2_A=[30 52.5]);
            for lab = ["R1_A", "R2_A"]
                s = load(fullfile(rev, lab, lab + "_sim_inputs.mat"));
                tc.verifyEqual([s.sim_inputs.grid_spacing s.sim_inputs.bs_eirp_reductions], want.(lab), lab);
                tc.verifyEqual(s.part0_rev, 'part0_grid_site_rev1');   % the shared Part 0's grid
                d = load(fullfile(rev, lab, lab + "_dpa_threshold.mat"));
                % required_pathloss = ceil(row EIRP - threshold), with the row's own EIRP
                tc.verifyEqual(d.required_pathloss, ceil(want.(lab)(2) - d.dpa_threshold), lab);
                b = load(fullfile(rev, lab, lab + "_sim_array_list_bs.mat")).sim_array_list_bs;
                tc.verifyTrue(all(b(:, 4) == want.(lab)(2)), lab + " EIRP column");
            end
        end

        function edited_row_is_recomputed(tc)
            rev = tc.make_rev("Rev82", "R2_A");
            p2p_run_part0_rev1(1, rev);
            cs = load(fullfile(rev, "cell_sim_data.mat")).cell_sim_data;
            cs{2, matches(string(cs(1, :)), "grid_spacing")} = 15;
            cell_sim_data = cs; save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
            p2p_run_part0_rev1(1, rev);
            s = load(fullfile(rev, "R2_A", "R2_A_sim_inputs.mat")).sim_inputs;
            tc.verifyEqual(s.grid_spacing, 15, "part 0 kept the old grid spacing after the row was edited");
        end

        function unchanged_row_is_skipped_unless_recalc(tc)
            rev = tc.make_rev("Rev83", "R2_A");
            p2p_run_part0_rev1(1, rev);
            f = fullfile(rev, "R2_A", "R2_A_sim_inputs.mat");
            t0 = dir(f).datenum;
            pause(1.1)
            p2p_run_part0_rev1(1, rev);                 % unchanged row: skipped
            tc.verifyEqual(dir(f).datenum, t0, "an unchanged row was recomputed");
            pause(1.1)
            p2p_run_part0_rev1(1, rev, 0, 1);           % tf_recalc = 1: recomputed
            tc.verifyGreaterThan(dir(f).datenum, t0, "tf_recalc = 1 did not recompute");
        end
    end
end
