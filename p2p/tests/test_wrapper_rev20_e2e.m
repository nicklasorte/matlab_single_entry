classdef test_wrapper_rev20_e2e < matlab.unittest.TestCase
    %TEST_WRAPPER_REV20_E2E Parts 0, 1, and 2 end to end through wrapper rev20.
    %   A synthetic workbook (one made-up link in Kansas) becomes
    %   cell_sim_data and a Rev folder; the wrapper runs parts 0 to 2 with
    %   real matlab_itm (terrain cached after the first run) and the census
    %   file from census_2020_dataset. Synthetic data only.
    %   Run with: runtests('test_wrapper_rev20_e2e')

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
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", ...
                "MATLAB:table:ModifiedAndSavedVarnames", "itm:validity:Distance"]));
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
        end
    end

    methods
        function [rev, c] = make_rev(tc, name, varargin)
            links = test_part0_rev12_e2e.links();
            links = links(1, :);                         % one made-up link, Kansas
            wb = test_p2p_links_rev1.write_workbook(fullfile(tc.Tmp), links, "Revised Table for FCC");
            [c, skipped, run] = p2p_cell_sim_data_rev1(1, wb, "grid_spacing", 20, "sim_scale_factor", 2, ...
                "fdr_dB", 0, "tf_itm_dll", 0, varargin{:});
            c = select_cell_sim_data_rev1(1, c, "R1_A");
            rev = fullfile(tc.Tmp, name);
            p2p_write_rev_folder_rev1(1, rev, c, run, skipped);
        end

        function run_wrapper(~, rev, varargin)
            wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20(1, rev, 0, 1, 0, 0, 0, 0, varargin{:});
        end
    end

    methods (Test)
        function parts_0_to_2(tc)
            % Mitigation 0 and 10 dB, reliabilities 10, 50, 90 (no pause, P2-11)
            [rev, c] = tc.make_rev("Rev91", mitigation_dB=[0 10], reliability=[10 50 90]);
            here = pwd;
            tc.run_wrapper(rev);
            tc.verifyEqual(pwd, here, "the wrapper didn't restore the current folder");
            lab = "R1_A";
            sim = 91;
            tc.verifyTrue(isfile(fullfile(rev, lab, lab + "_file_" + sim + "_grid_points_status.mat")), "part 0 marker");
            tc.verifyTrue(isfile(fullfile(rev, lab, lab + "_ITM_" + sim + "_dll_status.mat")), "part 1 marker");
            tc.verifyTrue(isfile(fullfile(rev, lab, lab + "_ITM_" + sim + "_contour_pop_status.mat")), "part 2 marker");
            cb = load(fullfile(rev, lab, "cell_bound_ITM_" + sim + "_" + lab + ".mat")).cell_bound_miti;
            tc.verifySize(cb, [2 10 3]);
            z = load(fullfile(rev, lab, lab + "_ITM_" + sim + "_zones.mat")).zones;
            tc.verifyEqual(height(z), 6);
            tc.verifyEqual(sort(unique(z.reliability)).', [10 50 90]);
            % Physics checks on the zone sizes:
            kept = z.n_kept(z.n_kept > 0);
            tc.verifyNotEmpty(kept, "no zone at all: nothing kept at 0 dB mitigation");
            % more mitigation never grows a zone, per reliability
            for r = [10 50 90]
                k = z.n_kept(z.reliability == r & z.mitigation_dB == 0) >= z.n_kept(z.reliability == r & z.mitigation_dB == 10);
                tc.verifyTrue(all(k), "10 dB mitigation kept more points than 0 dB");
            end
            % ITM path loss rises with reliability, so a higher reliability
            % never grows a zone at 0 dB
            n0 = arrayfun(@(r) z.n_kept(z.reliability == r & z.mitigation_dB == 0), [10 50 90]);
            tc.verifyTrue(all(diff(n0) <= 0), "zones grew as reliability rose: " + mat2str(n0));
            st = load(fullfile(rev, "cell_ITM_" + sim + "_contour_pop_status.mat")).cell_status;
            tc.verifyEqual(st, {'R1_A', 1});
            tc.verifyTrue(isfile(fullfile(rev, "part2_summary_ITM_" + sim + ".csv")));

            % A rerun skips every part: no output changes
            f = fullfile(rev, lab, lab + "_ITM_" + sim + "_zones.mat");
            t0 = dir(f).datenum;
            pause(1.1)
            tc.run_wrapper(rev);
            tc.verifyEqual(dir(f).datenum, t0, "the rerun recomputed part 2");
            tc.verifyEqual(c{2, 1}, 'R1_A');
        end

        function folder_restored_on_error(tc)
            [rev] = tc.make_rev("Rev92");
            here = pwd;
            delete(fullfile(rev, "Rev92_array_dist_pl.mat"));      % the wrapper can't load it
            tc.verifyError(@() tc.run_wrapper(rev), "p2p:Wrapper");
            tc.verifyEqual(pwd, here, "the wrapper left MATLAB in the Rev folder after an error");
        end
    end
end
