classdef test_tf_plot_part0_rev1 < matlab.unittest.TestCase
    %TEST_TF_PLOT_PART0_REV1 Part 0 saves its figures only when tf_plot_part0 is 1.
    %   Nick, 2026-12-21: "have it be a tf_plot_part0 input, where the
    %   default is false." Part 0's figures (antenna patterns, the buffer
    %   map, and the grid map at grid_spacing >= 10 km) took about 4 s a
    %   site in the 2026-12-21 profile. Synthetic links only.
    %   Run with: runtests('test_tf_plot_part0_rev1')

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
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(tc.Tmp));
            tc.addTeardown(@() close("all", "force"));
        end
    end

    methods
        function rev = make_rev(tc, name)
            % One location (R1_A) at 20 km spacing, so the grid map branch
            % (grid_spacing >= 10) is reached
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, test_part0_rev12_e2e.links(), "Revised Table for FCC");
            [c, skipped, run] = p2p_cell_sim_data_rev1(1, wb, grid_spacing=20, sim_scale_factor=2, fdr_dB=0, tf_itm_dll=0);
            c = select_cell_sim_data_rev1(1, c, "R1_A");
            rev = fullfile(tc.Tmp, name);
            p2p_write_rev_folder_rev1(1, rev, c, run, skipped);
        end
    end

    methods (Test)
        function buffer_map_off_by_default(tc)
            % A 30 km ring: no Sim_Area_SYN.png unless asked
            arp = [(0:1:360).', zeros(361, 1), 30*ones(361, 1)];
            base_buffer_azi_multi_rev5(1, arp, 'SYN', [38.5 -98.5 20]);
            tc.verifyFalse(isfile(fullfile(tc.Tmp, "Sim_Area_SYN.png")));
            base_buffer_azi_multi_rev5(1, arp, 'SYN2', [38.5 -98.5 20], true);
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "Sim_Area_SYN2.png")));
        end

        function part0_no_figures_by_default(tc)
            rev = tc.make_rev("Rev1");
            p2p_run_part0_rev1(1, rev);
            tc.verifyTrue(isfile(fullfile(rev, "R1_A", "R1_A_sim_array_list_bs.mat")), "part 0 ran");
            tc.verifyEmpty(dir(fullfile(rev, "**", "*.png")), "no figures by default");
        end

        function part0_figures_when_asked(tc)
            rev = tc.make_rev("Rev2");
            p2p_run_part0_rev1(1, rev, 0, 0, 1);
            tc.verifyTrue(isfile(fullfile(rev, "R1_A", "Sim_Area_R1_A.png")), "buffer map");
            tc.verifyNotEmpty(dir(fullfile(rev, "R1_A", "Sim_Area_Grid_R1_A_*km.png")), "grid map at 20 km");
        end

        function same_outputs_with_or_without_figures(tc)
            % The figures don't change what part 0 saves
            r1 = tc.make_rev("Rev3");
            r2 = tc.make_rev("Rev4");
            p2p_run_part0_rev1(1, r1);
            p2p_run_part0_rev1(1, r2, 0, 0, 1);
            for f = ["sim_array_list_bs", "base_buffer_*", "wider_keyhole"]
                d1 = dir(fullfile(r1, "R1_A", "R1_A_" + f + ".mat"));
                d2 = dir(fullfile(r2, "R1_A", "R1_A_" + f + ".mat"));
                tc.assertEqual(numel(d1), 1, f);
                tc.assertEqual({d1.name}, {d2.name}, f);
                a = load(fullfile(d1.folder, d1.name));
                b = load(fullfile(d2.folder, d2.name));
                tc.verifyEqual(a, b, f);
            end
        end

        function wrapper_and_runner_pass_it(tc)
            % The wrapper takes tf_plot_part0 (default 0) and passes it to
            % part 0; the runner has tf_plot_part0 = false and passes it on
            w = fileread(which("wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20"));
            tc.verifyNotEmpty(regexp(w, "opts\.tf_plot_part0 \(1, 1\) double = 0", "once"));
            tc.verifyNotEmpty(regexp(w, "tf_recalculate,opts\.tf_plot_part0\)", "once"));
            r = fileread(fullfile(fileparts(fileparts(fileparts(mfilename("fullpath")))), "run_7ghz_p2p_rev1.m"));
            tc.verifyNotEmpty(regexp(r, "s\.tf_plot_part0\s*=\s*false;", "once"));
            tc.verifyNotEmpty(regexp(r, "tf_plot_part0=double\(s\.tf_plot_part0\)", "once"));
        end
    end
end
