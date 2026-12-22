classdef test_p2_boundary_check_rev1 < matlab.unittest.TestCase
    %TEST_P2_BOUNDARY_CHECK_REV1 Did part 0 search far enough where the link exceeds?
    %   Synthetic sites only. Distances are spherical (km2deg and deg2km),
    %   as in the function, so the hand values below are exact.
    %   DRAFT//PRE-DECISIONAL.

    methods (TestClassSetup)
        function add_paths(tc)
            here = fileparts(mfilename("fullpath"));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "..", "src")));   % grid_points_hybrid_rev1
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "..", "lib")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "..", "data")));  % its US clip polygon
        end
    end

    methods (Static)
        function [bs, d, a] = radials(rx, az, reach_km, step_km)
            % One radial per azimuth: points step_km apart from step_km out,
            % plus the edge point when the reach isn't a whole number of steps.
            if isscalar(reach_km)
                reach_km = repmat(reach_km, size(az));
            end
            d = []; a = [];
            for k = 1:numel(az)          % a handful of radials
                dk = (step_km:step_km:reach_km(k)).';
                if isempty(dk) || dk(end) < reach_km(k)
                    dk = [dk; reach_km(k)]; %#ok<AGROW>
                end
                d = [d; dk]; %#ok<AGROW>
                a = [a; repmat(az(k), numel(dk), 1)]; %#ok<AGROW>
            end
            [la, lo] = reckon(rx(1), rx(2), km2deg(d), a);
            bs = [la lo repmat(25, numel(d), 1)];
        end
    end

    methods (Test)
        function zone_well_inside_passes(tc)
            % Reach 100 km everywhere, 10 km steps; points kept out to 50 km
            % on azimuths 0 to 45. Worst ratio 50/100 = 0.5.
            rx = [40 -100 10];
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, 0:359, 100, 10);
            margin = -10 + 20*(d <= 50 & a <= 45);
            b = p2_boundary_check_rev1(bs, rx, margin, 0, [(0:359).', zeros(360, 1), repmat(100, 360, 1)], 10);
            tc.verifyEqual(b.status, "pass");
            tc.verifyEqual(b.worst_ratio, 0.5, AbsTol=1e-9);
            tc.verifyEqual(height(b.bins), 46);
            tc.verifyFalse(any(b.bins.insufficient));
        end

        function grid_clipped_at_the_border_passes(tc)
            % Part 0's own grid (grid_points_hybrid_rev1, radial layout) for
            % a synthetic receiver 50 km north of the US-Mexico border: reach
            % 200 km everywhere, 10 km grid, a 200 km simulation area. The
            % grid's US + 50 km clip cuts the southern radials at about
            % 100 km. Every point within 150 km is kept. North, 150/200 =
            % 0.75 passes; south, the kept points run to the clip, where
            % part 0 places no base stations, so that isn't a search that
            % stopped short: measured against the reach, about 0.5, passes.
            % (Measured against the farthest point in each bin, those bins
            % read 1.0 and failed: 6 of 10 real sites, 2026-12-21.)
            rx = [32.2 -106.5 10];
            keyhole = [(0:359).', zeros(360, 1), repmat(200, 360, 1)];
            [la, lo] = scircle1(rx(1), rx(2), km2deg(200), [], [], [], 721);
            bs = grid_points_hybrid_rev1(1, keyhole, rx, 10, [la lo], 25, anchor_azimuth_deg=0, layout="radial");
            d = deg2km(distance(rx(1), rx(2), bs(:, 1), bs(:, 2)));
            margin = -10 + 20*(d <= 150);
            b = p2_boundary_check_rev1(bs, rx, margin, 0, keyhole, 10);
            tc.verifyEqual(b.status, "pass");
            tc.verifyLessThanOrEqual(b.worst_ratio, 0.75 + 1e-9);
            south = b.bins.azimuth_deg >= 150 & b.bins.azimuth_deg <= 210;
            tc.assertGreaterThan(nnz(south), 0);
            tc.verifyLessThan(max(b.bins.searched_km(south)), 0.7*200, "the clip cuts the southern radials");
            tc.verifyEqual(b.bins.kept_km(south), b.bins.searched_km(south), "kept to the clip", AbsTol=1e-6);
        end

        function kept_point_at_95_percent_fails_on_its_azimuth_only(tc)
            % Reach 100 km, 5 km steps. Kept out to 95 km on azimuth 90 and
            % 50 km on azimuth 10. Limit = min(0.9*100, 100 - 5) = 90 km:
            % azimuth 90 fails (95 > 90, ratio 0.95), azimuth 10 passes.
            rx = [40 -100 10];
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, 0:359, 100, 5);
            margin = -10 + 20*((a == 90 & d <= 95) | (a == 10 & d <= 50));
            b = p2_boundary_check_rev1(bs, rx, margin, 0, [(0:359).', zeros(360, 1), repmat(100, 360, 1)], 5);
            tc.verifyEqual(b.status, "insufficient");
            tc.verifyEqual(b.worst_ratio, 0.95, AbsTol=1e-9);
            bad = b.bins(b.bins.insufficient, :);
            tc.verifyEqual(bad.azimuth_deg, 90);
            tc.verifyEqual(bad.limit_km, 90, AbsTol=1e-9);
            tc.verifyEqual(b.bins.limit_km(b.bins.azimuth_deg == 10), 90, AbsTol=1e-9);
        end

        function short_back_reach_is_not_a_false_alarm(tc)
            % The case the polygon check flagged on 2026-12-21: reach 27 km in
            % front (azimuths -60 to 60) and 0.5 km behind, 2.5 km steps,
            % points kept only in front out to 2.5 km. The radial zone's
            % fixed 1 km circle crosses 90% of the 0.5 km back reach, so
            % p2_zones_rev1 flags it; the point check passes it: limit
            % min(0.9*27, 27 - 2.5) = 24.3 km, worst ratio 2.5/27 = 0.0926.
            rx = [40 -100 10];
            az = 0:359;
            front = az <= 60 | az >= 300;
            reach = 27*front + 0.5*~front;
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, az(front), 27, 2.5);
            margin = -10 + 20*(d <= 2.5 & (a <= 5 | a >= 355));
            azi = [az.', zeros(360, 1), reach.'];
            b = p2_boundary_check_rev1(bs, rx, margin, 0, azi, 2.5);
            tc.verifyEqual(b.status, "pass");
            tc.verifyEqual(b.worst_ratio, 2.5/27, AbsTol=1e-9);
            z = p2_zones_rev1(bs, rx, margin, margin, 0, azi);
            tc.verifyTrue(z.buffer_exceeded_radial, "the polygon check flags this site");
        end

        function within_one_coarse_step_of_the_edge_fails(tc)
            % Reach 27 km, 10 km steps: points at 10, 20, and 27 km. Kept out
            % to 20 km on azimuth 0. Ratio 20/27 = 0.741 is under 0.9, but the
            % limit is min(0.9*27, 27 - 10) = 17 km, so 20 km fails.
            rx = [40 -100 10];
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, 0:359, 27, 10);
            margin = -10 + 20*(a == 0 & d <= 20);
            b = p2_boundary_check_rev1(bs, rx, margin, 0, [(0:359).', zeros(360, 1), repmat(27, 360, 1)], 10);
            tc.verifyEqual(b.status, "insufficient");
            tc.verifyEqual(b.worst_ratio, 20/27, AbsTol=1e-9);
            tc.verifyEqual(b.bins.limit_km, 17, AbsTol=1e-9);
        end

        function azimuth_wraps_at_360(tc)
            % Radials at 0.6, 1.6, ..., 359.6 degrees. The one at 359.6 goes
            % in the 0 degree bin, not a 360 degree bin.
            rx = [40 -100 10];
            az = 0.6:1:359.6;
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, az, 100, 10);
            margin = -10 + 20*(abs(a - 359.6) < 1e-9 & d <= 30);
            b = p2_boundary_check_rev1(bs, rx, margin, 0, [az.', zeros(360, 1), repmat(100, 360, 1)], 10);
            tc.verifyEqual(b.bins.azimuth_deg, 0);
            tc.verifyTrue(all(b.bins.azimuth_deg >= 0 & b.bins.azimuth_deg < 360));
            tc.verifyEqual(b.worst_ratio, 0.3, AbsTol=1e-9);
        end

        function two_receive_points_use_the_reach(tc)
            % Two receive points 100 km apart (a square grid in part 0). Each
            % point goes to its nearest receive point; the extent is part 0's
            % reach on that azimuth, 50 km here. Kept 48 km from receive point
            % 1: limit min(45, 45) = 45 km, ratio 48/50 = 0.96, fails.
            rx = [40 -100 10; 40 -98.825 10];
            [la, lo] = reckon(rx(1, 1), rx(1, 2), km2deg([20; 48]), [270; 270]);
            [lb, lob] = reckon(rx(2, 1), rx(2, 2), km2deg([20; 30]), [90; 90]);
            bs = [la lo; lb lob];
            bs(:, 3) = 25;
            margin = [5; 5; 5; -5];
            azi = [(0:359).', zeros(360, 1), repmat(50, 360, 1)];
            b = p2_boundary_check_rev1(bs, rx, margin, 0, azi, 5);
            tc.verifyEqual(b.status, "insufficient");
            tc.verifyEqual(b.worst_ratio, 0.96, AbsTol=1e-6);
            bad = b.bins(b.bins.insufficient, :);
            tc.verifyEqual(bad.rx_index, 1);
            tc.verifyEqual(bad.azimuth_deg, 270);
        end

        function nothing_kept_or_no_points(tc)
            rx = [40 -100 10];
            azi = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            [bs, d] = test_p2_boundary_check_rev1.radials(rx, 0:359, 100, 10);
            b = p2_boundary_check_rev1(bs, rx, -ones(size(d)), 0, azi, 10);
            tc.verifyEqual(b.status, "none");
            tc.verifyTrue(isnan(b.worst_ratio));
            tc.verifyEqual(height(b.bins), 0);
            b = p2_boundary_check_rev1(zeros(0, 3), rx, zeros(0, 1), 0, azi, 10);
            tc.verifyEqual(b.status, "none");
        end

        function mitigation_shifts_what_is_kept(tc)
            % Margin 3 dB at 95 km on azimuth 90: kept with 0 dB mitigation
            % (fails), not kept with 5 dB (nothing kept).
            rx = [40 -100 10];
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, 0:359, 100, 5);
            margin = -10 + 13*(a == 90 & d == 95);
            azi = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            tc.verifyEqual(p2_boundary_check_rev1(bs, rx, margin, 0, azi, 5).status, "insufficient");
            tc.verifyEqual(p2_boundary_check_rev1(bs, rx, margin, 5, azi, 5).status, "none");
        end

        function size_mismatch_errors(tc)
            rx = [40 -100 10];
            azi = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            tc.verifyError(@() p2_boundary_check_rev1(zeros(4, 3), rx, zeros(3, 1), 0, azi, 10), "p2p:BoundaryCheck");
        end
    end
end
