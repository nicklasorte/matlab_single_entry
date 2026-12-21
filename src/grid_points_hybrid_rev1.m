function [grid_points, is_radial] = grid_points_hybrid_rev1(app, wider_keyhole, base_protection_pts, grid_spacing, base_buffer, tx_height_m, opts)
%GRID_POINTS_HYBRID_REV1 Base station points: square grid, thinned radials, or both, inside the simulation area.
%   [grid_points, is_radial] = GRID_POINTS_HYBRID_REV1(app, wider_keyhole,
%       base_protection_pts, grid_spacing, base_buffer, tx_height_m)
%   returns the base station points for one location, inside the
%   simulation area, from one or both of two sets:
%     1. The square grid that part0_grid_pts_azi_pathloss_folders_rev10_custant
%        lays now (wrapper_grid_points_rev2_outside_USA, without its file
%        cache), from hybrid_square_points_rev1.
%     2. Radials from each protection point, every opts.radial_step_deg
%        starting at opts.anchor_azimuth_deg (the antenna boresight), points
%        grid_spacing apart out to each azimuth's reach (wider_keyhole
%        column 3), thinned near the center so kept radials are evenly
%        spaced and at least grid_spacing apart, with every point kept
%        within opts.sector_halfwidth_deg of boresight
%        (hybrid_radial_points_rev1, hybrid_thin_radials_rev1).
%   opts.layout picks the sets:
%     "auto"    (default) "radial" for one protection point (a narrow main
%               beam needs points on boresight), "square" for more than one
%     "radial"  radials only
%     "square"  the square grid only
%     "hybrid"  both; a radial point outside the boresight sector within
%               opts.overlap_km of a square point is dropped
%   The simulation area is base_buffer clipped to opts.clip_poly (CONUS plus
%   50 km), as hybrid_sim_area_rev1 builds it. Radial points outside it by
%   more than opts.edge_tol_frac of the largest reach (part 0 builds the
%   buffer on a sphere, the radials are WGS84; this keeps each radial's
%   last point), or outside opts.clip_poly, are dropped, not moved. When no
%   point is inside opts.clip_poly (square-grid
%   points, or radial points for "radial"), the clip is skipped, as the
%   wrapper does. Repeated points are dropped (hybrid_square_points_rev1,
%   hybrid_merge_points_rev1).
%
%   Steps, one function each, each with its own test:
%     hybrid_sim_area_rev1         simulation area polygon
%     hybrid_square_points_rev1    square grid (hybrid_square_lattice_rev1,
%                                  a vectorized grid_points_app)
%     hybrid_radial_azimuths_rev1  radial azimuths, anchored on boresight
%     hybrid_radial_reach_rev1     reach of each radial from wider_keyhole
%     hybrid_radial_points_rev1    radial points (with hybrid_thin_radials_rev1)
%     hybrid_crop_poly_rev1        clip polygon cropped near the points (speed)
%     hybrid_merge_points_rev1     square grid plus new radial points
%
%   Inputs
%     wider_keyhole        part 0's table: column 1 azimuth (degrees), column 3
%                          reach (km, area-mode distance times sim_scale_factor)
%     base_protection_pts  [lat, lon, ...] of each protection point (degrees)
%     grid_spacing         spacing of the square grid and along radials (km)
%     base_buffer          [lat, lon] of the simulation buffer
%     tx_height_m          base station height (m), column 3 of grid_points
%
%   Name-value options
%     anchor_azimuth_deg    0; part 0 passes gs_azimuth (clockwise from north)
%     radial_step_deg       1 (must divide 360)
%     thin                  true; false keeps every radial point
%     sector_halfwidth_deg  3; every radial point within this angle of the
%                           anchor is kept
%     fine_halfwidth_deg    0 (off); extra radials every fine_step_deg within
%                           this angle of the anchor
%     fine_step_deg         0.1
%     min_dist_km           1 (ITM is valid from 1 km)
%     dedup_deg             1e-5 (about 1 m)
%     clip_poly             polyshape (x = longitude, y = latitude); default
%                           ds_poly_us_cont_50km from data/
%     layout                "auto" (see above), "radial", "square", "hybrid"
%     overlap_km            grid_spacing/4 ("hybrid" only); 0 keeps every
%                           radial point that doesn't repeat a square point
%     edge_tol_frac         0.006; radial points this fraction of the largest
%                           reach outside the simulation area are kept
%   Fine-sector radials are kept whole (not thinned) even where
%   fine_halfwidth_deg is wider than sector_halfwidth_deg.
%
%   Outputs
%     grid_points  N-by-3 [lat, lon, tx_height_m], square-grid points first
%     is_radial    N-by-1 logical, true for points from the radials
%
%   Errors: single_entry:HybridGrid.
%
%   Built-ins: isinterior, polybuffer, km2deg, load. Steps above.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    wider_keyhole (:, :) double
    base_protection_pts (:, :) double
    grid_spacing (1, 1) double {mustBePositive, mustBeFinite}
    base_buffer (:, 2) double
    tx_height_m (1, 1) double {mustBeFinite}
    opts.anchor_azimuth_deg (1, 1) double {mustBeFinite} = 0
    opts.radial_step_deg (1, 1) double {mustBePositive, mustBeFinite} = 1
    opts.thin (1, 1) logical = true
    opts.sector_halfwidth_deg (1, 1) double {mustBeNonnegative, mustBeFinite} = 3
    opts.fine_halfwidth_deg (1, 1) double {mustBeNonnegative, mustBeFinite} = 0
    opts.fine_step_deg (1, 1) double {mustBePositive, mustBeFinite} = 0.1
    opts.min_dist_km (1, 1) double {mustBeNonnegative, mustBeFinite} = 1
    opts.dedup_deg (1, 1) double {mustBePositive} = 1e-5
    opts.clip_poly = []
    opts.layout (1, 1) string {mustBeMember(opts.layout, ["auto", "radial", "square", "hybrid"])} = "auto"
    opts.overlap_km double {mustBeScalarOrEmpty, mustBeNonnegative, mustBeFinite} = []
    opts.edge_tol_frac (1, 1) double {mustBeNonnegative, mustBeFinite} = 0.006
end

if size(base_protection_pts, 2) < 2 || isempty(base_protection_pts)
    error("single_entry:HybridGrid", "base_protection_pts needs latitude and longitude columns.");
end
layout = opts.layout;
if layout == "auto"
    if size(base_protection_pts, 1) == 1
        layout = "radial";
    else
        layout = "square";
    end
end
overlap_km = opts.overlap_km;
if isempty(overlap_km)
    overlap_km = grid_spacing / 4;
end
clip = opts.clip_poly;
if isempty(clip)
    clip = load("ds_poly_us_cont_50km.mat", "ds_poly_us_cont_50km").ds_poly_us_cont_50km;
end

[sim_poly, border_bound] = hybrid_sim_area_rev1(app, base_buffer, clip);
square = zeros(0, 2);
use_clip = false;
if layout ~= "radial"
    [square, use_clip] = hybrid_square_points_rev1(app, border_bound, grid_spacing, clip, opts.dedup_deg);
end
if layout == "square"
    [grid_points, is_radial] = hybrid_merge_points_rev1(square, zeros(0, 2), tx_height_m, opts.dedup_deg);
    return
end

az = hybrid_radial_azimuths_rev1(opts.anchor_azimuth_deg, opts.radial_step_deg, ...
    opts.fine_halfwidth_deg, opts.fine_step_deg);
reach = hybrid_radial_reach_rev1(wider_keyhole, az);
% Every fine-sector radial is kept whole, even past sector_halfwidth_deg
keep_deg = max(opts.sector_halfwidth_deg, opts.fine_halfwidth_deg);
% A radial's last point sits on the buffer's edge, but part 0 builds the
% buffer on a sphere (track1, km2deg) and the radials are WGS84: up to about
% 0.6% apart in distance. Keep points within edge_tol_frac of the largest
% reach of the area (the clip below stays exact).
tol_deg = max(opts.dedup_deg, km2deg(opts.edge_tol_frac * max([reach(:); 0])));
square_clip = use_clip;
for edge_only = [false, true]
    % Second pass, radial layout only: when no step point lies in the area,
    % one point at each radial's reach instead (Nick, 2026-12-21: edge point)
    [radial, radial_az] = hybrid_radial_points_rev1(app, base_protection_pts, az, reach, grid_spacing, opts.min_dist_km, ...
        thin=opts.thin, anchor_deg=opts.anchor_azimuth_deg, step_deg=opts.radial_step_deg, ...
        sector_halfwidth_deg=keep_deg, edge_only=edge_only);
    inside = hybrid_inside_area_rev1(sim_poly, tol_deg, radial(:, 1), radial(:, 2));
    if any(inside)
        in_clip = isinterior(hybrid_crop_poly_rev1(clip, radial(inside, 1), radial(inside, 2)), ...
            radial(inside, 2), radial(inside, 1));
    else
        in_clip = false(0, 1);              % isinterior errors on no query points
    end
    use_clip = square_clip;
    if layout == "radial"
        use_clip = any(in_clip);            % the wrapper's rule, applied to the radials
    end
    if use_clip
        inside(inside) = in_clip;
    end
    if any(inside) || layout ~= "radial"
        break
    end
end
if layout == "radial" && ~any(inside)
    % Last pass: the radials miss the area (a thin sliver between them).
    % The area's own edge: the simulation area's vertices at least
    % min_dist_km out, the farthest one per radial direction, not thinned
    % (Nick, 2026-12-21: edge point).
    [radial, radial_az] = area_edge_points(base_buffer, base_protection_pts, opts);
    inside = true(size(radial, 1), 1);
    if any(inside)
        in_clip = isinterior(hybrid_crop_poly_rev1(clip, radial(:, 1), radial(:, 2)), radial(:, 2), radial(:, 1));
        if any(in_clip)
            inside = in_clip;
        end
    end
end
radial = radial(inside, :);
off = abs(mod(radial_az(inside) - opts.anchor_azimuth_deg + 180, 360) - 180);
in_sector = off <= keep_deg + 1e-9;

if layout == "radial"
    if isempty(radial) && max([reach(:); 0]) < opts.min_dist_km
        % The whole area lies inside min_dist_km (ITM's 1 km lower limit): no
        % grid point; part 2 then keeps nothing and step 5 draws the 1 km
        % circle (Nick, 2026-12-21)
        grid_points = zeros(0, 3);
        is_radial = false(0, 1);
        return
    elseif isempty(radial)
        error("single_entry:HybridGrid", ...
            "No radial grid point lies in the simulation area (largest reach %.2f km, min_dist_km %.2f).", ...
            max([reach(:); 0]), opts.min_dist_km);
    end
    [grid_points, is_radial] = hybrid_merge_points_rev1(zeros(0, 2), radial, tx_height_m, opts.dedup_deg);
else
    [grid_points, is_radial] = hybrid_merge_points_rev1(square, radial, tx_height_m, opts.dedup_deg, ...
        overlap_km, in_sector);
end
end

% ------------------------------------------------------------------------
function [pts, az_pts] = area_edge_points(base_buffer, base_protection_pts, opts)
% Simulation-area vertices at least min_dist_km from the first protection
% point, the farthest per radial direction (radial_step_deg bins from the
% anchor). Built-ins considered: polybuffer/intersect (no single edge point
% per direction), track1 (the vertices are already on the edge).
ell = wgs84Ellipsoid("km");
v = base_buffer(all(isfinite(base_buffer(:, 1:2)), 2), 1:2);
d = distance(base_protection_pts(1, 1), base_protection_pts(1, 2), v(:, 1), v(:, 2), ell);
a = azimuth(base_protection_pts(1, 1), base_protection_pts(1, 2), v(:, 1), v(:, 2), ell);
far = d >= opts.min_dist_km;
v = v(far, :); d = d(far); a = a(far);
if isempty(v)
    pts = zeros(0, 2);
    az_pts = zeros(0, 1);
    return
end
n_bin = round(360 / opts.radial_step_deg);
bin = mod(round(mod(a - opts.anchor_azimuth_deg, 360) / opts.radial_step_deg), n_bin) + 1;
[~, order] = sortrows([bin, -d]);                 % farthest first within each bin
[~, first] = unique(bin(order), "stable");
pick = order(first);
pts = v(pick, :);
az_pts = mod(opts.anchor_azimuth_deg + (bin(pick) - 1) * opts.radial_step_deg, 360);
end

