classdef test_part0_threshold_pattern_rev1 < matlab.unittest.TestCase
    %TEST_PART0_THRESHOLD_PATTERN_REV1 Part 0 rev12's threshold and F.1245 pattern helpers.
    %   Synthetic cell_sim_data rows, no link data. The README sanity case:
    %   30 MHz, 293 K, I/N -10 dB, 2 dB xpol, 40.8 dBi, 1.8 m, FDR 0 dB,
    %   62.5 dBm EIRP, 7125 MHz.
    %   Run with: runtests('test_part0_threshold_pattern_rev1')

    properties (Constant)
        Header = {'data_label1'; 'rx_if_bw_mhz'; 'Noise_TempK'; 'in_ratio'; 'X_POL_dB'; ...
            'rx_ant_gain_mb'; 'fdr_dB'; 'ant_diamter_m'; 'gs_azimuth'; 'required_pathloss'}
        Eirp = 62.5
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
        end
    end

    methods
        function row = make_row(tc, varargin)
            % Defaults, then name-value overrides by column name
            v = struct(data_label1='SITE_A', rx_if_bw_mhz=30, Noise_TempK=293, in_ratio=-10, X_POL_dB=2, ...
                rx_ant_gain_mb=40.8, fdr_dB=0, ant_diamter_m=1.8, gs_azimuth=137.33, required_pathloss=211);
            for k = 1:2:numel(varargin)
                v.(varargin{k}) = varargin{k + 1};
            end
            row = cellfun(@(n) v.(n), tc.Header, UniformOutput=false).';
        end
    end

    methods (Test)
        function sanity_threshold(tc)
            % -138.7 + 10log10(30) + 10log10(293) - 10 + 2 - 40.8 + 0 = -148.06 dBm; ceil(62.5 + 148.06) = 211
            [thr, req] = part0_dpa_threshold_rev1(1, tc.make_row(), tc.Header, tc.Eirp);
            tc.verifyEqual(thr, -138.7 + 10*log10(30) + 10*log10(293) - 10 + 2 - 40.8, AbsTol=1e-12);
            tc.verifyEqual(thr, -148.06, AbsTol=0.005);
            tc.verifyEqual(req, 211);
        end

        function fdr_raises_threshold(tc)
            % 30 dB of FDR: threshold -118.06 dBm, required path loss ceil(62.5 + 118.06) = 181
            [thr, req] = part0_dpa_threshold_rev1(1, tc.make_row(fdr_dB=30), tc.Header, tc.Eirp);
            tc.verifyEqual(thr, -118.06, AbsTol=0.005);
            tc.verifyEqual(req, 181);
        end

        function appendix8_gain_not_counted_twice(tc)
            % RT-01: part 0 keeps the appendix 8 pattern's absolute gain, so the
            % threshold leaves rx_ant_gain_mb out, as build_cell_sim_data_rev1 does.
            % -138.7 + 10log10(30) + 10log10(293) - 10 + 2 - 0 + 0 = -107.26 dBm; ceil(62.5 + 107.26) = 170
            hdr = [tc.Header; {'Antenna_Pattern_Str'}];
            row = [tc.make_row(), {'itu_antenna_appendix8_annex3'}];
            [thr, req] = part0_dpa_threshold_rev1(1, row, hdr, tc.Eirp);
            tc.verifyEqual(thr, -138.7 + 10*log10(30) + 10*log10(293) - 10 + 2, AbsTol=1e-12);
            tc.verifyEqual(req, 170);
            % Any other pattern name keeps the gain term: 211 dB, as in sanity_threshold
            row{end} = 'itu_antenna_f1245';
            [~, req] = part0_dpa_threshold_rev1(1, row, hdr, tc.Eirp);
            tc.verifyEqual(req, 211);
        end

        function threshold_errors(tc)
            f = @(row, hdr) part0_dpa_threshold_rev1(1, row, hdr, tc.Eirp);
            tc.verifyError(@() f(tc.make_row(in_ratio=NaN), tc.Header), "p2p:Part0Threshold");
            tc.verifyError(@() f(tc.make_row(rx_if_bw_mhz=0), tc.Header), "p2p:Part0Threshold");
            tc.verifyError(@() f(tc.make_row(Noise_TempK=[]), tc.Header), "p2p:Part0Threshold");
            hdr = tc.Header; hdr{4} = 'not_in_ratio';
            tc.verifyError(@() f(tc.make_row(), hdr), "p2p:Part0Threshold");
        end

        function pattern_peak_on_boresight(tc)
            [p, ~, ~] = part0_f1245_pattern_rev1(1, tc.make_row(), tc.Header, 7125);
            tc.verifyTrue(issorted(p(:, 1)));
            tc.verifyEqual(numel(unique(p(:, 1))), size(p, 1));
            tc.verifyEqual(size(p, 1), 3601);                 % 0:0.1:359.9 plus 137.33
            [g, i] = max(p(:, 2));
            tc.verifyEqual(g, 40.8, AbsTol=1e-12);
            tc.verifyEqual(p(i, 1), 137.33, AbsTol=1e-12);
        end

        function pattern_matches_sanity_table(tc)
            % README sanity table: F.1245, 40.8 dBi, 1.8 m, 7125 MHz, gain below boresight
            off = [1 2 3 5 10 20 30 48 90 180];
            rel = [-4.58 -17.48 -21.88 -27.43 -34.96 -42.48 -46.88 -51.96 -51.96 -51.96];
            row = tc.make_row(gs_azimuth=100);                % boresight on the 0.1 grid
            p = part0_f1245_pattern_rev1(1, row, tc.Header, 7125);
            got = interp1(p(:, 1), p(:, 2), mod(100 + off, 360)) - 40.8;
            tc.verifyEqual(got, rel, AbsTol=0.005);
            got_ccw = interp1(p(:, 1), p(:, 2), mod(100 - off, 360)) - 40.8;   % symmetric
            tc.verifyEqual(got_ccw, rel, AbsTol=0.005);
        end

        function pattern_uses_site_values(tc)
            row = tc.make_row(gs_azimuth=0, ant_diamter_m=3.6, rx_ant_gain_mb=46.8);
            [p, phi, G] = part0_f1245_pattern_rev1(1, row, tc.Header, 7380);   % FreqMHz feeds the antenna
            tc.verifyEqual(p(:, 2), antenna_f1245_rev1(abs(mod(p(:, 1) + 180, 360) - 180), 46.8, 7380, d_m=3.6), AbsTol=1e-12);
            tc.verifyEqual(G, antenna_f1245_rev1(phi, 46.8, 7380, d_m=3.6), AbsTol=1e-12);
            % Blank diameter: Note 2 sets D/lambda from the gain
            row = tc.make_row(gs_azimuth=0, ant_diamter_m=NaN);
            p = part0_f1245_pattern_rev1(1, row, tc.Header, 7125);
            tc.verifyEqual(p(:, 2), antenna_f1245_rev1(abs(mod(p(:, 1) + 180, 360) - 180), 40.8, 7125), AbsTol=1e-12);
        end

        function boresight_past_360(tc)
            p1 = part0_f1245_pattern_rev1(1, tc.make_row(gs_azimuth=359.96), tc.Header, 7125);
            p2 = part0_f1245_pattern_rev1(1, tc.make_row(gs_azimuth=-0.04), tc.Header, 7125);
            tc.verifyEqual(p2, p1, AbsTol=1e-9);
            [~, i] = max(p1(:, 2));
            tc.verifyEqual(p1(i, 1), 359.96, AbsTol=1e-9);
        end

        function pattern_errors(tc)
            tc.verifyError(@() part0_f1245_pattern_rev1(1, tc.make_row(gs_azimuth=NaN), tc.Header, 7125), "p2p:Part0Pattern");
            tc.verifyError(@() part0_f1245_pattern_rev1(1, tc.make_row(rx_ant_gain_mb=[]), tc.Header, 7125), "p2p:Part0Pattern");
            tc.verifyError(@() part0_f1245_pattern_rev1(1, tc.make_row(ant_diamter_m=Inf), tc.Header, 7125), "p2p:Part0Pattern");
        end
    end
end
