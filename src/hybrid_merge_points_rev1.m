function [grid_points, is_radial] = hybrid_merge_points_rev1(square, radial, tx_height_m, dedup_deg, overlap_km, protect)
%HYBRID_MERGE_POINTS_REV1 Combine the square grid and the radial points.
%   [grid_points, is_radial] = HYBRID_MERGE_POINTS_REV1(square, radial,
%       tx_height_m, dedup_deg, overlap_km, protect)
%   keeps every square-grid point, in order, then the radial points that
%   don't repeat a square point or an earlier radial point. Two points
%   repeat when both their latitude and longitude differ by dedup_deg or
%   less (absolute, degrees: 1e-5 is about 1 m in latitude). It adds
%   tx_height_m as column 3.
%   A radial point within overlap_km of a square point (local east/north
%   distance, WGS84) is dropped too, unless protect is true for it (the
%   boresight sector). overlap_km 0, the default, turns this off.
%
%   Inputs
%     square, radial  [lat, lon] (degrees)
%     tx_height_m     m
%     dedup_deg       degrees
%     overlap_km      optional, km (0)
%     protect         optional, logical, one per radial point (all false)
%
%   Outputs
%     grid_points  [lat, lon, tx_height_m]
%     is_radial    logical, true for the rows that came from radial
%
%   Errors: single_entry:HybridGrid (protect size).
%
%   Built-ins: ismembertol, uniquetol (ByRows, DataScale 1), unique,
%   geodetic2enu, delaunayTriangulation, nearestNeighbor.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    square (:, 2) double
    radial (:, 2) double
    tx_height_m (1, 1) double {mustBeFinite}
    dedup_deg (1, 1) double {mustBePositive, mustBeFinite}
    overlap_km (1, 1) double {mustBeNonnegative, mustBeFinite} = 0
    protect logical = false(size(radial, 1), 1)
end

if numel(protect) ~= size(radial, 1)
    error("single_entry:HybridGrid", "protect needs one value per radial point (%d and %d).", numel(protect), size(radial, 1));
end
if isempty(radial)
    keep = radial;
else
    % Radial points that repeat a square point, or sit within overlap_km of one
    drop = false(size(radial, 1), 1);
    if ~isempty(square)
        drop = ismembertol(radial, square, dedup_deg, ByRows=true, DataScale=1);
        if overlap_km > 0
            drop = drop | (~protect(:) & local_nearest_km(square, radial) < overlap_km);
        end
    end
    rest = radial(~drop, :);
    % Radial points that repeat an earlier radial point (first one kept).
    % uniquetol groups by representative, so a chain of near points can
    % leave two kept points within dedup_deg; repeat until none are.
    keep = rest;
    n_before = inf;
    while size(keep, 1) < n_before
        n_before = size(keep, 1);
        [~, ~, ic] = uniquetol(keep, dedup_deg, ByRows=true, DataScale=1);
        [~, first] = unique(ic, "first");
        keep = keep(sort(first), :);
    end
end
grid_points = [square; keep];
grid_points(:, 3) = tx_height_m;
is_radial = [false(size(square, 1), 1); true(size(keep, 1), 1)];
end

function d = local_nearest_km(square, radial)
% Distance (km) from each radial point to the nearest square point, east/north
% about the square grid's middle.
ell = wgs84Ellipsoid("km");
lat0 = mean(square(:, 1)); lon0 = mean(square(:, 2));
[se, sn] = geodetic2enu(square(:, 1), square(:, 2), 0, lat0, lon0, 0, ell);
[re, rn] = geodetic2enu(radial(:, 1), radial(:, 2), 0, lat0, lon0, 0, ell);
if numel(se) >= 3 && rank([se - se(1), sn - sn(1)]) == 2
    dt = delaunayTriangulation(se, sn);
    [~, d] = nearestNeighbor(dt, [re, rn]);
else
    d = min(hypot(re - se.', rn - sn.'), [], 2);   % too few points to triangulate
end
end
