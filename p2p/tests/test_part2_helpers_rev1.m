classdef test_part2_helpers_rev1 < matlab.unittest.TestCase
    %TEST_PART2_HELPERS_REV1 Helpers for part 2 rev16 (PLAN_part2.md): nearest azimuth,
    %   margin, zones, zone checks, and zone population. Synthetic data only.
    %   Where the method is rev15's, rev15's own helpers (matlab_single_entry lib)
    %   are the reference. Run with: runtests('test_part2_helpers_rev1')

    properties
        Tmp
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            lib = fullfile(fileparts(root), "lib");     % rev15's helpers, the reference
            if isfolder(lib)
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(lib));
            end
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(tc.Tmp));   % rev15's zone helper saves PNGs here
        end
    end

    methods (Test)
        %% p2_nearest_azimuth_rev1
        function nearest_azimuth_wraps(tc)
            % Table 0, 90, 180, 270, 359. Expected rows: 359.6 -> 0 (0.4 away,
            % not 359 at 0.6), 0.4 -> 0, 300 -> 270 (30 vs 59), 358.9 -> 359
            az = [0; 90; 180; 270; 359];
            tc.verifyEqual(p2_nearest_azimuth_rev1(az, [359.6; 0.4; 300; 358.9]), [1; 1; 4; 5]);
        end

        function nearest_azimuth_near_duplicates(tc)
            % Red team RT-06 (2026-12-21): a 0.1 degree table plus a 45.3
            % row typed separately, 7e-15 from the table's own 45.3 row.
            % Treated as one azimuth (first row wins), no error: query 45.31
            % gets the first 45.3 row (454, 1-based), query 45.36 the 45.4
            % row.
            az = [(0:0.1:359.9).'; 45.3];
            tc.assumeTrue(abs(az(454) - az(end)) > 0 && abs(az(454) - az(end)) < 1e-12);
            tc.verifyEqual(p2_nearest_azimuth_rev1(az, [45.31; 45.36]), [454; 455]);
        end

        function nearest_azimuth_repeats_and_ties(tc)
            % Part 0's non-custom table repeats an azimuth (P2-06): the first
            % row wins. A tie goes to the lower azimuth, as nearestpoint_app
            % does: 45 between 0 and 90 -> row 1; 315 between 270 and 0 (360)
            % -> 270, row 4. A 360 row is the same azimuth as 0: first wins.
            az = [0; 90; 90; 180; 270; 360];
            tc.verifyEqual(p2_nearest_azimuth_rev1(az, [90.2; 45; 225]), [2; 1; 4]);
            az2 = [0; 90; 180; 270];
            tc.verifyEqual(p2_nearest_azimuth_rev1(az2, 315), 4);
            tc.verifyEqual(p2_nearest_azimuth_rev1(az, 359.9), 1);
        end

        function nearest_azimuth_matches_rev15_without_wrap(tc)
            % Away from the wrap, the same rows as nearestpoint_app on a
            % custom 0:360 table
            az = (0:360).';
            q = 0.5 + 358 * rand(RandStream("mt19937ar", Seed=1), 500, 1);
            tc.verifyEqual(p2_nearest_azimuth_rev1(az, q), nearestpoint_app(1, q, az));
        end

        %% p2_margin_rev1
        function margin_max_over_points_each_reliability(tc)
            % Table 150 dB at every azimuth. Two receive points, three sites, K = 2.
            % Reliability 1 path loss [100 120; 130 110; 140 140]:
            %   margins [50 30; 20 40; 10 10], max [50; 40; 10], from point [1; 2; 1] (tie -> first)
            % Reliability 2 adds 5 dB: max [45; 35; 5], same points.
            % Modes [0 5; 6 9; 10 0] at those points: [0; 9; 10].
            az = [(0:360).', repmat(150, 361, 1), repmat(50, 361, 1)];
            rx = [38.5 -98.5; 38.6 -98.4];
            [la, lo] = reckon(38.5, -98.5, km2deg([10; 20; 30]), [10; 100; 250]);
            pl = cat(3, [100 120; 130 110; 140 140], [105 125; 135 115; 145 145]);
            pm = [0 5; 6 9; 10 0];
            r = p2_margin_rev1(az, rx, [la lo], pl, pm);
            tc.verifyEqual(r.margin_db, [50 45; 40 35; 10 5]);
            tc.verifyEqual(r.point_idx, [1 1; 2 2; 1 1]);
            tc.verifyEqual(r.mode_code, [0 0; 9 9; 10 10]);
            tc.verifySize(r.margin_pp_db, [3 2 2]);
            tc.verifyEqual(r.margin_pp_db(:, :, 1), [50 30; 20 40; 10 10]);
        end

        function margin_uses_each_points_azimuth(tc)
            % Table 100 dB from 0 to 179 and 200 dB from 180 to 360; a site due
            % north of the receive point (azimuth 0) needs 100 dB, due south 200.
            % Path loss 90 dB: margins 10 and 110.
            az = [(0:360).', [repmat(100, 180, 1); repmat(200, 181, 1)]];
            [la, lo] = reckon(38.5, -98.5, km2deg([5; 5]), [0.2; 179.8 + 0.4]);
            r = p2_margin_rev1(az, [38.5 -98.5], [la lo], [90; 90], [0; 0]);
            tc.verifyEqual(r.margin_db, [10; 110]);
        end

        function margin_rejects_mismatched_sizes(tc)
            az = [(0:360).', repmat(150, 361, 1)];
            tc.verifyError(@() p2_margin_rev1(az, [0 0; 1 1], [0.1 0.1], [100 100 100], [0 0 0]), "p2p:Part2Inputs");
        end

        %% p2_zones_rev1
        function no_kept_points_gives_empty_row(tc)
            % P2-12: nothing kept -> n_kept 0 and empty zones (rev15 leaves the row empty)
            z = p2_zones_rev1([0.1 0.1; 0.2 0.2], [0 0], [5; 6], [5; 6], 10, tc.flat_table(50));
            tc.verifyEqual(z.n_kept, 0);
            tc.verifyEmpty(z.convex);
            tc.verifyEmpty(z.radial);
        end

        function keep_rule_is_exact(tc)
            % P2-08: margin exactly equal to the mitigation is kept; one ulp-ish
            % below is not. 10.25 and 2^-40 are exact in binary.
            rx = [38.5 -98.5];
            [la, lo] = reckon(rx(1), rx(2), km2deg([5.3; 6.7]), [40.4; 130.6]);
            m = [10.25; 10.25 - 2^-40];
            z = p2_zones_rev1([la lo], rx, m, m, 10.25, tc.flat_table(50));
            tc.verifyEqual(z.n_kept, 1);
        end

        function knn_distance_rounded_up(tc)
            % Kept sites 10.3 km and 20.4 km from the one receive point:
            % max_knn_km = ceil(20.4) = 21 (rev15 rounds up)
            rx = [38.5 -98.5];
            [la, lo] = reckon(rx(1), rx(2), km2deg([10.3; 20.4; 3.3]), [0.4; 90.6; 200.5]);
            z = p2_zones_rev1([la lo], rx, [5; 5; 5], [5; 5; 5], 0, tc.flat_table(50));
            tc.verifyEqual(z.max_knn_km, 21);
            tc.verifyEqual(z.max_margin_db, 5);
        end

        function radial_zone_matches_rev15_one_point(tc)
            % One receive point: the radial zone equals rev15's radial_bound_rev2
            % on the kept points (farthest per whole degree, km rounded up, 1 km circle).
            % By hand: sites at azimuth 10.3 (5.2 km) and 10.7 (7.9 km) put
            % ceil(7.9) = 8 km on azimuths 10 and 11.
            rx = [38.5 -98.5];
            [la, lo] = reckon(rx(1), rx(2), km2deg([5.2; 7.9; 3.1]), [10.3; 10.7; 200.5]);
            z = p2_zones_rev1([la lo], rx, [3; 3; 3], [3; 3; 3], 0, tc.flat_table(50));
            ref = radial_bound_rev2(1, rx, [la lo], 1);
            tc.verifyEqual(z.radial, ref, AbsTol=1e-12);
            d = deg2km(distance(rx(1), rx(2), z.radial(:, 1), z.radial(:, 2)));
            a = round(azimuth(rx(1), rx(2), z.radial(:, 1), z.radial(:, 2)));
            tc.verifyEqual(max(d(a == 10)), 8, AbsTol=1e-9);
        end

        function zones_match_rev15_two_points(tc)
            % Two receive points, random sites and margins: max_knn_km, the
            % convex and radial zones (same vertex sets), and max_margin_db
            % equal rev15's plot_zone_miti_reli_radial_multi_geoplot_rev5
            s = RandStream("mt19937ar", Seed=7);
            rx = [38.5 -98.5; 38.55 -98.45];
            n = 400;
            [la, lo] = reckon(rx(1, 1), rx(1, 2), km2deg(2 + 40 * rand(s, n, 1)), 360 * rand(s, n, 1));
            mpp = 20 * randn(s, n, 2);
            m = max(mpp, [], 2);
            miti = 3;
            set(groot, "DefaultFigureVisible", "off");
            restore = onCleanup(@() set(groot, "DefaultFigureVisible", "on"));
            [ref_knn, ref_convex, ref_max, ref_radial] = plot_zone_miti_reli_radial_multi_geoplot_rev5( ...
                1, m - miti, [la lo], rx, "L1", "ITM", 50, 1, miti, mpp - miti);
            z = p2_zones_rev1([la lo], rx, m, mpp, miti, tc.flat_table(100));
            tc.verifyEqual(z.max_knn_km, ref_knn);
            tc.verifyEqual(z.max_margin_db, ref_max);
            tc.verifyEqual(sortrows(unique(round(z.convex, 12), "rows")), sortrows(unique(round(ref_convex, 12), "rows")));
            tc.verifyEqual(sortrows(unique(round(z.radial, 12), "rows")), sortrows(unique(round(ref_radial, 12), "rows")));
            tc.verifyFalse(z.convex_from_radial);
        end

        function small_convex_zone_uses_radial(tc)
            % P2-03 (Nick: use the radial zone): one kept site plus the receive
            % point (2 points), and sites collinear with the receive point on the
            % equator, can't make a hull. Expected: convex == radial, flagged.
            rx = [38.5 -98.5];
            [la, lo] = reckon(rx(1), rx(2), km2deg(6.4), 77.7);
            z = p2_zones_rev1([la lo], rx, 4, 4, 0, tc.flat_table(50));
            tc.verifyTrue(z.convex_from_radial);
            tc.verifyEqual(z.convex, z.radial);
            [la2, lo2] = reckon(0, 0, km2deg([5.5; 10.5]), [90; 90]);
            z2 = p2_zones_rev1([la2 lo2], [0 0], [4; 4], [4; 4], 0, tc.flat_table(50));
            tc.verifyTrue(z2.convex_from_radial);
        end

        function buffer_check_every_zone(tc)
            % P2-09: reach 10 km on every azimuth; the check is 90%, 9 km.
            % Sites at 4.2 km: radial reaches ceil(4.2) = 5 km < 9 -> not exceeded.
            % A site at 9.5 km: radial reaches 10 km > 9 -> exceeded (both shapes).
            rx = [38.5 -98.5];
            [la, lo] = reckon(rx(1), rx(2), km2deg([4.2; 4.2; 4.2]), [20.5; 140.5; 260.5]);
            z = p2_zones_rev1([la lo], rx, [5; 5; 5], [5; 5; 5], 0, tc.flat_table(10));
            tc.verifyFalse(z.buffer_exceeded_radial);
            tc.verifyFalse(z.buffer_exceeded_convex);
            [la2, lo2] = reckon(rx(1), rx(2), km2deg([4.2; 9.5; 4.2]), [20.5; 140.5; 260.5]);
            z2 = p2_zones_rev1([la2 lo2], rx, [5; 5; 5], [5; 5; 5], 0, tc.flat_table(10));
            tc.verifyTrue(z2.buffer_exceeded_radial);
            tc.verifyTrue(z2.buffer_exceeded_convex);
        end

        %% p2_zone_checks_rev1
        function zone_checks(tc)
            % A square around the receive point passes; a bowtie isn't simple;
            % a zone that misses the receive point is flagged
            sq = [0 0; 0 1; 1 1; 1 0; 0 0] - 0.5;
            c = p2_zone_checks_rev1(sq, [0 0]);
            tc.verifyTrue(c.simple);
            tc.verifyTrue(c.contains_rx);
            bow = [0 0; 1 1; 1 0; 0 1; 0 0];
            tc.verifyFalse(p2_zone_checks_rev1(bow, [0.5 0.5]).simple);
            tc.verifyFalse(p2_zone_checks_rev1(sq, [3 3]).contains_rx);
        end

        %% p2_zone_population_rev1
        function population_counts_edge_tracts(tc)
            % Zone: the square lat 0..1, lon 0..1. Tracts: inside (pop 10),
            % on an edge (20), on a corner (5), outside (7).
            % Nick: edge tracts count -> population 35, geo IDs [1 2 3].
            zone = [0 0; 0 1; 1 1; 1 0; 0 0];
            lat = [0.5; 0; 1; 1.2]; lon = [0.5; 0.5; 1; 0.5];
            [pop, ids] = p2_zone_population_rev1(zone, lat, lon, [10; 20; 5; 7], [1; 2; 3; 4]);
            tc.verifyEqual(pop, 35);
            tc.verifyEqual(ids, [1; 2; 3]);
        end

        function population_empty_zone(tc)
            [pop, ids] = p2_zone_population_rev1([], [0.5; 2], [0.5; 2], [10; 20], [1; 2]);
            tc.verifyEqual(pop, 0);
            tc.verifyEmpty(ids);
        end

        function population_no_tract_near_the_zone(tc)
            % A zone with no tract center inside its bounding box (a site far
            % from any populated tract): 0 people, no geo IDs, no error.
            % isinterior errors on zero query points, which stopped a real
            % site in the rev15 comparison.
            zone = [0 0; 0 1; 1 1; 1 0; 0 0];
            [pop, ids, inside] = p2_zone_population_rev1(zone, [5; 6], [5; 6], [10; 20], [1; 2]);
            tc.verifyEqual(pop, 0);
            tc.verifyEmpty(ids);
            tc.verifyEqual(inside, false(2, 1));
        end

        function population_matches_rev15_off_edges(tc)
            % Random tract centers (none on an edge): the same tracts as rev15's
            % find_points_inside_contour_two_step
            s = RandStream("mt19937ar", Seed=3);
            [zl, zo] = reckon(38.5, -98.5, km2deg(30 + 10 * rand(s, 60, 1)), sort(360 * rand(s, 60, 1)));
            zone = [zl zo; zl(1) zo(1)];
            lat = 38.5 + (rand(s, 3000, 1) - 0.5); lon = -98.5 + (rand(s, 3000, 1) - 0.5);
            pop = randi(s, 5000, 3000, 1);
            ref = find_points_inside_contour_two_step(1, zone, [lat lon]);
            [p, ids] = p2_zone_population_rev1(zone, lat, lon, pop, (1:3000).');
            tc.verifyEqual(ids, sort(ref(:)));
            tc.verifyEqual(p, sum(pop(ref)));
        end
    end

    methods (Static)
        function t = flat_table(reach_km)
            % Azimuth table: 0:360, required path loss 150 dB, reach reach_km
            t = [(0:360).', repmat(150, 361, 1), repmat(reach_km, 361, 1)];
        end
    end
end
