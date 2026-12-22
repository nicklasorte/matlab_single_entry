classdef test_part0_rx_pattern_rev1 < matlab.unittest.TestCase
    %TEST_PART0_RX_PATTERN_REV1 Receive antenna patterns by name (PLAN_antenna_backlobe.md, pass conditions 4 to 6).
    %   Synthetic rows only; 7125 MHz. Run with: runtests('test_part0_rx_pattern_rev1')
    %   Hand values: 1.8 m, D/lambda = 1.8*7125/299.792458 = 42.7796;
    %   F.1245-3 back lobe -3 - 5 log10(42.7796) = -11.1561 dBi.

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
        end
    end

    methods (Static)
        function [row, hdr] = row(name, varargin)
            % One cell_sim_data row; name-value pairs override the defaults
            v = struct(data_label1='S1', rx_ant_gain_mb=40.5, gs_azimuth=30, ant_diamter_m=1.8, ...
                ant_hor_beamwidth=1.5, Antenna_Pattern_Str=char(name), pattern_base='itu_antenna_f1245', ...
                ant_fb_db=60, fb_from_deg=140);
            for k = 1:2:numel(varargin)
                v.(varargin{k}) = varargin{k + 1};
            end
            hdr = fieldnames(v).';
            row = struct2cell(v).';
        end
        function g = gain_at(pat, az)
            [~, i] = min(abs(mod(pat(:, 1) - az + 180, 360) - 180));
            g = pat(i, 2);
        end
    end

    methods (Test)
        function f1245_unchanged(tc)
            for k = 1:3
                [row, hdr] = tc.row("itu_antenna_f1245", "gs_azimuth", 10 + 117.3*k, "ant_diamter_m", 0.6*k);
                [pat, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
                tc.verifyEqual(pat, part0_f1245_pattern_rev1(1, row, hdr, 7125));
                tc.verifyEqual(rec.used, "itu_antenna_f1245");
            end
        end

        function f699(tc)
            [row, hdr] = tc.row("itu_antenna_f699");
            pat = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(max(pat(:, 2)), 40.5, AbsTol=1e-12);
            tc.verifyEqual(tc.gain_at(pat, 210), 10 - 10*log10(1.8*7125/299.792458), AbsTol=1e-9);   % -6.3124 dBi
        end

        function fcc_category_a_only(tc)
            % 1.8 m, 40.5 dBi meets Category A: 40.5 - 55 = -14.5 dBi behind
            [row, hdr] = tc.row("fcc_101_115_cat_a");
            [pat, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(tc.gain_at(pat, 210), -14.5, AbsTol=1e-9);
            tc.verifyTrue(rec.cap_applied);
            % 0.9 m, 34.2 dBi, 2.6 degrees: under 38 dBi and wider than 2.2: the base
            [row, hdr] = tc.row("fcc_101_115_cat_a", "rx_ant_gain_mb", 34.2, "ant_diamter_m", 0.9, "ant_hor_beamwidth", 2.6);
            [pat, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
            [rowb, hdrb] = tc.row("itu_antenna_f1245", "rx_ant_gain_mb", 34.2, "ant_diamter_m", 0.9, "ant_hor_beamwidth", 2.6);
            tc.verifyEqual(pat, part0_f1245_pattern_rev1(1, rowb, hdrb, 7125));
            tc.verifyFalse(rec.cap_applied);
        end

        function ntia_category(tc)
            % 0.9 m: Category B, 34.2 - 51 = -16.8 dBi behind; 1.8 m: Category A never binds
            [row, hdr] = tc.row("ntia_5_3_5", "rx_ant_gain_mb", 34.2, "ant_diamter_m", 0.9);
            pat = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(tc.gain_at(pat, 210), -16.8, AbsTol=1e-9);
            [row, hdr] = tc.row("ntia_5_3_5");
            pat = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(tc.gain_at(pat, 210), -11.1561, AbsTol=1e-4);
        end

        function manufacturer_fb(tc)
            % FB 60: 40.5 - 60 = -19.5 dBi from 140 to 180 degrees; base at 120
            [row, hdr] = tc.row("manufacturer_fb");
            [pat, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(tc.gain_at(pat, 30 + 180), -19.5, AbsTol=1e-9);
            tc.verifyEqual(tc.gain_at(pat, 30 + 145), -19.5, AbsTol=1e-9);
            tc.verifyEqual(tc.gain_at(pat, 30 + 120), -11.1561, AbsTol=1e-4);
            tc.verifyEqual([rec.fb_db rec.back_gain_dbi], [60 -19.5], AbsTol=1e-9);
            tc.verifyFalse(rec.fallback);
            % FB 45: 40.5 - 45 = -4.5, above the base: unchanged
            [row, hdr] = tc.row("manufacturer_fb", "ant_fb_db", 45);
            pat = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(tc.gain_at(pat, 210), -11.1561, AbsTol=1e-4);
        end

        function missing_fb_falls_back(tc)
            % [] (a blank extra column), NaN, or no column: the base pattern, flagged
            [rowb, hdrb] = tc.row("itu_antenna_f1245");
            base = part0_f1245_pattern_rev1(1, rowb, hdrb, 7125);
            for v = {[], NaN}
                [row, hdr] = tc.row("manufacturer_fb", "ant_fb_db", v{1});
                [pat, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
                tc.verifyEqual(pat, base);
                tc.verifyTrue(rec.fallback);
                tc.verifyEqual(rec.used, "itu_antenna_f1245");
            end
            [row, hdr] = tc.row("manufacturer_fb");
            keep = ~strcmp(hdr, 'ant_fb_db');
            [pat, rec] = part0_rx_pattern_rev1(1, row(keep), hdr(keep), 7125);
            tc.verifyEqual(pat, base);
            tc.verifyTrue(rec.fallback);
        end

        function blank_diameter(tc)
            % RP-12: no diameter: D/lambda from gain; NTIA category from that diameter
            [row, hdr] = tc.row("ntia_5_3_5", "ant_diamter_m", []);
            pat = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(max(pat(:, 2)), 40.5, AbsTol=1e-12);
        end

        function fcc_gain_or_beamwidth(tc)
            % Red team RT-02: D6 is gain >= 38 dBi OR beamwidth <= 2.2 degrees.
            % 1.2 m, 36 dBi, 2.0 degrees meets it on beamwidth: 36 - 55 = -19 dBi behind
            [row, hdr] = tc.row("fcc_101_115_cat_a", "rx_ant_gain_mb", 36, "ant_diamter_m", 1.2, "ant_hor_beamwidth", 2.0);
            [pat, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyTrue(rec.cap_applied);
            tc.verifyEqual(tc.gain_at(pat, 210), -19, AbsTol=1e-9);
            % 1.8 m, 40 dBi, 3 degrees meets it on gain: 40 - 55 = -15 dBi behind
            [row, hdr] = tc.row("fcc_101_115_cat_a", "rx_ant_gain_mb", 40, "ant_hor_beamwidth", 3);
            [pat, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyTrue(rec.cap_applied);
            tc.verifyEqual(tc.gain_at(pat, 210), -15, AbsTol=1e-9);
        end

        function fcc_not_category_a_names_the_base(tc)
            % Red team RT-07: no cap applied, so the pattern used is the base
            [row, hdr] = tc.row("fcc_101_115_cat_a", "rx_ant_gain_mb", 34.2, "ant_diamter_m", 0.9, "ant_hor_beamwidth", 2.6);
            [~, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(rec.used, "itu_antenna_f1245");
            tc.verifyEqual(rec.requested, "fcc_101_115_cat_a");
        end

        function blank_diameter_sets_ntia_category(tc)
            % Red team RT-04: 34.2 dBi, no diameter:
            % D = 10^((34.2 - 7.7)/20) * 299.792458/7125 = 0.885 m < 1.2 m: Category B,
            % back 34.2 - 51 = -16.8 dBi
            [row, hdr] = tc.row("ntia_5_3_5", "rx_ant_gain_mb", 34.2, "ant_diamter_m", []);
            [pat, rec] = part0_rx_pattern_rev1(1, row, hdr, 7125);
            tc.verifyEqual(rec.category, "B");
            tc.verifyEqual(tc.gain_at(pat, 210), -16.8, AbsTol=1e-9);
        end

        function fb_from_default_is_140(tc)
            % Red team RT-05: no fb_from_deg column, or a blank one: the cap starts at 140 degrees (D3)
            % 30 + 140 = 170: 40.5 - 60 = -19.5 dBi; 30 + 120 = 150: base -11.1561 dBi
            [row, hdr] = tc.row("manufacturer_fb");
            keep = ~strcmp(hdr, 'fb_from_deg');
            for c = {{row(keep), hdr(keep)}, {tc.row("manufacturer_fb", "fb_from_deg", []), hdr}}
                [pat, rec] = part0_rx_pattern_rev1(1, c{1}{1}, c{1}{2}, 7125);
                tc.verifyEqual(rec.fb_from_deg, 140);
                tc.verifyEqual(tc.gain_at(pat, 170), -19.5, AbsTol=1e-9);
                tc.verifyEqual(tc.gain_at(pat, 150), -11.1561, AbsTol=1e-4);
            end
        end

        function fb_from_deg_outside_5_to_180_errors(tc)
            % Red team RT-01: 0 lowered the peak, 4 lowered 4.5 degrees, 180 failed in the library
            for v = [0 4 4.99 180 200]
                [row, hdr] = tc.row("manufacturer_fb", "fb_from_deg", v);
                tc.verifyError(@() part0_rx_pattern_rev1(1, row, hdr, 7125), "p2p:Part0Pattern");
            end
            % 5 is allowed: the peak and angles under 5 degrees keep the base
            [row, hdr] = tc.row("manufacturer_fb", "fb_from_deg", 5);
            pat = part0_rx_pattern_rev1(1, row, hdr, 7125);
            [rowb, hdrb] = tc.row("itu_antenna_f1245");
            base = part0_f1245_pattern_rev1(1, rowb, hdrb, 7125);
            phi = abs(mod(pat(:, 1) - 30 + 180, 360) - 180);
            tc.verifyEqual(max(pat(:, 2)), 40.5, AbsTol=1e-12);
            tc.verifyEqual(pat(phi < 5, 2), base(phi < 5, 2));
        end

        function errors(tc)
            [row, hdr] = tc.row("manufacturer_fb", "pattern_base", 'itu_antenna_appendix8_annex3');
            tc.verifyError(@() part0_rx_pattern_rev1(1, row, hdr, 7125), "p2p:Part0Pattern");
            [row, hdr] = tc.row("not_a_pattern");
            tc.verifyError(@() part0_rx_pattern_rev1(1, row, hdr, 7125), "p2p:Part0Pattern");
        end
    end
end
