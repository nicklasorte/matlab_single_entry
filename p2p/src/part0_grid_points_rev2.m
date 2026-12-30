function [grid_points, layout] = part0_grid_points_rev2(app, data_label1, wider_keyhole, base_protection_pts, grid_spacing, base_buffer, base_polygon, tx_height_m, gs_azimuth, opts)
%PART0_GRID_POINTS_REV2 Base station points for part 0: radials for one receive point, square grid for more.
%   Rev2: the same as rev1, but the square grid comes from
%   wrapper_grid_points_rev3_outside_USA (vectorized, same points, bounded
%   retries) instead of rev2. The radial layout is unchanged.
%   [grid_points, layout] = PART0_GRID_POINTS_REV2(app, data_label1,
%       wider_keyhole, base_protection_pts, grid_spacing, base_buffer,
%       base_polygon, tx_height_m, gs_azimuth)
%   returns the base station points for one location in the Rev folder.
%   The choice depends only on the number of receive points (rows of
%   base_protection_pts):
%     1 point    layout "radial": radials from the receiver every 1 degree,
%                anchored on the antenna boresight gs_azimuth, points
%                grid_spacing apart out to each azimuth's reach
%                (grid_points_hybrid_rev1 in matlab_single_entry, with its
%                defaults). A narrow P2P main beam falls between square-grid
%                points, so one radial runs exactly along it.
%     2 or more  layout "square": the square grid that part 0 rev10 lays,
%                from wrapper_grid_points_rev2_outside_USA, unchanged
%                (including its grid_points file cache in the current
%                folder).
%
%   Inputs
%     data_label1          location label; names the square grid's cache file
%     wider_keyhole        part 0's table: column 1 azimuth (degrees),
%                          column 3 reach (km)
%     base_protection_pts  [lat, lon, ...] of each receive point (degrees)
%     grid_spacing         point spacing (km)
%     base_buffer          [lat, lon] of the simulation buffer
%     base_polygon         the location's polygon (square grid only)
%     tx_height_m          base station height (m), column 3 of grid_points
%     gs_azimuth           antenna boresight, degrees clockwise from north
%                          (WGS84). Needed for one receive point; ignored
%                          otherwise. Default [].
%
%   Name-value option
%     main_beam_halfwidth_deg  radial layout only: every point within this
%                          angle of gs_azimuth is kept, however close the
%                          radials are there. Default 3, for a narrow
%                          point-to-point main beam; 0 thins that sector
%                          like every other direction (radio astronomy).
%     min_dist_km          radial layout only: distance from the receiver to the
%                          closest point (km). Default 1, ITM's lower limit.
%                          Part 1 uses free-space loss for closer points.
%
%   Outputs
%     grid_points  N-by-3 [lat, lon, tx_height_m]
%     layout       "radial" or "square"
%
%   Antimeridian (red team RT-05, 2026-12-21): when the buffer runs past
%   180 or below -180 degrees longitude (base_buffer_azi_multi_rev5 keeps
%   it continuous there), both layouts work in longitudes relative to the
%   first receive point, and the grid points come back in -180..180. Only
%   sites near 180 degrees (the western Aleutians) take that path; the
%   lower-48 clip is outside them in either frame.
%
%   Errors: p2p:Part0Grid (no receive points, missing or non-finite
%   gs_azimuth for one point, or no grid points).
%
%   Built-ins: none beyond size and mod; the grids come from the two
%   functions above.

arguments
    app
    data_label1
    wider_keyhole (:, :) double
    base_protection_pts (:, :) double
    grid_spacing (1, 1) double {mustBePositive, mustBeFinite}
    base_buffer (:, 2) double
    base_polygon
    tx_height_m (1, 1) double {mustBeFinite}
    gs_azimuth double = []
    opts.main_beam_halfwidth_deg (1, 1) double {mustBeInRange(opts.main_beam_halfwidth_deg, 0, 180)} = 3
    opts.min_dist_km (1, 1) double {mustBePositive, mustBeLessThanOrEqual(opts.min_dist_km, 1)} = 1    % closest radial point
end

num_rx = size(base_protection_pts, 1);
if num_rx == 0 || size(base_protection_pts, 2) < 2
    error("p2p:Part0Grid", "base_protection_pts needs at least one row of latitude and longitude.");
end

lon0 = 0;
if any(abs(base_buffer(:, 2)) > 180)             % RT-05: a buffer across the antimeridian
    lon0 = base_protection_pts(1, 2);
    base_buffer(:, 2) = base_buffer(:, 2) - lon0;
    base_protection_pts(:, 2) = wrapTo180(base_protection_pts(:, 2) - lon0);
    if isnumeric(base_polygon) && size(base_polygon, 2) >= 2
        base_polygon(:, 2) = wrapTo180(base_polygon(:, 2) - lon0);
    end
end

if num_rx == 1
    if ~(isscalar(gs_azimuth) && isfinite(gs_azimuth))
        error("p2p:Part0Grid", "One receive point needs a finite scalar gs_azimuth to anchor the radials.");
    end
    layout = "radial";
    grid_points = grid_points_hybrid_rev1(app, wider_keyhole, base_protection_pts, grid_spacing, ...
        base_buffer, tx_height_m, anchor_azimuth_deg=mod(gs_azimuth, 360), layout="radial", ...
        sector_halfwidth_deg=opts.main_beam_halfwidth_deg, min_dist_km=opts.min_dist_km);
else
    layout = "square";
    buffer_km = ceil(max(wider_keyhole(:, 3)));
    grid_points = wrapper_grid_points_rev3_outside_USA(app, data_label1, buffer_km, grid_spacing, ...
        base_buffer, base_polygon, tx_height_m);
end

if isempty(grid_points) && layout == "radial"
    % grid_points_hybrid_rev1 returns no point only when the whole area lies
    % inside 1 km; part 1 skips it and step 5 draws the 1 km circle (Nick, 2026-12-21)
    p2p_trace_rev1(app, string(data_label1) + ": simulation area inside 1 km, no grid points");
    grid_points = zeros(0, 3);
elseif isempty(grid_points)
    error("p2p:Part0Grid", "No grid points for %s (layout %s).", string(data_label1), layout);
end
if lon0 ~= 0
    grid_points(:, 2) = wrapTo180(grid_points(:, 2) + lon0);   % back to -180..180
end
end
