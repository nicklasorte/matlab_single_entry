classdef test_rt_part0_rev13_paths < matlab.unittest.TestCase
    %TEST_RT_PART0_REV13_PATHS Red team failing tests, part 0 rev13 end to end (red team review 2026-12-21, matlab_single_entry 6de06fd).
    %   Synthetic links only (test_part0_rev12_e2e.links, made-up Kansas
    %   sites). Needs p2p/setup_p2p_rev1 and p2p/tests on the path. Long:
    %   run in a batch job. DRAFT//PRE-DECISIONAL.

    properties
        Tmp
    end

    methods (TestClassSetup)
        function setup_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(pwd));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(pwd));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", "MATLAB:table:ModifiedAndSavedVarnames", "MATLAB:polyshape:repairedBySimplify"]));
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.addTeardown(@() close("all"));
        end
    end

    methods
        function rev = make_rev(tc, name, labels, extras)
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, test_part0_rev12_e2e.links(), "Revised Table for FCC");
            [c, skipped, run] = p2p_cell_sim_data_rev1(1, wb, grid_spacing=20, sim_scale_factor=2, fdr_dB=0, tf_itm_dll=0);
            c = select_cell_sim_data_rev1(1, c, labels);
            lab = string(c(:, string(c(1, :)) == "data_label1"));
            for i = 1:numel(labels)
                r = find(lab == labels(i));
                for f = string(fieldnames(extras{i})).'
                    k = find(string(c(1, :)) == f);
                    if isempty(k)
                        c(:, end + 1) = {[]}; c{1, end} = char(f); k = size(c, 2); %#ok<AGROW>
                    end
                    c{r, k} = extras{i}.(f);
                end
            end
            rev = fullfile(tc.Tmp, name);
            p2p_write_rev_folder_rev1(1, rev, c, run, skipped);
        end
    end

    methods (Test)
        function rt01_non_custom_pattern_runs(tc)
            % RT-01. TF_Custom_Ant_Pattern = 0 (the cell_sim_data_columns_rev1
            % default), omni (ant_hor_beamwidth 360): custom_antenna_pattern
            % is rx_ant_gain_mb on every azimuth, normalized to 0 dB, so
            % azi_required_pathloss(:,2) equals required_pathloss on every
            % azimuth. 6de06fd stops with "Unrecognized function or variable
            % 'temp_str_ant_pattern'" (rev13 line 624 reads a variable only
            % the TF_Custom_Ant_Pattern = 1 branch sets).
            omni = struct(TF_Custom_Ant_Pattern=0, ant_hor_beamwidth=360, min_ant_loss=0);
            rev = tc.make_rev("Rev401", "R1_A", {omni});
            p2p_run_part0_rev1(1, rev);
            a = load(fullfile(rev, "R1_A", "R1_A_azi_required_pathloss.mat")).azi_required_pathloss;
            th = load(fullfile(rev, "R1_A", "R1_A_dpa_threshold.mat"));
            tc.verifyEqual(a(:, 2), repmat(th.required_pathloss, 361, 1));
        end

        function rt02_moved_point_moves_sim_points(tc)
            % RT-02. Move the one receive point (and polygon) 0.5 deg east
            % (about 44 km at 38.5 N) in cell_sim_data and rerun part 0
            % with tf_recalc = 1. The sim points must be the ones a fresh
            % Rev folder at the moved point gets. 6de06fd reuses
            % <label>_base_buffer_<km>km.mat (keyed by label and reach only),
            % so the radials are clipped to the old buffer: 48 points instead
            % of 93 in the run here.
            rev = tc.make_rev("Rev402", "R1_A", {struct()});
            p2p_run_part0_rev1(1, rev);
            cs = load(fullfile(rev, "cell_sim_data.mat")).cell_sim_data; h = string(cs(1, :));
            k = find(h == "base_protection_pts"); kp = find(h == "base_polygon");
            pp = cs{2, k}; pp(:, 2) = pp(:, 2) + 0.5; bp = cs{2, kp}; bp(:, 2) = bp(:, 2) + 0.5;
            cs{2, k} = pp; cs{2, kp} = bp; cell_sim_data = cs;
            save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
            p2p_run_part0_rev1(1, rev, 0, 1);
            moved = load(fullfile(rev, "R1_A", "R1_A_sim_array_list_bs.mat")).sim_array_list_bs;
            rev2 = tc.make_rev("Rev403", "R1_A", {struct()});
            cs2 = load(fullfile(rev2, "cell_sim_data.mat")).cell_sim_data;
            cs2{2, k} = pp; cs2{2, kp} = bp; cell_sim_data = cs2;
            save(fullfile(rev2, "cell_sim_data.mat"), "cell_sim_data");
            p2p_run_part0_rev1(1, rev2);
            fresh = load(fullfile(rev2, "R1_A", "R1_A_sim_array_list_bs.mat")).sim_array_list_bs;
            tc.verifyEqual(sortrows(moved), sortrows(fresh), AbsTol=1e-9);
        end
    end
end
