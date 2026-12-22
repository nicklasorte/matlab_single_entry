classdef test_location_sim_inputs_rev2 < matlab.unittest.TestCase
    %TEST_LOCATION_SIM_INPUTS_REV2 Sizing inputs with built-in defaults (PLAN_sim_size.md).
    %   Synthetic rows only. Run with: runtests('test_location_sim_inputs_rev2')

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (Static)
        function rev = rev_inputs()
            rev = struct(reliability=50, confidence=50, FreqMHz=7125, Tpol=1, grid_spacing=20, ...
                mitigation_dB=0, tx_height_m=25, bs_eirp_reductions=62.5, sim_scale_factor=2, ...
                tf_clutter=0, max_itm_dist_km=500);
        end
    end

    methods (Test)
        function defaults_when_missing(tc)
            % Neither the row nor the Rev folder has them: 0 (factor), 20 dB, 2
            s = location_sim_inputs_rev2(1, {'S1'}, {'data_label1'}, tc.rev_inputs());
            tc.verifyEqual([s.sizing_mode s.bound_margin_db s.bound_height_factor], [0 20 2]);
            tc.verifyEqual(s.grid_spacing, 20);                   % rev1 fields still there
        end

        function site_spacing_defaults(tc)
            % PLAN_sim_size.md 2026-12-22: 15 steps across the area-mode
            % distance, 0.25 km floor; the row wins; both must be positive
            s = location_sim_inputs_rev2(1, {'S1'}, {'data_label1'}, tc.rev_inputs());
            tc.verifyEqual([s.steps_per_distance s.min_spacing_km], [15 0.25]);
            hdr = {'data_label1'; 'steps_per_distance'; 'min_spacing_km'};
            s = location_sim_inputs_rev2(1, {'S1', 10, 0.5}, hdr, tc.rev_inputs());
            tc.verifyEqual([s.steps_per_distance s.min_spacing_km], [10 0.5]);
            tc.verifyError(@() location_sim_inputs_rev2(1, {'S1', 0, 0.5}, hdr, tc.rev_inputs()), "p2p:SimInputs");
            tc.verifyError(@() location_sim_inputs_rev2(1, {'S1', 10, 0}, hdr, tc.rev_inputs()), "p2p:SimInputs");
        end

        function row_values_win(tc)
            hdr = {'data_label1'; 'sizing_mode'; 'bound_margin_db'; 'bound_height_factor'};
            s = location_sim_inputs_rev2(1, {'S1', 1, 12, 3}, hdr, tc.rev_inputs());
            tc.verifyEqual([s.sizing_mode s.bound_margin_db s.bound_height_factor], [1 12 3]);
            rev = tc.rev_inputs(); rev.bound_margin_db = 15;     % Rev folder beats the default
            s = location_sim_inputs_rev2(1, {'S1'}, {'data_label1'}, rev);
            tc.verifyEqual(s.bound_margin_db, 15);
        end

        function errors(tc)
            hdr = {'data_label1'; 'sizing_mode'};
            tc.verifyError(@() location_sim_inputs_rev2(1, {'S1', 2}, hdr, tc.rev_inputs()), "p2p:SimInputs");
            hdr = {'data_label1'; 'bound_height_factor'};
            tc.verifyError(@() location_sim_inputs_rev2(1, {'S1', 0.5}, hdr, tc.rev_inputs()), "p2p:SimInputs");
            hdr = {'data_label1'; 'bound_margin_db'};
            tc.verifyError(@() location_sim_inputs_rev2(1, {'S1', -1}, hdr, tc.rev_inputs()), "p2p:SimInputs");
            hdr = {'data_label1'; 'grid_spacing'};                % rev1 checks still apply
            tc.verifyError(@() location_sim_inputs_rev2(1, {'S1', 0}, hdr, tc.rev_inputs()), "p2p:SimInputs");
        end
    end
end
