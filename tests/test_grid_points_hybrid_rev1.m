classdef test_grid_points_hybrid_rev1 < matlab.unittest.TestCase
    %TEST_GRID_POINTS_HYBRID_REV1 End-to-end tests for grid_points_hybrid_rev1 on a synthetic site.
    %   A keyhole of 60 km everywhere and 300 km within 2 degrees of the
    %   anchor, around a point in Kansas. The steps have their own tests
    %   (test_hybrid_*_rev1). Run with: runtests('test_grid_points_hybrid_rev1')

    properties (Constant)
        Lat0 = 38.5
        Lon0 = -98.5
        Anchor = 42.5
    end

    properties
        Keyhole
        Buffer
        Ell
        Clip
    end

    properties (TestParameter)
        anchor = struct('north', 0, 'just_east', 0.04, 'south_west', 179.9, 'near_360', 359.96)
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            for p = ["data", "lib", "src"]
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, p)));
            end
            tc.Ell = wgs84Ellipsoid("km");
            tc.Clip = load("ds_poly_us_cont_50km.mat").ds_poly_us_cont_50km;
            [tc.Keyhole, tc.Buffer] = tc.make_keyhole(tc.Anchor);
        end
    end

    methods
        function [kh, buf] = make_keyhole(tc, anchor)
            kaz = (0:0.1:359.9).';
            off = abs(mod(kaz - anchor + 180, 360) - 180);
            reach = 60 + 240*(off <= 2);
            kh = [kaz, zeros(size(kaz)), reach];
            [bl, bo] = reckon(tc.Lat0, tc.Lon0, reach, kaz, tc.Ell);
            buf = [bl, bo; bl(1), bo(1)];
        end

        function [g, isr] = run_grid(tc, varargin)
            [g, isr] = grid_points_hybrid_rev1(1, tc.Keyhole, [tc.Lat0 tc.Lon0 30], 10, tc.Buffer, 25, ...
                "anchor_azimuth_deg", tc.Anchor, "layout", "hybrid", varargin{:});
        end

        function [az, d] = polar(tc, g)
            az = azimuth(tc.Lat0, tc.Lon0, g(:, 1), g(:, 2), tc.Ell);
            d = distance(tc.Lat0, tc.Lon0, g(:, 1), g(:, 2), tc.Ell);
        end
    end

    methods (Test)
        function boresight_radial_complete(tc, anchor)
            [kh, buf] = tc.make_keyhole(anchor);
            [g, ~] = grid_points_hybrid_rev1(1, kh, [tc.Lat0 tc.Lon0 30], 10, buf, 25, anchor_azimuth_deg=anchor);
            % Either set: a radial point on a buffer vertex is kept as the square edge point
            [az, d] = tc.polar(g);
            on = abs(mod(az - anchor + 180, 360) - 180) < 1e-6 & mod(d + 1e-6, 10) < 2e-6;
            tc.verifyEqual(sort(d(on)), (10:10:300).', AbsTol=1e-6);   % reach 300 km on boresight
        end

        function boresight_reach_with_sphere_buffer(tc, anchor)
            % Part 0 builds the buffer on a sphere (track1, km2deg); the
            % radials are WGS84. Reach 300 km on boresight, 10 km steps:
            % expected 30 points, 10 to 300 km, the last one included.
            kaz = (0:0.1:359.9).';
            reach = 60 + 240*(abs(mod(kaz - anchor + 180, 360) - 180) <= 2);
            [bl, bo] = reckon(tc.Lat0, tc.Lon0, km2deg(reach), kaz);   % sphere, degrees
            buf = [bl, bo; bl(1), bo(1)];
            kh = [kaz, zeros(size(kaz)), reach];
            [g, ~] = grid_points_hybrid_rev1(1, kh, [tc.Lat0 tc.Lon0], 10, buf, 25, anchor_azimuth_deg=anchor);
            [az, d] = tc.polar(g);
            on = abs(mod(az - anchor + 180, 360) - 180) < 1e-6;
            tc.verifyEqual(sort(d(on)), (10:10:300).', AbsTol=1e-6);
        end

        function fine_sector_wider_than_thinning_sector(tc)
            % Fine radials every 0.1 deg to +-5, thinning sector 3: the fine
            % radial 4.5 deg off boresight has reach 60 km (outside +-2), so
            % expected 6 points (10 to 60 km), none thinned away
            [g, isr] = tc.run_grid(layout="radial", fine_halfwidth_deg=5, fine_step_deg=0.1, sector_halfwidth_deg=3);
            [az, d] = tc.polar(g(isr, :));
            on = abs(mod(az - (tc.Anchor + 4.5) + 180, 360) - 180) < 1e-6;
            tc.verifyEqual(sort(d(on)), (10:10:60).', AbsTol=1e-6);
        end

        function inside_simulation_area_and_clip(tc)
            [g, ~] = tc.run_grid();
            sim = hybrid_sim_area_rev1(1, tc.Buffer, tc.Clip);
            tol = km2deg(0.006 * 300);   % edge_tol_frac times the largest reach
            tc.verifyTrue(all(isinterior(polybuffer(sim, tol), g(:, 2), g(:, 1))), "within the edge tolerance of the area");
            tc.verifyTrue(all(isinterior(tc.Clip, g(:, 2), g(:, 1))));
        end

        function radials_beyond_area_dropped(tc)
            % Reach far past the buffer: no radial point may leave the buffer.
            kh = tc.Keyhole; kh(:, 3) = kh(:, 3) * 2;
            [g, isr] = grid_points_hybrid_rev1(1, kh, [tc.Lat0 tc.Lon0], 10, tc.Buffer, 25, anchor_azimuth_deg=tc.Anchor);
            sim = hybrid_sim_area_rev1(1, tc.Buffer, tc.Clip);
            tol = km2deg(0.006 * 600);   % largest reach is now 600 km
            tc.verifyTrue(all(isinterior(polybuffer(sim, tol), g(isr, 2), g(isr, 1))));
            [~, d] = tc.polar(g(isr, :));
            tc.verifyLessThanOrEqual(max(d), 300 + 1e-6);
        end

        function clip_removes_points(tc)
            clip = polyshape([-110 tc.Lon0 tc.Lon0 -110], [30 30 45 45]);
            [g, isr] = tc.run_grid(clip_poly=clip);
            tc.verifyTrue(all(g(:, 2) <= tc.Lon0 + 1e-9));
            tc.verifyGreaterThan(nnz(isr), 0);
            tc.verifyGreaterThan(nnz(~isr), 0);
        end

        function clip_in_pieces_drops_radials_in_the_gap(tc)
            % Clip = two boxes with a 0.4 degree gap around the center
            % longitude; the simulation area is their convex hull, which
            % spans the gap. No point (square or radial) may be in the gap.
            west = polyshape([-110 tc.Lon0-0.2 tc.Lon0-0.2 -110], [30 30 45 45]);
            east = polyshape([tc.Lon0+0.2 -85 -85 tc.Lon0+0.2], [30 30 45 45]);
            clip = union(west, east);
            [g, isr] = tc.run_grid(clip_poly=clip);
            in_gap = abs(g(:, 2) - tc.Lon0) < 0.2 - 1e-9;
            tc.verifyEqual(nnz(in_gap & isr), 0);    % expected 0 radial points in the gap
            tc.verifyEqual(nnz(in_gap & ~isr), 0);   % and 0 square points
            tc.verifyGreaterThan(nnz(isr), 0);
        end

        function square_set_is_the_square_grid(tc)
            [g, isr] = tc.run_grid();
            [~, bb] = hybrid_sim_area_rev1(1, tc.Buffer, tc.Clip);
            sq = hybrid_square_points_rev1(1, bb, 10, tc.Clip);
            tc.verifyEqual(g(~isr, 1:2), sq);
            tc.verifyEqual(unique(g(:, 3)), 25);
        end

        function thinning_reduces_points(tc)
            [~, isr_thin] = tc.run_grid(layout="radial");
            [g_all, isr_all] = tc.run_grid(layout="radial", thin=false);
            tc.verifyLessThan(nnz(isr_thin), nnz(isr_all));
            % Without thinning, points along any radial are grid_spacing apart
            [az, d] = tc.polar(g_all(isr_all, :));
            k = round(mod(az - tc.Anchor, 360));
            for r = [1 90 200]
                dr = sort(d(k == r));
                tc.verifyEqual(diff(dr), repmat(10, numel(dr) - 1, 1), AbsTol=1e-6);
            end
        end

        function no_duplicates_and_min_distance(tc)
            [g, isr] = tc.run_grid();
            tc.verifyEqual(size(uniquetol(g(:, 1:2), 1e-5, ByRows=true, DataScale=1), 1), size(g, 1));
            [~, d] = tc.polar(g(isr, :));
            tc.verifyGreaterThanOrEqual(min(d), 1 - 1e-9);
        end

        function fine_sector(tc)
            [g0, isr0] = tc.run_grid();
            [g1, isr1] = tc.run_grid(fine_halfwidth_deg=1, fine_step_deg=0.1);
            az1 = tc.polar(g1(isr1, :));
            off = mod(az1 - tc.Anchor + 180, 360) - 180;
            got = unique(round(off(abs(off) <= 1 + 1e-6), 6));
            tc.verifyEqual(got, round((-1:0.1:1).', 6));
            tc.verifyGreaterThan(nnz(isr1), nnz(isr0));
            tc.verifyEqual(nnz(~isr1), nnz(~isr0), "the square grid doesn't change");
            tc.verifySize(g0, [size(g0, 1), 3]);
        end

        function two_protection_points(tc)
            [g, isr] = grid_points_hybrid_rev1(1, tc.Keyhole, [tc.Lat0 tc.Lon0; tc.Lat0 + 0.1, tc.Lon0], 10, ...
                tc.Buffer, 25, anchor_azimuth_deg=tc.Anchor, radial_step_deg=90, thin=false, layout="radial");
            [~, d] = tc.polar(g(isr, :));
            tc.verifyTrue(any(abs(d - 10) < 1e-6), "radial from the first point");
            d2 = distance(tc.Lat0 + 0.1, tc.Lon0, g(isr, 1), g(isr, 2), tc.Ell);
            tc.verifyTrue(any(abs(d2 - 10) < 1e-6), "radial from the second point");
        end

        function auto_one_point_is_radial(tc)
            % One protection point: radials only, so every row is radial
            [g, isr] = grid_points_hybrid_rev1(1, tc.Keyhole, [tc.Lat0 tc.Lon0], 10, tc.Buffer, 25, ...
                anchor_azimuth_deg=tc.Anchor);
            tc.verifyTrue(all(isr));
            [g_r, ~] = tc.run_grid(layout="radial");
            tc.verifyEqual(g, g_r);
        end

        function auto_many_points_is_square(tc)
            % Two protection points: exactly the square grid, no radials
            [g, isr] = grid_points_hybrid_rev1(1, tc.Keyhole, [tc.Lat0 tc.Lon0; tc.Lat0 + 0.1, tc.Lon0], 10, ...
                tc.Buffer, 25, anchor_azimuth_deg=tc.Anchor);
            tc.verifyFalse(any(isr));
            [~, bb] = hybrid_sim_area_rev1(1, tc.Buffer, tc.Clip);
            tc.verifyEqual(g(:, 1:2), hybrid_square_points_rev1(1, bb, 10, tc.Clip));
        end

        function hybrid_overlap_rule(tc)
            % grid 10 km, so overlap s/4 = 2.5 km: no radial point outside the
            % +-3 deg sector within 2.5 km of a square point; sector ones stay
            [g, isr] = tc.run_grid();
            [g0, isr0] = tc.run_grid(overlap_km=0);
            ell = tc.Ell;
            near = @(P, Q) local_near(P, Q, ell);
            off = @(P) abs(mod(azimuth(tc.Lat0, tc.Lon0, P(:, 1), P(:, 2), ell) - tc.Anchor + 180, 360) - 180);
            r = g(isr, 1:2); sq = g(~isr, 1:2);
            tc.verifyGreaterThanOrEqual(min(near(r(off(r) > 3 + 1e-6, :), sq)), 2.5 - 0.01);
            r0 = g0(isr0, 1:2);
            sec0 = r0(off(r0) <= 3 + 1e-9, :);
            tc.verifyEqual(sortrows(r(off(r) <= 3 + 1e-9, :)), sortrows(sec0), "sector radials unchanged");
            tc.verifyLessThan(nnz(isr), nnz(isr0), "some off-sector radials dropped");
        end

        function square_layout_has_no_radials(tc)
            [g, isr] = tc.run_grid(layout="square");
            tc.verifyFalse(any(isr));
            [g_h, isr_h] = tc.run_grid();
            tc.verifyEqual(g, g_h(~isr_h, :));
        end

        function area_smaller_than_one_step(tc)
            % Simulation area 1.2 km everywhere, 10 km step (a real 10 km run
            % stopped on this with MATLAB:polyshape:queryPoint2). Edge points:
            % the anchor sector (+-3 deg at 1 deg) plus anchor-aligned radials.
            kaz = (0:0.1:359.9).';
            kh = [kaz, zeros(size(kaz)), repmat(1.2, size(kaz))];
            [bl, bo] = reckon(tc.Lat0, tc.Lon0, 1.2, kaz, tc.Ell);
            buf = [bl, bo; bl(1), bo(1)];
            [g, isr] = grid_points_hybrid_rev1(1, kh, [tc.Lat0 tc.Lon0 30], 10, buf, 25, ...
                anchor_azimuth_deg=tc.Anchor, layout="radial");
            tc.verifyNotEmpty(g);
            tc.verifyTrue(all(isr));
            [az, d] = tc.polar(g);
            tc.verifyEqual(d, repmat(1.2, size(d)), AbsTol=1e-3);
            tc.verifyTrue(any(abs(mod(az - tc.Anchor + 180, 360) - 180) < 1e-6), "anchor radial present");
        end

        function step_points_all_outside_area(tc)
            % Reach 6 km everywhere and 11 km on the anchor radial, but the
            % simulation area is the 6 km circle: the only step point (10 km
            % on the anchor) lies outside it (a real 10 km run stopped on this).
            % Edge points at each radial's reach are used instead.
            kaz = (0:0.1:359.9).';
            reach = 6 + 5*(abs(mod(kaz - tc.Anchor + 180, 360) - 180) < 0.05);
            kh = [kaz, zeros(size(kaz)), reach];
            [bl, bo] = reckon(tc.Lat0, tc.Lon0, 6, kaz, tc.Ell);
            buf = [bl, bo; bl(1), bo(1)];
            [g, isr] = grid_points_hybrid_rev1(1, kh, [tc.Lat0 tc.Lon0 30], 10, buf, 25, ...
                anchor_azimuth_deg=tc.Anchor, layout="radial");
            tc.verifyNotEmpty(g);
            tc.verifyTrue(all(isr));
            [~, d] = tc.polar(g);
            tc.verifyLessThanOrEqual(max(d), 6 * 1.006 + 1e-6, "every point is inside the area");
        end

        function sliver_area_uses_its_own_edge(tc)
            % Reach 0.05 km everywhere except a 0.3 deg spike to 6 km at
            % anchor + 40 deg (a real 10 km run stopped on this): the radials
            % miss the sliver, so the area's own edge vertices (>= 1 km out,
            % farthest per radial direction) are the grid points.
            kaz = (0:0.1:359.9).';
            spike = abs(mod(kaz - (tc.Anchor + 40) + 180, 360) - 180) <= 0.15;
            reach = 0.05 + 5.95*spike;
            kh = [kaz, zeros(size(kaz)), reach];
            [bl, bo] = reckon(tc.Lat0, tc.Lon0, reach, kaz, tc.Ell);
            buf = [bl, bo; bl(1), bo(1)];
            [g, isr] = grid_points_hybrid_rev1(1, kh, [tc.Lat0 tc.Lon0 30], 10, buf, 25, ...
                anchor_azimuth_deg=tc.Anchor, layout="radial");
            tc.verifyNotEmpty(g);
            tc.verifyTrue(all(isr));
            [az, d] = tc.polar(g);
            tc.verifyGreaterThanOrEqual(min(d), 1 - 1e-6);
            tc.verifyLessThanOrEqual(max(d), 6 + 1e-6);
            tc.verifyLessThanOrEqual(max(abs(mod(az - (tc.Anchor + 40) + 180, 360) - 180)), 0.2, "points on the spike");
        end

        function area_inside_min_distance(tc)
            % Simulation area 0.6 km everywhere, inside min_dist_km (1 km, ITM's
            % lower limit): no grid point; part 2 gives the 1 km circle (Nick,
            % 2026-12-21). An empty grid for any other reason still errors.
            kaz = (0:0.1:359.9).';
            kh = [kaz, zeros(size(kaz)), repmat(0.6, size(kaz))];
            [bl, bo] = reckon(tc.Lat0, tc.Lon0, 0.6, kaz, tc.Ell);
            buf = [bl, bo; bl(1), bo(1)];
            [g, isr] = grid_points_hybrid_rev1(1, kh, [tc.Lat0 tc.Lon0 30], 10, buf, 25, ...
                anchor_azimuth_deg=tc.Anchor, layout="radial");
            tc.verifySize(g, [0 3]);
            tc.verifySize(isr, [0 1]);
        end

        function errors(tc)
            tc.verifyError(@() tc.run_grid(layout="spiral"), "MATLAB:validators:mustBeMember");
            tc.verifyError(@() grid_points_hybrid_rev1(1, tc.Keyhole(:, 1:2), [tc.Lat0 tc.Lon0], 10, tc.Buffer, 25), ...
                "single_entry:HybridGrid");
            tc.verifyError(@() grid_points_hybrid_rev1(1, tc.Keyhole, [tc.Lat0 tc.Lon0], 10, ...
                repmat([tc.Lat0 tc.Lon0], 3, 1), 25), "single_entry:HybridGrid");
            tc.verifyError(@() grid_points_hybrid_rev1(1, tc.Keyhole, [tc.Lat0 tc.Lon0], 0, tc.Buffer, 25), ...
                "MATLAB:validators:mustBePositive");
            tc.verifyError(@() grid_points_hybrid_rev1(1, tc.Keyhole, tc.Lat0, 10, tc.Buffer, 25), ...
                "single_entry:HybridGrid");
        end
    end
end

function d = local_near(P, Q, ell)
% Geodesic distance (km) from each row of P to the nearest row of Q (all pairs).
[i, j] = ndgrid(1:size(P, 1), 1:size(Q, 1));
d = min(reshape(distance(P(i, 1), P(i, 2), Q(j, 1), Q(j, 2), ell), size(i)), [], 2);
end
