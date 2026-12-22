classdef test_p2p_probe_points_rev1 < matlab.unittest.TestCase
    %TEST_P2P_PROBE_POINTS_REV1 The probe ring past part 0's reach (red team RT-07).
    %   Synthetic receive points only; distances on WGS84.
    %   DRAFT//PRE-DECISIONAL.

    methods (TestClassSetup)
        function add_paths(tc)
            here = fileparts(mfilename("fullpath"));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "..", "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "..", "data")));
        end
    end

    methods (Static)
        function [d, az] = polar(rx, p)
            [d, az] = distance(rx(1), rx(2), p(:, 1), p(:, 2), wgs84Ellipsoid("km"));
            az = round(mod(az, 360), 6);
        end
    end

    methods (Test)
        function ring_of_three_factors(tc)
            % Reach 100 km everywhere, inland: 72 azimuths (0:5:355) at 110,
            % 125, and 150 km = 216 probes, height 25 m.
            rx = [40 -100 10];
            table = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            p = p2p_probe_points_rev1(1, table, rx, tx_height_m=25);
            tc.verifyEqual(size(p), [216 3]);
            [d, az] = test_p2p_probe_points_rev1.polar(rx, p);
            tc.verifyEqual(sort(unique(round(d, 6))).', [110 125 150], AbsTol=1e-6);
            tc.verifyEqual(unique(az).', 0:5:355, AbsTol=1e-6);
            tc.verifyEqual(unique(p(:, 3)), 25);
        end

        function reach_from_the_nearest_row(tc)
            % Integer table, reach 200 km on row 45 only, 100 km elsewhere:
            % the 45 degree probes are 220, 250, 300 km out; the 50 degree
            % ones 110, 125, 150 km (the grid's nearest-row reach).
            rx = [40 -100 10];
            reach = repmat(100, 360, 1); reach(46) = 200;
            p = p2p_probe_points_rev1(1, [(0:359).', zeros(360, 1), reach], rx);
            [d, az] = test_p2p_probe_points_rev1.polar(rx, p);
            tc.verifyEqual(sort(d(abs(az - 45) < 1e-6)).', [220 250 300], AbsTol=1e-6);
            tc.verifyEqual(sort(d(abs(az - 50) < 1e-6)).', [110 125 150], AbsTol=1e-6);
        end

        function boresight_adds_five_azimuths(tc)
            % Anchor 10.3 degrees adds 8.3, 9.3, 10.3, 11.3, 12.3: 77 azimuths.
            rx = [40 -100 10];
            table = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            p = p2p_probe_points_rev1(1, table, rx, anchor_deg=10.3);
            tc.verifyEqual(size(p, 1), 77*3);
            [~, az] = test_p2p_probe_points_rev1.polar(rx, p);
            tc.verifyTrue(any(abs(az - 10.3) < 1e-6));
        end

        function zero_reach_has_no_probes(tc)
            % Reach 0 from 180 to 359 degrees: probes only on 0:5:175 (36).
            rx = [40 -100 10];
            reach = [repmat(100, 180, 1); zeros(180, 1)];
            p = p2p_probe_points_rev1(1, [(0:359).', zeros(360, 1), reach], rx);
            tc.verifyEqual(size(p, 1), 36*3);
        end

        function past_the_itm_limit_dropped(tc)
            % Reach 400 km, ITM limit 450 km: only the 440 km probes stay.
            rx = [40 -100 10];
            table = [(0:359).', zeros(360, 1), repmat(400, 360, 1)];
            p = p2p_probe_points_rev1(1, table, rx, max_dist_km=450);
            tc.verifyEqual(size(p, 1), 72);
            tc.verifyEqual(unique(round(test_p2p_probe_points_rev1.polar(rx, p), 6)), 440, AbsTol=1e-6);
        end

        function outside_the_clip_dropped(tc)
            % A synthetic receiver on the central California coast, reach
            % 100 km: probes far offshore (west, 110-150 km) fall outside
            % the US + 50 km clip and are dropped, as the grid does there;
            % inland probes stay. A receiver outside the clip (mid-Pacific)
            % isn't clipped, as the grid isn't.
            clip = load("ds_poly_us_cont_50km.mat", "ds_poly_us_cont_50km").ds_poly_us_cont_50km;
            rx = [36.3 -121.85 10];
            table = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            p = p2p_probe_points_rev1(1, table, rx);
            [~, az] = test_p2p_probe_points_rev1.polar(rx, p);
            tc.verifyFalse(any(abs(az - 270) < 1e-6), "no probes far offshore");
            tc.verifyTrue(any(abs(az - 90) < 1e-6), "inland probes kept");
            tc.verifyTrue(all(isinterior(hybrid_crop_poly_rev1(clip, p(:, 1), p(:, 2)), p(:, 2), p(:, 1))));
            p = p2p_probe_points_rev1(1, table, [30 -160 10]);
            tc.verifyEqual(size(p, 1), 216);
        end

        function one_ring_per_receive_point(tc)
            rx = [40 -100 10; 40.2 -100 10];
            table = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            tc.verifyEqual(size(p2p_probe_points_rev1(1, table, rx), 1), 2*216);
        end
    end
end
