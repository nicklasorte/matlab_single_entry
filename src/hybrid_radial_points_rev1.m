function [pts, az_rows, dist_km] = hybrid_radial_points_rev1(app, base_protection_pts, az, reach_km, grid_spacing, min_dist_km, opts)
%HYBRID_RADIAL_POINTS_REV1 Points along radials from each protection point, thinned near the center.
%   [pts, az_rows, dist_km] = HYBRID_RADIAL_POINTS_REV1(app,
%       base_protection_pts, az, reach_km, grid_spacing, min_dist_km)
%   returns [lat, lon] of the points grid_spacing, 2*grid_spacing, ... km
%   (geodesic, WGS84) from each protection point along each azimuth az(k),
%   up to reach_km(k) inclusive, skipping any closer than min_dist_km, and
%   then thinned with hybrid_thin_radials_rev1 (opts.thin, true by default).
%   az_rows and dist_km give each point's azimuth and distance from its
%   protection point. Rows are ordered by protection point, then azimuth,
%   then distance.
%
%   When no step fits on any radial (the area is smaller than one grid
%   step), each radial that reaches min_dist_km gets one point at its
%   reach, the area's edge, before thinning.
%
%   Inputs
%     base_protection_pts  [lat, lon, ...] (degrees)
%     az, reach_km         same size: azimuths (degrees clockwise from
%                          north) and reach (km)
%     grid_spacing         km
%     min_dist_km          km (ITM is valid from 1 km)
%
%   Name-value options (for hybrid_thin_radials_rev1)
%     thin                  true; false keeps every point
%     anchor_deg            0, the azimuth of radial 0 (boresight)
%     step_deg              1, degrees between radials
%     sector_halfwidth_deg  3, every point within this angle of anchor_deg
%                           is kept
%     edge_only             false; true gives the edge points even when
%                           steps fit (grid_points_hybrid_rev1 uses it when
%                           no step point lies in the area)
%
%   Errors: single_entry:HybridGrid (az and reach_km sizes differ, or
%   protection points without latitude and longitude).
%
%   Built-ins: reckon, wgs84Ellipsoid, repelem, repmat, cumsum (no loops).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    base_protection_pts (:, :) double {mustBeFinite}
    az double {mustBeFinite}
    reach_km double {mustBeFinite, mustBeNonnegative}
    grid_spacing (1, 1) double {mustBePositive, mustBeFinite}
    min_dist_km (1, 1) double {mustBeNonnegative, mustBeFinite}
    opts.thin (1, 1) logical = true
    opts.anchor_deg (1, 1) double {mustBeFinite} = 0
    opts.step_deg (1, 1) double {mustBePositive, mustBeFinite} = 1
    opts.sector_halfwidth_deg (1, 1) double {mustBeNonnegative, mustBeFinite} = 3
    opts.edge_only (1, 1) logical = false
end

if numel(az) ~= numel(reach_km)
    error("single_entry:HybridGrid", "az and reach_km need one value per radial (%d and %d).", numel(az), numel(reach_km));
end
if size(base_protection_pts, 2) < 2
    error("single_entry:HybridGrid", "base_protection_pts needs latitude and longitude columns.");
end
az = az(:);
first = max(1, ceil(min_dist_km / grid_spacing - 1e-9));   % first step at or past min_dist_km
last = floor(reach_km(:) / grid_spacing + 1e-9);           % last step within reach
n_per = max(0, last - first + 1);
if any(n_per > 0) && ~opts.edge_only
    az_rows = repelem(az, n_per(:), 1);                    % one row per (radial, step)
    start = cumsum(n_per) - n_per;                         % rows before each radial
    step = (1:sum(n_per)).' - repelem(start, n_per, 1) + first - 1;
    dist_km = step * grid_spacing;
else
    % The area is smaller than one step on every radial, or edge_only (Nick,
    % 2026-12-21: edge point): one point at the area's edge on each radial that reaches
    % min_dist_km. Locations where any step fits are unchanged.
    edge = reach_km(:) >= min_dist_km & reach_km(:) > 0;
    az_rows = az(edge);
    dist_km = reach_km(edge);
    dist_km = dist_km(:);
end
if opts.thin
    keep = hybrid_thin_radials_rev1(az_rows, dist_km, opts.anchor_deg, opts.step_deg, grid_spacing, ...
        opts.sector_halfwidth_deg);
    az_rows = az_rows(keep);
    dist_km = dist_km(keep);
end
az_rows = reshape(az_rows, [], 1);         % columns even when empty (reckon needs equal sizes)
dist_km = reshape(dist_km, [], 1);

% One reckon call for every protection point and radial point
n_pp = size(base_protection_pts, 1);
n = numel(dist_km);
[lat, lon] = reckon(repelem(base_protection_pts(:, 1), n, 1), repelem(base_protection_pts(:, 2), n, 1), ...
    repmat(dist_km, n_pp, 1), repmat(az_rows, n_pp, 1), wgs84Ellipsoid("km"));
pts = [lat, lon];
az_rows = repmat(az_rows, n_pp, 1);
dist_km = repmat(dist_km, n_pp, 1);
end
