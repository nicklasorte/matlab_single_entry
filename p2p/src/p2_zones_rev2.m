function z = p2_zones_rev2(bs, rx_pts, margin_db, margin_pp_db, miti_dB, azi_table, grid_km, step_km)
%P2_ZONES_REV2 Coordination zones for one mitigation value and one reliability.
%   z = P2_ZONES_REV2(bs, rx_pts, margin_db, margin_pp_db, miti_dB, azi_table, grid_km)
%   As rev1, but the radial zone fills the directions that part 0 thinned near the
%   receiver (p2_radial_zones_rev1; Nick, 2026-12-25). Everything else is rev1's.
%     bs            N by 2 or more: sim points [lat lon ...]
%     rx_pts        P by 2 or more: receive points [lat lon ...]
%     margin_db     N by 1: margin at each sim point, largest over receive points
%     margin_pp_db  N by P: margin from each receive point (same reliability)
%     miti_dB       mitigation (dB)
%     azi_table     part 0's azimuth table; column 3 is the reach (km), and
%                   column 4, if there, the reach before the free-space cut
%     grid_km       the site's grid spacing
%     step_km       the radial zone is rounded up to a multiple of this, and is
%                   at least this (km). Default 1. Under 1, the radial distances
%                   are on the WGS84 ellipsoid. max_knn_km is always a whole km
%   Fields of z (rev15's method, PLAN_part2.md):
%     n_kept          sim points with margin minus mitigation >= 0, exact (P2-08)
%     max_knn_km      farthest kept point from its nearest receive point, km
%                     rounded up (rev15)
%     radial          [lat lon], closed: p2_radial_zones_rev1 per receive point
%                     (farthest kept point on each whole degree, km rounded up,
%                     1 km at least, thinned directions filled), convex hull
%                     across receive points
%     radial_unfilled the same without the fill, for comparison
%     radial_filled   directions that the fill made longer, all receive points
%     convex          [lat lon], closed: convex hull of the kept points and the
%                     receive points (boundary(..., 0), as rev15)
%     convex_from_radial  true when that hull can't be built (fewer than 3
%                     distinct points, or collinear): convex is then the radial
%                     zone (Nick, 2026-12-20, P2-03)
%     max_margin_db   largest kept margin minus mitigation, rounded to a whole
%                     dB as rev15's column 4
%     buffer_exceeded_convex, buffer_exceeded_radial  part of the zone lies
%                     outside 90% of the reach on every azimuth (rev15's check,
%                     part2:438-452, now on every zone, P2-09). rev15 tested
%                     ~isempty(outlier_poly), which is always true for a
%                     polyshape, so its check fired for every location.
%   With nothing kept, n_kept is 0 and every other field is empty or false,
%   so the row stays empty as in rev15 (part2:351).
%
%   Built-ins: knnsearch, distance, deg2km, km2deg, scircle1, azimuth,
%   unique + accumarray (farthest per degree, where rev15 looped), reckon
%   (the same points as track1 with one point per track, checked on the
%   Mac), boundary, convhull, polyshape, subtract.

arguments
    bs (:, :) double {mustBeFinite}
    rx_pts (:, :) double {mustBeFinite, mustBeNonempty}
    margin_db (:, 1) double {mustMatchRows(margin_db, bs)}
    margin_pp_db (:, :) double {mustMatchRows(margin_pp_db, bs)}
    miti_dB (1, 1) double {mustBeFinite}
    azi_table (:, :) double {mustBeNonempty}
    grid_km (1, 1) double {mustBePositive, mustBeFinite}
    step_km (1, 1) double {mustBePositive, mustBeFinite} = 1
end
z = struct(n_kept=0, max_knn_km=[], convex=[], radial=[], radial_unfilled=[], radial_filled=0, convex_from_radial=false, ...
    max_margin_db=[], buffer_exceeded_convex=false, buffer_exceeded_radial=false);
% EQ: a grid point is in the zone when its margin (dB) - mitigation (dB) is 0 or more
keep = (margin_db - miti_dB) >= 0;
z.n_kept = nnz(keep);
if z.n_kept == 0
    return
end
kept = bs(keep, 1:2);
rx = rx_pts(:, 1:2);

idx = knnsearch(rx, kept, K=1);                         % nearest receive point (in degrees, as rev15)
if step_km == 1
    z.max_knn_km = ceil(max(deg2km(distance(rx(idx, 1), rx(idx, 2), kept(:, 1), kept(:, 2)))));
else
    z.max_knn_km = step_km*ceil(max(distance(rx(idx, 1), rx(idx, 2), kept(:, 1), kept(:, 2), wgs84Ellipsoid("km")))/step_km - 1e-4);
end

P = size(rx, 1);
if P == 1
    one = p2_radial_zones_rev1(rx, bs, margin_db, miti_dB, grid_km, step_km);
    z.radial = one.polygon{1};
    z.radial_unfilled = one.polygon_unfilled{1};
    z.radial_filled = one.filled;
else
    parts = cell(P, 1);
    bare = parts;
    for p = 1:P                                         % a few receive points: a loop is clearer
        one = p2_radial_zones_rev1(rx(p, :), bs, margin_pp_db(:, p), miti_dB, grid_km, step_km);
        parts{p} = one.polygon{1};
        bare{p} = one.polygon_unfilled{1};
        z.radial_filled = z.radial_filled + one.filled;
    end
    % ASSUMPTION: with several receive points, the radial zone is the convex hull of their radial zones
    all_pts = vertcat(parts{:});
    h = convhull(all_pts(:, 2), all_pts(:, 1));
    z.radial = all_pts(h, :);
    all_pts = vertcat(bare{:});
    h = convhull(all_pts(:, 2), all_pts(:, 1));
    z.radial_unfilled = all_pts(h, :);
end

pts = [kept; rx];
w = warning("off", "MATLAB:boundary:CollinearPoints");
restore = onCleanup(@() warning(w));
% ASSUMPTION: shrink factor 0 gives the convex hull, so the convex zone also holds points that do
% not exceed
b = boundary(pts(:, 2), pts(:, 1), 0);
extent = max([range(pts(:, 1)), range(pts(:, 2))]);
if numel(b) < 4 || polyarea(pts(b, 2), pts(b, 1)) <= 1e-9 * extent^2   % collinear points give area ~1e-26, not 0
    z.convex = z.radial;
    z.convex_from_radial = true;
else
    z.convex = pts(b, :);
end
clear restore

% OUTPUT: the highest margin after mitigation, rounded to a whole dB
z.max_margin_db = max(round(margin_db(keep) - miti_dB));

check = buffer_polygon(rx, azi_table);
z.buffer_exceeded_radial = outside(z.radial, check);
z.buffer_exceeded_convex = outside(z.convex, check);
end

% -------------------------------------------------------------------------
function check = buffer_polygon(rx, azi_table)
% geo_buffer_azi_rev1 at 90% of the reach (rev15, part2:438-452)
reach = 0.9 * azi_table(:, 3);
if size(azi_table, 2) >= 4             % cut at the free-space distance: searched completely, so the cut isn't an edge
    cut = azi_table(:, 3) < azi_table(:, 4);
    reach = 0.9 * azi_table(:, 4);
    reach(cut) = max(reach(cut), azi_table(cut, 3) + 1);   % zones round distances up to a whole km
end
P = size(rx, 1);
lat = cell(P, 1);
lon = cell(P, 1);
for p = 1:P
    [lat{p}, lon{p}] = reckon(rx(p, 1), rx(p, 2), km2deg(reach), azi_table(:, 1));
end
lat = vertcat(lat{:});
lon = vertcat(lon{:});
if P > 1
    h = convhull(lon, lat);
    check = polyshape(lon(h), lat(h));
else
    check = polyshape(lon, lat);
end
end

function tf = outside(zone, check)
% True when part of the zone lies outside the polygon to check
w = warning("off", "all");                              % polyshape repair messages
restore = onCleanup(@() warning(w));
% NumRegions, not isempty: isempty is false for a polyshape with no
% regions (R2025b), so rev15's ~isempty(outlier_poly) was always true
tf = subtract(polyshape(zone(:, 2), zone(:, 1)), check).NumRegions > 0;
end

function mustMatchRows(a, b)
% Stop when a doesn't have one row for each sim point of b. A shorter one would be used without an error
if size(a, 1) ~= size(b, 1)
    error("p2p:Part2Inputs", "Expected one margin for each sim point: %d. Got %d.", size(b, 1), size(a, 1));
end
end
