classdef test_cell_sim_data_rev1 < matlab.unittest.TestCase
    %TEST_CELL_SIM_DATA_REV1 Tests for cell_sim_data_columns_rev1,
    %   build_cell_sim_data_rev1, and write_rev_folder_rev1.
    %   Synthetic locations only. Run with: runtests('test_cell_sim_data_rev1')

    properties
        Root
    end

    methods (TestClassSetup)
        function add_paths(tc)
            tc.Root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(tc.Root, "lib")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(tc.Root, "src")));
        end
    end

    methods (Static)
        function run = synthetic_run()
            run = struct(FreqMHz=7125, reliability=50, confidence=50, Tpol=1, tx_height_m=25, ...
                bs_eirp_reductions=62.5, mitigation_dB=0, grid_spacing=20, sim_scale_factor=5, ...
                tf_clutter=0, max_itm_dist_km=500);
        end

        function loc = synthetic_locations()
            loc = table();
            loc.data_label1 = ["L1_A"; "L1_B"];
            loc.latitude = [40; 41];
            loc.longitude = [-100; -100];
            loc.rx_height = [30; 40];
            loc.rx_if_bw_mhz = [30; 30];
            loc.Noise_TempK = [293; 293];
            loc.in_ratio = [-10; -10];
            loc.X_POL_dB = [2; 2];
            loc.fdr_dB = [10.3; 20.3];
            loc.rx_ant_gain_mb = [40; 41];
            loc.Antenna_Pattern_Str = ["itu_antenna_f1245"; "itu_antenna_f1245"];
            loc.TF_Custom_Ant_Pattern = [1; 1];
            loc.grid_spacing = [NaN; 10];          % blank, then an override
            loc.study_link_id = ["L1"; "L1"];      % not a cell_sim_data column
        end

        function v = get(c, row, name)
            v = c{row + 1, strcmp(c(1, :), name)};
        end
    end

    methods (Test)
        function first_42_match_fss_reference(tc)
            % Independent source: the header in the FSS_Neighborhood rev25 script.
            txt = fileread(fullfile(tc.Root, "reference", "init_sim_folder_FSS_neigh_rev25_fdr_github.m"));
            tok = regexp(txt, "cell_data_header\{(\d+)\}\s*=\s*'([^']+)'", "tokens");
            idx = cellfun(@(t) str2double(t{1}), tok);
            ref = strings(1, max(idx));
            ref(idx) = cellfun(@(t) string(t{2}), tok);
            cols = cell_sim_data_columns_rev1(1);
            tc.verifyEqual(numel(ref), 42);
            tc.verifyEqual(cols.name(1:42).', ref);
            tc.verifyEqual(height(cols), 75);
            tc.verifyEqual(numel(unique(cols.name)), 75);
        end

        function header_and_extra_columns(tc)
            c = build_cell_sim_data_rev1(1, tc.synthetic_locations(), tc.synthetic_run());
            tc.verifySize(c, [3, 76]);
            tc.verifyEqual(c(1, 1:3), {'data_label1', 'latitude', 'longitude'});
            tc.verifyEqual(c{1, 75}, 'maine_exception');
            tc.verifyEqual(c{1, 76}, 'study_link_id');
            tc.verifyEqual(c(2:3, 76), {'L1'; 'L1'});
            tc.verifyClass(c{2, 1}, "char");
        end

        function threshold_hand_value(tc)
            % -138.7 + 10log10(30) + 10log10(293) - 10 + 2 + 10.3 - 40, by hand
            c = build_cell_sim_data_rev1(1, tc.synthetic_locations(), tc.synthetic_run());
            tc.verifyEqual(tc.get(c, 1, 'dpa_threshold'), -136.960111, AbsTol=1e-5);
            tc.verifyEqual(tc.get(c, 1, 'required_pathloss'), 200);   % ceil(62.5 + 136.96)
            tc.verifyTrue(isnan(tc.get(c, 1, 'dpa_second_threshold')));
            tc.verifyTrue(isnan(tc.get(c, 1, 'second_required_pathloss')));
        end

        function appendix8_keeps_absolute_gain(tc)
            % Part 0 rev10 doesn't normalize this pattern, so no -G in the threshold.
            loc = tc.synthetic_locations();
            loc.Antenna_Pattern_Str(1) = "itu_antenna_appendix8_annex3";
            c = build_cell_sim_data_rev1(1, loc, tc.synthetic_run());
            tc.verifyEqual(tc.get(c, 1, 'dpa_threshold'), -136.960111 + 40, AbsTol=1e-5);
        end

        function given_threshold_and_second_ratio(tc)
            loc = tc.synthetic_locations();
            loc.dpa_threshold = [-111; NaN];
            loc.second_in_ratio = [NaN; 0];
            c = build_cell_sim_data_rev1(1, loc, tc.synthetic_run());
            tc.verifyEqual(tc.get(c, 1, 'dpa_threshold'), -111);
            tc.verifyEqual(tc.get(c, 1, 'required_pathloss'), ceil(62.5 + 111));
            % Row 2: the second threshold is 10 dB above the first (I/N 0 vs -10)
            tc.verifyEqual(tc.get(c, 2, 'dpa_second_threshold') - tc.get(c, 2, 'dpa_threshold'), 10, AbsTol=1e-12);
        end

        function run_values_fill_blanks(tc)
            c = build_cell_sim_data_rev1(1, tc.synthetic_locations(), tc.synthetic_run());
            tc.verifyEqual(tc.get(c, 1, 'grid_spacing'), 20, "blank takes the run value");
            tc.verifyEqual(tc.get(c, 2, 'grid_spacing'), 10, "a filled cell keeps its value");
            tc.verifyEqual(tc.get(c, 1, 'freq_mhz'), 7125);
            tc.verifyEqual(tc.get(c, 1, 'bs_eirp_reductions'), 62.5);
            tc.verifyEqual(tc.get(c, 1, 'agg_check_reliability'), 50);
            tc.verifyEqual(tc.get(c, 1, 'mc_size'), 1000);
            tc.verifyEqual(tc.get(c, 1, 'min_azimuth'), 0);
        end

        function geometry_columns(tc)
            c = build_cell_sim_data_rev1(1, tc.synthetic_locations(), tc.synthetic_run());
            tc.verifyEqual(tc.get(c, 2, 'base_protection_pts'), [41, -100, 40]);
            tc.verifyEqual(tc.get(c, 2, 'base_polygon'), [41, -100]);
            tc.verifyEqual([tc.get(c, 2, 'rx_lat'), tc.get(c, 2, 'rx_lon')], [41, -100]);
            tc.verifyEqual(tc.get(c, 2, 'location_name'), 'L1_B');
        end

        function input_hash_tracks_inputs(tc)
            run = tc.synthetic_run();
            c1 = build_cell_sim_data_rev1(1, tc.synthetic_locations(), run);
            c2 = build_cell_sim_data_rev1(1, tc.synthetic_locations(), run);
            run.bs_eirp_reductions = 63.5;
            c3 = build_cell_sim_data_rev1(1, tc.synthetic_locations(), run);
            tc.verifyEqual(tc.get(c1, 1, 'input_hash'), tc.get(c2, 1, 'input_hash'));
            tc.verifyNotEqual(tc.get(c1, 1, 'input_hash'), tc.get(c3, 1, 'input_hash'));
            tc.verifyNotEqual(tc.get(c1, 1, 'input_hash'), tc.get(c1, 2, 'input_hash'));
        end

        function errors(tc)
            run = tc.synthetic_run();
            loc = tc.synthetic_locations();
            tc.verifyError(@() build_cell_sim_data_rev1(1, loc, rmfield(run, "FreqMHz")), "single_entry:CellSimData");
            tc.verifyError(@() build_cell_sim_data_rev1(1, removevars(loc, "rx_height"), run), "single_entry:CellSimData");
            bad = loc; bad.data_label1(2) = "L1_A";
            tc.verifyError(@() build_cell_sim_data_rev1(1, bad, run), "single_entry:CellSimData");
            bad = loc; bad.data_label1(1) = "L1 A";
            tc.verifyError(@() build_cell_sim_data_rev1(1, bad, run), "single_entry:CellSimData");
            bad = loc; bad.fdr_dB(1) = NaN;
            tc.verifyError(@() build_cell_sim_data_rev1(1, bad, run), "single_entry:CellSimData");
            bad = loc; bad.latitude(1) = 91;
            tc.verifyError(@() build_cell_sim_data_rev1(1, bad, run), "single_entry:CellSimData");
        end

        function rev_folder_loads_in_wrapper_functions(tc)
            % The lib/ load functions the rev17 wrapper calls read what we wrote.
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            rev_folder = fullfile(tmp, "Rev7");
            run = tc.synthetic_run();
            run.array_dist_pl = [(1:3).', [100; 110; 120]];
            c = build_cell_sim_data_rev1(1, tc.synthetic_locations(), run);
            files = write_rev_folder_rev1(1, rev_folder, c, run);
            tc.verifyTrue(all(isfile(files)));
            tc.verifyTrue(isfile(fullfile(rev_folder, "Rev7_array_dist_pl.mat")));
            tc.verifyEmpty(dir(fullfile(rev_folder, "tp*_*_*.mat")), "no temporary files left");
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(rev_folder));
            tc.verifyEqual(load_data_cell_sim_data(1), c);
            tc.verifyEqual(load_data_grid_spacing(1), 20);
            tc.verifyEqual(load_data_bs_eirp_reductions(1), 62.5);
            tc.verifyEqual(load_data_sim_scale_factor(1), 5);
            tc.verifyEqual(get_rev_folder_number(1, char(rev_folder)), 7);
            s = load(fullfile(rev_folder, "norm_aas_zero_elevation_data.mat"));
            tc.verifyEqual(s.norm_aas_zero_elevation_data, [(-180:180).', zeros(361, 3)]);
        end

        function rev_folder_errors(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            run = tc.synthetic_run();
            c = build_cell_sim_data_rev1(1, tc.synthetic_locations(), run);
            tc.verifyError(@() write_rev_folder_rev1(1, fullfile(tmp, "Run7"), c, run), "single_entry:RevFolder");
            tc.verifyError(@() write_rev_folder_rev1(1, fullfile(tmp, "Rev7"), c(1, :), run), "single_entry:RevFolder");
            tc.verifyError(@() write_rev_folder_rev1(1, fullfile(tmp, "Rev7"), c, rmfield(run, "Tpol")), "single_entry:RevFolder");
        end
    end
end
