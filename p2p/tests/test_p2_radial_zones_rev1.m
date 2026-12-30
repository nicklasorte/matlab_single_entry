classdef test_p2_radial_zones_rev1 < matlab.unittest.TestCase
    %TEST_P2_RADIAL_ZONES_REV1 The radial zone and its fill of thinned directions.
    %   Points come from hybrid_thin_radials_rev1, part 0's own thinning, on 360 lines from
    %   a receive point at 38.5, -98.5. margin is set by hand.
    %   Run with: runtests('test_p2_radial_zones_rev1')

    properties (Constant)
        Rx = [38.5 -98.5]
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            for f = [string(fullfile(root, "src")), string(fullfile(fileparts(root), "src"))]
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(f));
            end
        end
    end

    methods
        function [bs, az, r] = thinned(tc, grid_km, top_km, beam)
            [az, r] = ndgrid((0:359).', grid_km:grid_km:top_km);
            az = az(:);
            r = r(:);
            keep = hybrid_thin_radials_rev1(az, r, 0, 1, grid_km, beam);
            az = az(keep);
            r = r(keep);
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg(r - 1e-6), az + 1e-6);   % just inside, so ceil gives r
            bs = [la lo];
        end

        function d = lengths(tc, polygon)
            d = round(deg2km(distance(tc.Rx(1), tc.Rx(2), polygon(1:360, 1), polygon(1:360, 2))), 3);
        end
    end

    methods (Test)
        function step_under_1_km(tc)
            % Points every 0.1 km to 2 km on 360 lines. All to 0.7 km are over
            % the limit. With a 0.1 km step the zone is 0.7 km in every
            % direction. With the default, distances round up to 1 km
            [az, r] = meshgrid(0:359, (1:20)/10);
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), r(:), az(:), wgs84Ellipsoid("km"));
            m = 0.75 - r(:);
            z = p2_radial_zones_rev1(tc.Rx, [la lo], m, 0, 0.1, 0.1);
            tc.verifyEqual(z.reach_km, 0.7, AbsTol=1e-9);
            d = deg2km(distance(tc.Rx(1), tc.Rx(2), z.polygon{1}(:, 1), z.polygon{1}(:, 2)));
            tc.verifyEqual(d, repmat(0.7, 361, 1), AbsTol=1e-6);
            tc.verifyEqual(p2_radial_zones_rev1(tc.Rx, [la lo], m, 0, 0.1).reach_km, 1);
            % Nothing over the limit: one step
            z = p2_radial_zones_rev1(tc.Rx, [la lo], m - 1, 0, 0.1, 0.1);
            tc.verifyEqual(z.reach_km, 0);
        end

        function uniform_zone_is_whole(tc)
            % Every point within 60 km exceeds, on a 5 km grid (review 2026-12-22 RT-01:
            % rev1 gave 1,452 of 11,310 km2). Each direction must be 60 km.
            [bs, ~, r] = tc.thinned(5, 150, 0);
            z = p2_radial_zones_rev1(tc.Rx, bs, 60 - r, 0, 5);
            tc.verifyEqual(tc.lengths(z.polygon{1}), repmat(60, 360, 1));
            area = areaint(z.polygon{1}(:, 1), z.polygon{1}(:, 2), 6371);
            tc.verifyEqual(area, pi*60^2, RelTol=0.001);
            tc.verifyLessThan(areaint(z.polygon_unfilled{1}(:, 1), z.polygon_unfilled{1}(:, 2), 6371), 0.3*pi*60^2);
            old = p2_zones_rev1(bs, tc.Rx, 60 - r, 60 - r, 0, [(0:359).', repmat([150 200], 360, 1)]);
            tc.verifyLessThan(areaint(old.radial(:, 1), old.radial(:, 2), 6371), 0.3*pi*60^2);
        end

        function unfilled_is_rev1(tc)
            % Without the fill, it's rev1's zone, except that 0 and 360 degrees are one direction
            [bs, ~, r] = tc.thinned(1, 90, 3);
            s = RandStream("mrg32k3a", Seed=9);
            m = 20 - r + 3*randn(s, numel(r), 1);                % about 20 km, inside where most lines start
            t = [(0:359).', repmat([150 200], 360, 1)];
            new = p2_zones_rev2(bs, tc.Rx, m, m, 0, t, 1);
            old = p2_zones_rev1(bs, tc.Rx, m, m, 0, t);
            tc.verifyEqual(new.radial_unfilled(2:360, :), old.radial(2:360, :), AbsTol=1e-9);
            tc.verifyEqual(new.convex, old.convex);
            tc.verifyGreaterThan(new.radial_filled, 0);
        end

        function several_offsets_at_once(tc)
            % margin 60 - r: offsets 0, 20, 45, and 70 keep 60, 40, 15, and no km
            [bs, ~, r] = tc.thinned(1, 90, 3);
            z = p2_radial_zones_rev1(tc.Rx, bs, 60 - r, [0 20 45 70], 1);
            for k = 1:4
                tc.verifyEqual(unique(tc.lengths(z.polygon{k})), max(1, 60 - [0 20 45 59]*[k == 1; k == 2; k == 3; k == 4]));
            end
            tc.verifyEqual(z.reach_km, [60 40 15 0]);
            tc.verifyEqual(z.filled(4), 0);                      % nothing exceeds, so nothing to fill
            tc.verifyEqual(z.n_kept(3), nnz(r <= 15));
        end

        function simulated_gap_stays(tc)
            % At 10 km and 1 km spacing, there's a line every 8 degrees. Block the one at 72 (a
            % hill): it keeps 1 km, and so does 73, which its points count for. The fill to the
            % next line at 80 rises evenly on a log scale: 76 is 3 of 7 steps from 73, and
            % 10^(3/7) = 2.7 km. Far from the hill, every direction is 10 km.
            [bs, az, r] = tc.thinned(1, 90, 0);
            first = accumarray(az + 1, r, [360 1], @min);
            tc.assertEqual(first([72 80] + 1).' <= 10, [true true]);
            tc.assertGreaterThan(min(first((74:79) + 1)), 10);
            m = 10 - r;
            m(az == 72) = -10;
            z = p2_radial_zones_rev1(tc.Rx, bs, m, 0, 1);
            d = tc.lengths(z.polygon{1});
            tc.verifyEqual(d([72 73] + 1), [1; 1]);
            tc.verifyTrue(issorted(d((73:80) + 1)));
            tc.verifyTrue(d(76 + 1) > 1 && d(76 + 1) <= 4);      % each step is rounded up to a km
            tc.verifyEqual(d(181:300), repmat(10, 120, 1));
        end

        function never_past_its_own_line(tc)
            % A direction's own points start at 30 km and don't exceed there, while its
            % neighbors reach 60: it's filled to 30, where the simulation takes over
            [a, r] = ndgrid(0:359, 1:80);
            use = ~(a == 90 & r < 30);
            a = a(use);
            r = r(use);
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg(r - 1e-6), a + 0.5);  % between degrees: each point counts for two
            [la2, lo2] = reckon(tc.Rx(1), tc.Rx(2), km2deg((30:80).' - 1e-6), 90);
            m = 60 - r;
            side = a == 89 | a == 90;                            % the points that count for 90 degrees
            la(side) = [];
            lo(side) = [];
            m(side) = [];
            z = p2_radial_zones_rev1(tc.Rx, [la lo; la2 lo2], [m; -ones(51, 1)], 0, 1);
            d = tc.lengths(z.polygon{1});
            tc.verifyEqual(d(91), 30);
            tc.verifyEqual(d([89 93]), [60; 60]);
        end

        function cut_grid_is_not_filled(tc)
            % No points from 100 to 140 degrees (water), and points only from 70 km from
            % 200 to 220: past 57.3 km thinning is over at 1 km spacing, so neither is filled
            [bs, az, r] = tc.thinned(1, 90, 0);
            use = ~(az >= 100 & az <= 140) & ~(az >= 200 & az <= 220 & r < 70);
            z = p2_radial_zones_rev1(tc.Rx, bs(use, :), 40 - r(use), 0, 1);
            d = tc.lengths(z.polygon{1});
            tc.verifyEqual(d(103:139), ones(37, 1));
            tc.verifyEqual(d(203:219), ones(17, 1));
            tc.verifyEqual(d([50 170 300]), [40; 40; 40]);
        end

        function matches_a_plain_walk(tc)
            % Random zones against the rule written one direction at a time
            [bs, az, r] = tc.thinned(1, 80, 3);
            s = RandStream("mrg32k3a", Seed=8);
            for t = 1:5
                edge = 1 + 70*rand(s, 360, 1);
                m = edge(az + 1) - r;
                z = p2_radial_zones_rev1(tc.Rx, bs, m, 0, 1);
                a = [az; az + 1];                                % a point just past a degree counts for the next one too
                a(a == 360) = 0;
                dd = [r; r];
                mm = [m; m];
                own = ones(360, 1);
                first = Inf(360, 1);
                for k = 1:360
                    i = a == k - 1;
                    first(k) = min(dd(i));
                    own(k) = max([1; dd(i & mm >= 0)]);
                end
                v = own;
                for f = unique(first).'
                    if f == min(first) || f > 58.3
                        continue
                    end
                    w = v;
                    for k = find(first == f).'
                        right = 1;
                        while first(mod(k - 1 + right, 360) + 1) >= f, right = right + 1; end
                        left = 1;
                        while first(mod(k - 1 - left, 360) + 1) >= f, left = left + 1; end
                        x = (v(mod(k - 1 + right, 360) + 1)^left * v(mod(k - 1 - left, 360) + 1)^right)^(1/(left + right));
                        w(k) = max(own(k), min(f, ceil(x - 1e-6)));
                    end
                    v = w;
                end
                tc.verifyEqual(tc.lengths(z.polygon{1}), v);
                tc.verifyEqual(z.filled, nnz(v > own));
            end
        end
    end
end
