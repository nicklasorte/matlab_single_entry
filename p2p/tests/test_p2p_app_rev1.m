classdef test_p2p_app_rev1 < matlab.unittest.TestCase
    %TEST_P2P_APP_REV1 The compiled app's pieces: run a built Rev folder, the build info, and the window.
    %   Synthetic links only (test_part0_rev12_e2e.links). The window test
    %   needs a display; it's skipped in a batch job.
    %   Run with: runtests('test_p2p_app_rev1')

    properties
        Tmp
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(pwd));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "app")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", "MATLAB:table:ModifiedAndSavedVarnames", "MATLAB:polyshape:repairedBySimplify"]));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.addTeardown(@() close("all", "force"));
        end
    end

    methods
        function rev = make_rev(tc, name)
            % One location (R1_A) at 20 km spacing: a built Rev folder, as the app expects
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, test_part0_rev12_e2e.links(), "Revised Table for FCC");
            [c, skipped, run] = p2p_cell_sim_data_rev1(1, wb, grid_spacing=20, sim_scale_factor=2, fdr_dB=0, tf_itm_dll=0);
            c = select_cell_sim_data_rev1(1, c, "R1_A");
            rev = fullfile(tc.Tmp, name);
            p2p_write_rev_folder_rev1(1, rev, c, run, skipped);
        end
    end

    methods (Static)
        function s = settings()
            s = struct(parallel=false, workers=1, tf_server_status=false, tf_recalculate=false, ...
                tf_itm_dll=false, tf_plot_part0=false, tf_plot=false);
        end
    end

    methods (Test)
        function runs_a_built_rev_folder(tc)
            rev = tc.make_rev("Rev31");
            here = pwd;
            r = p2p_app_run_rev1([], rev, tc.settings());
            tc.verifyEqual(pwd, here, "the current folder comes back");
            tc.verifyTrue(isfile(fullfile(rev, "R1_A", "R1_A_ITM_31_zones.mat")), "part 2 ran");
            tc.verifyEmpty(dir(fullfile(rev, "**", "*.png")), "no figures unless asked");
            tc.verifyEqual(r.status, "done");
            tc.verifyGreaterThan(r.wall_s, 0);
        end

        function refuses_a_folder_that_isnt_built(tc)
            f = fullfile(tc.Tmp, "Rev32");
            mkdir(f);
            tc.verifyError(@() p2p_app_run_rev1([], f, tc.settings()), "p2p:App");
            tc.verifyError(@() p2p_app_run_rev1([], fullfile(tc.Tmp, "NotRev"), tc.settings()), "p2p:App");
        end

        function seadlib_must_be_there(tc)
            % Where SEADLib.dll isn't installed, asking for it stops before any work
            tc.assumeFalse(ispc && isfile("C:\USGS\SEADLib.dll"), "SEADLib is installed here");
            rev = tc.make_rev("Rev33");
            s = tc.settings();
            s.tf_itm_dll = true;
            tc.verifyError(@() p2p_app_run_rev1([], rev, s), "p2p:App");
            tc.verifyFalse(isfile(fullfile(rev, "R1_A", "R1_A_sim_array_list_bs.mat")), "nothing ran");
        end

        function pinned_commit_from_build_info(tc)
            % A compiled app has no .git folder: the commits come from the
            % build info file packed with it
            f = fullfile(tc.Tmp, "p2p_build_info_rev1.csv");
            writelines(["name,commit"; "matlab_single_entry,abc1234"; "itu_p2108,e31f779"], f);
            tc.verifyEqual(p2p_pinned_commit_rev1("matlab_single_entry", build_info=f), "abc1234");
            tc.verifyEqual(p2p_pinned_commit_rev1("itu_p2108", build_info=f), "e31f779");
            tc.verifyError(@() p2p_pinned_commit_rev1("not_a_repo", build_info=f), "p2p:Dependency");
        end

        function build_info_matches_the_checkout(tc)
            % The build script's info file holds this checkout's commit and the pinned refs
            f = fullfile(tc.Tmp, "p2p_build_info_rev1.csv");
            p2p_write_build_info_rev1(f);
            t = readtable(f, TextType="string", Delimiter=",", ReadVariableNames=true, ...
                VariableNamingRule="preserve");
            t.commit = string(t.commit);
            tc.verifyEqual(t.commit(t.name == "matlab_single_entry"), p2p_pinned_commit_rev1("matlab_single_entry"));
            tc.verifyEqual(t.commit(t.name == "itu_p2108"), p2p_pinned_commit_rev1("itu_p2108"));
        end

        function window_has_the_generic_bugsplat_parts(tc)
            tc.assumeTrue(usejava("desktop") && isempty(getCurrentTask()), "needs a display");
            app = p2p_bugsplat_app_rev1;
            tc.addTeardown(@() delete(app));
            % Same names as generic_bugsplat_rev2_0, which the pipeline writes to
            for n = ["TextArea", "TextArea_Multifolder", "TextArea_RandFolder", "TextArea_PastText", ...
                    "TextArea_RevFolder", "ParpoolWorkersEditField", "ParallelButton", "SerialButton", ...
                    "ServerStatusonZDriveCheckBox", "tf_recalculatePostPathlossCheckBox", ...
                    "SEADLibDLLCheckBox", "PlotPart0CheckBox", "PlotPart2CheckBox", "Button_SelectSimFolder"]
                tc.verifyTrue(isprop(app, n) && isvalid(app.(n)), n);
            end
            tc.verifyFalse(app.PlotPart0CheckBox.Value, "part 0 figures off by default");
            tc.verifyFalse(app.PlotPart2CheckBox.Value, "part 2 figures off by default");
            % Run a built Rev folder from the window, serial, matlab_itm
            app.SerialButton.Value = true;
            app.SEADLibDLLCheckBox.Value = false;
            app.ServerStatusonZDriveCheckBox.Value = false;
            rev = tc.make_rev("Rev34");
            app.run_folder(rev);
            tc.verifyTrue(isfile(fullfile(rev, "R1_A", "R1_A_ITM_34_zones.mat")));
            tc.verifyNotEmpty(app.TextArea_PastText.Value, "progress shows in the window");
            tc.verifyEqual(string(app.TextArea_RevFolder.Value), string(rev));
        end
    end
end
