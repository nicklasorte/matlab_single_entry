classdef test_rx_limit_rev1 < matlab.unittest.TestCase
    %TEST_RX_LIMIT_REV1 The exact limit, against values worked by hand. Made-up receivers.
    %   DRAFT//PRE-DECISIONAL.

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            for f = ["lib", "src"]
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, f)));
            end
        end
    end
    methods (Static)
        function [h, r] = row(varargin)
            % 1 MHz, NF 3 dB, I/N -6 dB, 10 dBi
            s = struct(limit_rule='exact', rx_if_bw_mhz=1, Noise_TempK=290, rx_nf=3, in_ratio=-6, second_in_ratio=0, ...
                X_POL_dB=0, fdr_dB=0, rx_ant_gain_mb=10, rx_loss_dB=[], Antenna_Pattern_Str='flat_gain');
            for k = 1:2:nargin
                s.(varargin{k}) = varargin{k + 1};
            end
            h = string(fieldnames(s)).';
            r = struct2cell(s).';
        end
        function [loc, run] = site(varargin)
            loc = table("L1", 40, -100, 30, 1, 290, 3, -6, 0, 0, 10, "flat_gain", 1, "exact", VariableNames=["data_label1", "latitude", ...
                "longitude", "rx_height", "rx_if_bw_mhz", "Noise_TempK", "rx_nf", "in_ratio", "X_POL_dB", "fdr_dB", "rx_ant_gain_mb", ...
                "Antenna_Pattern_Str", "TF_Custom_Ant_Pattern", "limit_rule"]);
            for k = 1:2:nargin
                loc.(varargin{k}) = varargin{k + 1};
            end
            run = struct(FreqMHz=7125, reliability=50, confidence=50, Tpol=1, tx_height_m=25, bs_eirp_reductions=62.5, ...
                mitigation_dB=0, grid_spacing=20, sim_scale_factor=5, tf_clutter=0, max_itm_dist_km=500);
        end
        function v = get(c, name)
            v = c{2, strcmp(c(1, :), name)};
        end
    end

    methods (Test)
        function hand_value(tc)
            % log10(1.380649) = 0.1400832825, log10(290) = 2.4623979979
            % 10*(0.1400832825 - 23 + 2.4623979979 + 6) + 30 = -113.975187196
            % + 3 - 6 - 10 = -126.975187196
            [h, r] = tc.row();
            tc.verifyEqual(rx_limit_rev1(1, h, r), -126.975187196, AbsTol=1e-8);
        end
        function each_term_moves_it_by_its_own_size(tc)
            [h, r] = tc.row();
            base = rx_limit_rev1(1, h, r);
            for c = {{"rx_nf", 5, 2}, {"rx_loss_dB", 1.5, 1.5}, {"X_POL_dB", 3, 3}, {"fdr_dB", 7, 7}, {"in_ratio", -10, -4}, ...
                    {"rx_ant_gain_mb", 12, -2}, {"rx_if_bw_mhz", 100, 20}}
                [h, r] = tc.row(c{1}{1}, c{1}{2});
                tc.verifyEqual(rx_limit_rev1(1, h, r) - base, c{1}{3}, c{1}{1}, AbsTol=1e-9);
            end
            [h, r] = tc.row();
            tc.verifyEqual(rx_limit_rev1(1, h, r, "second_in_ratio") - base, 6, AbsTol=1e-9);
        end
        function true_gain_patterns_have_no_gain_term(tc)
            [h, r] = tc.row();
            base = rx_limit_rev1(1, h, r);
            for name = ["itu_antenna_appendix8_annex3", "itu_antenna_aperec015v01"]
                [h, r] = tc.row("Antenna_Pattern_Str", char(name));
                tc.verifyEqual(rx_limit_rev1(1, h, r) - base, 10, AbsTol=1e-9);
            end
        end
        function blank_rule_gives_nothing(tc)
            for blank = {'', [], NaN, missing, "", "  "}
                [h, r] = tc.row("limit_rule", blank{1});
                tc.verifyEmpty(rx_limit_rev1(1, h, r));
            end
            tc.verifyEmpty(rx_limit_rev1(1, "rx_nf", {5}));
        end
        function bad_rows_stop(tc)
            bad = {{"limit_rule", 'Exact'}, {"limit_rule", 1}, {"limit_rule", '', "rx_loss_dB", 2}, {"limit_rule", '', "rx_loss_dB", 0}, {"rx_nf", NaN}, ...
                {"Noise_TempK", 293}, {"Noise_TempK", NaN}, {"in_ratio", NaN}, {"rx_loss_dB", -1}, {"rx_nf", -1}, {"rx_if_bw_mhz", 0}, {"fdr_dB", 'x'}};
            for c = bad
                [h, r] = tc.row(c{1}{:});
                tc.verifyError(@() rx_limit_rev1(1, h, r), "single_entry:RxLimit");
            end
            [h, r] = tc.row();
            tc.verifyError(@() rx_limit_rev1(1, [h, "rx_nf"], [r, {1}]), "single_entry:CellOption");
        end
        function row_builder_uses_it_unrounded(tc)
            [loc, run] = tc.site("second_in_ratio", 0);
            c = build_cell_sim_data_rev1(1, loc, run);
            tc.verifyEqual(tc.get(c, 'dpa_threshold'), -126.975187196, AbsTol=1e-8);
            tc.verifyEqual(tc.get(c, 'required_pathloss'), 62.5 + 126.975187196, AbsTol=1e-8);      % not 190
            tc.verifyEqual(tc.get(c, 'second_required_pathloss'), 62.5 + 120.975187196, AbsTol=1e-8);
        end
        function noise_figure_alone_changes_nothing(tc)
            [loc, run] = tc.site("limit_rule", "");
            a = build_cell_sim_data_rev1(1, loc, run);
            % -138.7 + 0 + 10*log10(290) - 6 - 10 = -130.076020
            tc.verifyEqual(tc.get(a, 'dpa_threshold'), -130.076020021, AbsTol=1e-8);
            tc.verifyEqual(tc.get(a, 'required_pathloss'), 193);
        end
        function typed_limit_and_rule_stop(tc)
            [loc, run] = tc.site("dpa_threshold", -120);
            tc.verifyError(@() build_cell_sim_data_rev1(1, loc, run), "single_entry:CellSimData");
            [loc, run] = tc.site("dpa_second_threshold", -100, "second_in_ratio", 0);      % RT-405
            tc.verifyError(@() build_cell_sim_data_rev1(1, loc, run), "single_entry:CellSimData");
        end
        function a_near_miss_of_a_column_name_stops(tc)
            % RT-402: rx_loss_db was ignored, and 5 dB of loss with it
            for name = ["rx_loss_db", "Limit_Rule", "limit rule", "LandRule", "land_min_elev_M"]
                [loc, run] = tc.site(name, 5);
                tc.verifyError(@() build_cell_sim_data_rev1(1, loc, run), "single_entry:OptionName");
            end
            check_option_names_rev1(1, ["rx_loss_dB", "limit_rule", "rx_nf", "my_loss", "landing"]);     % these are fine
        end
    end
end
