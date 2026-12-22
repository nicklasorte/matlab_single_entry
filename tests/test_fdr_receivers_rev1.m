classdef test_fdr_receivers_rev1 < matlab.unittest.TestCase
    %TEST_FDR_RECEIVERS_REV1 Tests for oobe_eirp_mask_rev1 and fdr_receivers_rev1.
    %   The receiver curve is the placeholder 50 MHz receiver in FDR_itu_337
    %   tests/test_fdr_workflow_rev1, normalized to bandwidth. Run with:
    %   runtests('test_fdr_receivers_rev1')

    properties
        TxOff
        TxAtt
    end

    properties (Constant)
        RxNorm = [50 40 28 26 25 0] / 50
        RxLoss = [60 40 6 3 0.1 0]
        Slopes = {"tx_slope_db_dec", -60, "rx_slope_db_dec", -60}
    end

    methods (Static)
        function [off, eirp] = loop_mask(bw, center, cond_pwr, seg)
            % Reference for the mask, written from its help text: offsets
            % 0:1:2.5*bw plus each boundary (edge, segment starts and ends)
            % inside [center, center + 2.5*bw) and 0.1 MHz past it, to 1e-9
            % MHz; in band at offset <= bw/2; else the last segment with
            % start < f <= end; plus the array gain with the default array.
            df_max = 2.5 * bw;
            b = [center + bw/2; seg(:, 1); seg(:, 2)];
            b = b(isfinite(b) & b >= center & b < center + df_max);
            b = round(b - center, 9);
            off = unique([(0:1:df_max).'; b; round(b + 0.1, 9)]);
            eirp = NaN(size(off));
            for i = 1:numel(off)
                if off(i) <= round(bw/2, 9)
                    p = cond_pwr + 10*log10(128) - 10*log10(bw);
                else
                    p = NaN;
                    for k = 1:size(seg, 1)
                        if off(i) > round(seg(k, 1) - center, 9) && off(i) <= round(seg(k, 2) - center, 9)
                            p = seg(k, 3);
                        end
                    end
                end
                rho = interp1([0 0.5 1.0 1.5 2.5], [1 1 0.125 0.063 0], off(i)/bw, "linear", 0);
                eirp(i) = p + 6.4 + 10*log10(6) + 10*log10(1 + rho*63);
            end
        end
    end

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "ext", "FDR_itu_337", "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "ext", "FDR_itu_337", "tests")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            [off, eirp] = oobe_eirp_mask_rev1(1, 100, 7350, 37.5, [7400 7420 -13; 7420 Inf -30]);
            [tc.TxOff, tc.TxAtt] = fdr_mask_from_psd_rev1(off, eirp);
        end
    end

    methods
        function v = fdr(tc, bw, df)
            v = fdr_receivers_rev1(1, tc.TxOff, tc.TxAtt, tc.RxNorm, tc.RxLoss, bw, df, tc.Slopes{:});
        end

        function v = fdr_carrier(tc, tx_bw, center, seg, bw, df)
            % FDR for a carrier of any width, same receiver curve as fdr()
            [off, eirp] = oobe_eirp_mask_rev1(1, tx_bw, center, 37.5 + 10*log10(tx_bw/100), seg);
            [to, ta] = fdr_mask_from_psd_rev1(off, eirp);
            v = fdr_receivers_rev1(1, to, ta, tc.RxNorm, tc.RxLoss, bw, df, tc.Slopes{:});
        end
    end

    methods (Test)
        function mask_matches_calc_oobe_fixture(tc)
            % Independent source: FDR_itu_337's reproduction of calc_oobe_7ghz_rev1
            % (same inputs), which rounds to 0.01 dB.
            [off_ref, eirp_ref] = fixture_7ghz_oobe_mask_rev1();
            [off, eirp] = oobe_eirp_mask_rev1(1, 100, 7350, 37.5, [7400 7420 -13; 7420 Inf -30]);
            tc.verifyEqual(off, off_ref, AbsTol=1e-9);
            tc.verifyEqual(eirp, eirp_ref, AbsTol=0.005);
        end

        function in_band_hand_value(tc)
            % 37.5 + 10log10(128) - 10log10(100) + 6.4 + 10log10(6) + 10log10(64)
            [off, eirp] = oobe_eirp_mask_rev1(1, 100, 7350, 37.5, [7400 Inf -13]);
            tc.verifyEqual(eirp(off == 0), 70.8154, AbsTol=1e-4);
            tc.verifyEqual(eirp(off == 50), eirp(off == 0), "flat across the channel", AbsTol=1e-12);
        end

        function overlapping_segments_later_wins(tc)
            % The third segment starts inside the second.
            seg = [7400 7420 -13; 7420 7440 -30; 7430 Inf -40];
            [off, eirp] = tc.verifyWarning(@() oobe_eirp_mask_rev1(1, 100, 7350, 37.5, seg), ...
                "single_entry:OOBEOverlap");
            [off2, eirp2] = oobe_eirp_mask_rev1(1, 100, 7350, 37.5, [7400 7420 -13; 7420 7430 -30; 7430 Inf -40]);
            tc.verifyEqual(eirp(ismember(off, off2)), eirp2(ismember(off2, off)), AbsTol=1e-12);
        end

        function boundaries_on_the_grid(tc)
            % A 275 MHz carrier at 7262.5 MHz (7125-7400 MHz) has its edge at
            % offset 137.5 MHz, off the 1 MHz grid. The mask needs a point on
            % the edge (in band) and one 0.1 MHz past it (out of band), and the
            % same at a segment boundary (7420 MHz, offset 157.5 MHz).
            [off, eirp] = oobe_eirp_mask_rev1(1, 275, 7262.5, 37.5 + 10*log10(2.75), [7400 7420 -13; 7420 Inf -30]);
            at = @(x) abs(off - x) < 1e-9;
            tc.verifyEqual(nnz(at(137.5)), 1, "channel edge on the grid");
            tc.verifyEqual(eirp(at(137.5)), eirp(off == 0), "the edge point is in band", AbsTol=1e-12);
            tc.verifyLessThan(eirp(at(137.6)), eirp(off == 0) - 40, "0.1 MHz past the edge is out of band");
            tc.verifyEqual(nnz(at(157.5)), 1, "segment boundary on the grid");
            % 7420 MHz is in the -13 segment (f_start < f <= f_end), 7420.1 MHz
            % in the -30 one: 17 dB apart, less the array gain change over
            % 0.1 MHz (rho is 1 below offset/B = 0.5 and falls slowly after).
            tc.verifyEqual(eirp(at(157.5)) - eirp(at(157.6)), 17, AbsTol=0.1);
        end

        function edge_receiver_scales_with_carrier_width(tc)
            % A 50 MHz receiver whose passband starts at the carrier's upper
            % edge (center 25 MHz past it) sees the same PSD edge for any
            % carrier width. With the out-of-band emission at -100 dBm/MHz
            % (negligible), the power it receives is the same, so FDR differs
            % only by the total carrier power:
            %   FDR(275 MHz) - FDR(100 MHz) = 10log10(275/100) = 4.3933 dB.
            seg = [7400 Inf -100];
            f100 = tc.fdr_carrier(100, 7350, seg, 50, 50 + 25);
            f275 = tc.fdr_carrier(275, 7262.5, seg, 50, 137.5 + 25);
            tc.verifyEqual(f275 - f100, 10*log10(2.75), AbsTol=0.01);
        end

        function decimal_edges_stay_in_band(tc)
            % Red team RT-01 (2026-12-21): (center + bw/2) - center isn't
            % always bw/2 in floating point, and the edge point fell out of
            % band or into no segment. Each case: the point on the edge
            % (offset bw/2) carries the in-band level.
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("single_entry:OOBEOverlap"));
            cases = {275.2, 7262.4, [7400 7420 -13; 7420 7440 -30; 7430 Inf -40]   % 7124.8-7400 MHz
                     100.2, 7349.9, [7400 7420 -13; 7420 Inf -30]                  % 7299.8-7400 MHz
                     75.18, 7387.51, [7387.51 + 75.18/2, Inf, -13]};               % edge typed as a sum
            for k = 1:size(cases, 1)
                [bw, c, seg] = cases{k, :};
                [off, eirp] = oobe_eirp_mask_rev1(1, bw, c, 37.5, seg);
                at = abs(off - bw/2) < 1e-6;
                tc.verifyEqual(nnz(at), 1, sprintf("%g MHz at %g MHz: one point on the edge", bw, c));
                tc.verifyEqual(eirp(at), eirp(1), sprintf("%g MHz at %g MHz: edge in band", bw, c), AbsTol=1e-9);
            end
        end

        function decimal_edge_keeps_the_ramp(tc)
            % RT-01, silent case: 100.2 MHz at 7300.1 MHz, OOBE from the edge
            % (7350.2 MHz). The step goes from the edge point (offset 50.1, in
            % band) to 0.1 MHz past it (offset 50.2, out of band), as on the
            % binary-exact grid, not to a point 1e-12 MHz away.
            [off, eirp] = oobe_eirp_mask_rev1(1, 100.2, 7300.1, 37.5, [7350.2 Inf -13]);
            tc.verifyGreaterThan(min(diff(off)), 0.05, "no near-duplicate points");
            k = find(abs(off - 50.1) < 1e-6);
            tc.assertNumElements(k, 1);
            tc.verifyEqual(eirp(k), eirp(1), AbsTol=1e-9);
            tc.verifyEqual(off(k + 1), 50.2, AbsTol=1e-6);
            tc.verifyLessThan(eirp(k + 1), eirp(1) - 40);
        end

        function matches_a_per_segment_loop(tc)
            % The mask against a plain loop over segments (later row wins),
            % same snapped grid, for random widths, centers, and segments.
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("single_entry:OOBEOverlap"));
            s = RandStream("mrg32k3a", Seed=7);
            for k = 1:40
                bw = round(5 + 295*rand(s), 1);
                c = round(7125 + 275*rand(s), 1);
                e = c + bw/2;
                seg = [e, e + 20, -13; e + 20, e + 40, -30; e + 30 + round(10*rand(s), 1), Inf, -40];
                [off, eirp] = oobe_eirp_mask_rev1(1, bw, c, 37.5, seg);
                [off_ref, eirp_ref] = test_fdr_receivers_rev1.loop_mask(bw, c, 37.5, seg);
                tc.verifyEqual(off, off_ref, sprintf("case %d offsets", k), AbsTol=1e-12);
                tc.verifyEqual(eirp, eirp_ref, sprintf("case %d EIRP", k), AbsTol=1e-12);
            end
        end

        function uncovered_offset_errors(tc)
            tc.verifyError(@() oobe_eirp_mask_rev1(1, 100, 7350, 37.5, [7410 Inf -13]), "single_entry:OOBEMask");
        end

        function vector_equals_single_calls(tc)
            bw = [30; 10; 30; 60; 10];
            df = [100; 125; 0; 300; 50];
            v = tc.fdr(bw, df);
            tc.verifySize(v, [5 1]);
            for k = 1:5
                tc.verifyEqual(v(k), tc.fdr(bw(k), df(k)), AbsTol=1e-9);
            end
        end

        function rises_with_separation(tc)
            df = (0:10:400).';
            v = tc.fdr(repmat(30, size(df)), df);
            % Flat while the receiver sits inside the carrier, then rising.
            % Tolerance: FDR_itu_337's stated accuracy (better than 0.001 dB).
            tc.verifyTrue(all(diff(v) >= -1e-3));
            tc.verifyGreaterThan(v(end) - v(1), 40);
        end

        function on_tune_tracks_each_bandwidth(tc)
            % SM.337 eq. (6): on tune, FDR is about 10log10(B_T/B_R) when
            % B_T > B_R: 10, 5.2, and 2.2 dB for 10, 30, and 60 MHz receivers
            % against a 100 MHz carrier, each from its own bandwidth.
            bw = [10; 30; 60];
            v = tc.fdr(bw, zeros(3, 1));
            tc.verifyEqual(v, 10*log10(100 ./ bw), AbsTol=1);
            tc.verifyTrue(all(diff(v) < 0), "wider receiver, less on-tune rejection");
        end

        function size_mismatch_errors(tc)
            tc.verifyError(@() tc.fdr([30; 30], 100), "single_entry:FDR");
        end
    end
end
