classdef test_fdr_receivers_rev1 < matlab.unittest.TestCase
    %TEST_FDR_RECEIVERS_REV1 Tests for oobe_eirp_mask_rev1 and fdr_receivers_rev1.
    %   Run with: runtests('test_fdr_receivers_rev1')

    properties
        TxOff
        TxAtt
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
            % The rev109 segments: the third starts inside the second.
            seg = [7400 7420 -13; 7420 7440 -30; 7430 Inf -40];
            [off, eirp] = tc.verifyWarning(@() oobe_eirp_mask_rev1(1, 100, 7350, 37.5, seg), ...
                "single_entry:OOBEOverlap");
            [off2, eirp2] = oobe_eirp_mask_rev1(1, 100, 7350, 37.5, [7400 7420 -13; 7420 7430 -30; 7430 Inf -40]);
            tc.verifyEqual(eirp(ismember(off, off2)), eirp2(ismember(off2, off)), AbsTol=1e-12);
        end

        function uncovered_offset_errors(tc)
            tc.verifyError(@() oobe_eirp_mask_rev1(1, 100, 7350, 37.5, [7410 Inf -13]), "single_entry:OOBEMask");
        end

        function vector_equals_single_calls(tc)
            bw = [30; 10; 30; 60; 10];
            df = [100; 125; 0; 300; 50];
            v = fdr_receivers_rev1(1, tc.TxOff, tc.TxAtt, bw, df);
            tc.verifySize(v, [5 1]);
            for k = 1:5
                tc.verifyEqual(v(k), fdr_receivers_rev1(1, tc.TxOff, tc.TxAtt, bw(k), df(k)), AbsTol=1e-9);
            end
        end

        function rises_with_separation(tc)
            df = (0:10:400).';
            v = fdr_receivers_rev1(1, tc.TxOff, tc.TxAtt, repmat(30, size(df)), df);
            % Flat while the receiver sits inside the carrier, then rising.
            % Tolerance: FDR_itu_337's stated accuracy (better than 0.001 dB).
            tc.verifyTrue(all(diff(v) >= -1e-3));
            tc.verifyGreaterThan(v(end) - v(1), 40);
        end

        function on_tune_near_bandwidth_ratio(tc)
            % SM.337 eq. (6): OTR is about 10log10(B_T/B_R) when B_T > B_R
            % (100 MHz carrier into a 30 MHz receiver: 5.2 dB).
            v = fdr_receivers_rev1(1, tc.TxOff, tc.TxAtt, 30, 0);
            tc.verifyEqual(v, 10*log10(100/30), AbsTol=1);
        end

        function on_tune_tracks_each_bandwidth(tc)
            % Each receiver uses its own bandwidth: 10, 30, and 60 MHz receivers
            % on tune give about 10, 5.2, and 2.2 dB (eq. 6) in one call.
            bw = [10; 30; 60];
            v = fdr_receivers_rev1(1, tc.TxOff, tc.TxAtt, bw, zeros(3, 1));
            tc.verifyEqual(v, 10*log10(100 ./ bw), AbsTol=1);
            tc.verifyTrue(all(diff(v) < 0), "wider receiver, less on-tune rejection");
        end

        function size_mismatch_errors(tc)
            tc.verifyError(@() fdr_receivers_rev1(1, tc.TxOff, tc.TxAtt, [30; 30], 100), "single_entry:FDR");
        end
    end
end
