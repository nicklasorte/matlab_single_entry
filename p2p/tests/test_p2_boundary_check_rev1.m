classdef test_p2_boundary_check_rev1 < matlab.unittest.TestCase
    %TEST_P2_BOUNDARY_CHECK_REV1 Did part 0 search far enough where the link exceeds?
    %   Synthetic sites only. Points are placed and measured on WGS84
    %   (reckon and distance with wgs84Ellipsoid("km")), as part 0's grid and
    %   the function are, so the hand values below are exact.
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
            [la, lo] = reckon(rx(1), rx(2), d, a, wgs84Ellipsoid("km"));
            bs = [la lo repmat(25, numel(d), 1)];
        end
    end

    methods (Static)
        function [bs, d, az] = real_grid(rx, table, grid_km, anchor_deg)
            % Part 0's own radial grid for a keyhole table; the simulation
            % area is the polygon of the table's reach, as part 0 builds it
            [la, lo] = reckon(rx(1), rx(2), table(:, 3), table(:, 1), wgs84Ellipsoid("km"));
            bs = grid_points_hybrid_rev1(1, table, rx, grid_km, [la lo; la(1) lo(1)], 25, ...
                anchor_azimuth_deg=anchor_deg, layout="radial");
            [d, az] = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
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
            d = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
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
            [la, lo] = reckon(rx(1, 1), rx(1, 2), [20; 48], [270; 270], wgs84Ellipsoid("km"));
            [lb, lob] = reckon(rx(2, 1), rx(2, 2), [20; 30], [90; 90], wgs84Ellipsoid("km"));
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

        function sharp_reach_step_uses_the_grids_row(tc)
            % RT-01 (red team 2026-12-21): integer-degree table, reach 100 km
            % on row 45 and 200 km on row 46. The radial at 45.347 degrees
            % takes row 45's reach (the nearest row), so its points run to
            % 100 km (10 km grid). All of them kept: the zone runs to the end
            % of the search. Against row 45's reach, the limit is
            % min(0.9*100, 100 - 10) = 90 km and 100 km fails. (Linear
            % interpolation read 134.7 km, a 121.2 km limit, and passed.)
            rx = [40 -100 10];
            reach = repmat(100, 360, 1);
            reach(47) = 200;                                    % row 46 degrees
            table = [(0:359).', zeros(360, 1), reach];
            [bs, d, az] = test_p2_boundary_check_rev1.real_grid(rx, table, 10, 45.347);
            on = abs(az - 45.347) < 1e-6;
            tc.assumeEqual(max(d(on)), 100, AbsTol=1e-6);
            b = p2_boundary_check_rev1(bs, rx, -10 + 20*on, 0, table, 10);
            tc.verifyEqual(b.status, "insufficient");
            tc.verifyEqual(b.bins.reach_km, 100);
            tc.verifyEqual(b.bins.limit_km, 90, AbsTol=1e-9);
        end

        function east_radial_measured_on_wgs84(tc)
            % RT-01: reach 99.9 km everywhere, 10 km grid. The radial
            % nearest due east (the grid thins radials to about one per grid
            % step of arc) ends 90 km out on WGS84, about 89.8 km on a
            % sphere; limit min(0.9*99.9, 99.9 - 10) = 89.9 km, so all
            % points kept on it fails.
            rx = [38.5 -100 10];
            table = [(0:359).', zeros(360, 1), repmat(99.9, 360, 1)];
            [bs, d, az] = test_p2_boundary_check_rev1.real_grid(rx, table, 10, 0);
            ends = unique(round(az(abs(d - 90) < 1e-6), 6));
            [~, i] = min(abs(ends - 90));
            tc.assumeLessThan(abs(ends(i) - 90), 10);
            on = abs(az - ends(i)) < 1e-6;
            tc.assumeEqual(max(d(on)), 90, AbsTol=1e-6);
            b = p2_boundary_check_rev1(bs, rx, -10 + 20*on, 0, table, 10);
            tc.verifyEqual(b.status, "insufficient");
            tc.verifyEqual(b.worst_ratio, 90/99.9, AbsTol=1e-9);
        end

        function nearest_row_wraps_at_360(tc)
            % RT-04: integer-degree table, reach 100 km on row 0 and 50 km
            % elsewhere. The radial at 359.6 degrees is 0.4 degrees from row
            % 0, so its reach is 100 km. Kept to 60 km: 60/100 = 0.6, passes.
            % (Row 359's 50 km would give a 40 km limit and a false alarm.)
            rx = [40 -100 10];
            reach = repmat(50, 360, 1);
            reach(1) = 100;
            table = [(0:359).', zeros(360, 1), reach];
            [bs, d, az] = test_p2_boundary_check_rev1.real_grid(rx, table, 10, 359.6);
            on = abs(mod(az, 360) - 359.6) < 1e-6;
            tc.assumeGreaterThanOrEqual(max(d(on)), 60 - 1e-6);
            b = p2_boundary_check_rev1(bs, rx, -10 + 20*(on & d <= 60 + 1e-6), 0, table, 10);
            tc.verifyEqual(b.status, "pass");
            tc.verifyEqual(b.bins.reach_km, 100);
            tc.verifyEqual(b.worst_ratio, 0.6, AbsTol=1e-9);
        end

        function near_duplicate_table_azimuths(tc)
            % RT-06: a 0.1 degree table plus a 45.3 degree row 7e-15 from the
            % table's own 45.3 row. Reach 100 km; one point kept 50 km out on
            % 45 degrees: 0.5, passes (no error).
            rx = [40 -100 10];
            az = sort([(0:0.1:359.9).'; 45.3]);
            table = [az, zeros(size(az)), repmat(100, size(az))];
            [la, lo] = reckon(rx(1), rx(2), 50, 45, wgs84Ellipsoid("km"));
            b = p2_boundary_check_rev1([la lo 25], rx, 5, 0, table, 10);
            tc.verifyEqual(b.status, "pass");
            tc.verifyEqual(b.worst_ratio, 0.5, AbsTol=1e-9);
        end

        function kept_probe_is_insufficient(tc)
            % RT-07: grid points out to 100 km pass (kept to 50 km, 0.5), but
            % one probe past the reach (110 km on 20 degrees) is kept: the
            % zone continues outside the search, insufficient. Probes stay
            % out of the edge bins and the worst ratio.
            rx = [40 -100 10];
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, 0:359, 100, 10);
            [pa, po] = reckon(rx(1), rx(2), 110, (0:5:355).', wgs84Ellipsoid("km"));
            probe = [false(size(d)); true(72, 1)];
            margin = [-10 + 20*(d <= 50 & a <= 45); -10 + 20*((0:5:355).' == 20)];
            table = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            b = p2_boundary_check_rev1([bs; pa po repmat(25, 72, 1)], rx, margin, 0, table, 10, probe=probe);
            tc.verifyEqual(b.status, "insufficient");
            tc.verifyEqual(b.probes_kept, 1);
            tc.verifyEqual(b.probes_checked, 72);
            tc.verifyEqual(b.worst_ratio, 0.5, AbsTol=1e-9);
            tc.verifyFalse(any(b.bins.insufficient));
        end

        function probes_not_kept_pass(tc)
            rx = [40 -100 10];
            [bs, d, a] = test_p2_boundary_check_rev1.radials(rx, 0:359, 100, 10);
            [pa, po] = reckon(rx(1), rx(2), 110, (0:5:355).', wgs84Ellipsoid("km"));
            probe = [false(size(d)); true(72, 1)];
            margin = [-10 + 20*(d <= 50 & a <= 45); -10*ones(72, 1)];
            table = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            b = p2_boundary_check_rev1([bs; pa po repmat(25, 72, 1)], rx, margin, 0, table, 10, probe=probe);
            tc.verifyEqual(b.status, "pass");
            tc.verifyEqual(b.probes_kept, 0);
            % only probes kept, no grid point: still insufficient
            b = p2_boundary_check_rev1([bs; pa po repmat(25, 72, 1)], rx, [-10*ones(size(d)); 5*ones(72, 1)], 0, table, 10, probe=probe);
            tc.verifyEqual(b.status, "insufficient");
            tc.verifyTrue(isnan(b.worst_ratio));
        end

        function size_mismatch_errors(tc)
            rx = [40 -100 10];
            azi = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            tc.verifyError(@() p2_boundary_check_rev1(zeros(4, 3), rx, zeros(3, 1), 0, azi, 10), "p2p:BoundaryCheck");
            tc.verifyError(@() p2_boundary_check_rev1(zeros(4, 3), rx, zeros(4, 1), 0, azi, 10, probe=false(3, 1)), "p2p:BoundaryCheck");
        end
    end
end
