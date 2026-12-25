function z = p2_zones_rev1(bs, rx_pts, margin_db, margin_pp_db, miti_dB, azi_table)
%P2_ZONES_REV1 Coordination zones for one mitigation value and one reliability.
%   Superseded by p2_zones_rev2, which fills the directions that part 0 thinned near the
%   receiver (2026-12-25). Kept to repeat older runs.
%   z = P2_ZONES_REV1(bs, rx_pts, margin_db, margin_pp_db, miti_dB, azi_table)
%     bs            N by 2 or more: sim points [lat lon ...]
%     rx_pts        P by 2 or more: receive points [lat lon ...]
%     margin_db     N by 1: margin at each sim point, largest over receive points
%     margin_pp_db  N by P: margin from each receive point (same reliability)
%     miti_dB       mitigation (dB)
%     azi_table     part 0's azimuth table; column 3 is the reach (km), and
%                   column 4, if there, the reach before the free-space cut
%   Fields of z (rev15's method, PLAN_part2.md):
%     n_kept          sim points with margin minus mitigation >= 0, exact (P2-08)
%     max_knn_km      farthest kept point from its nearest receive point, km
%                     rounded up (rev15)
%     radial          [lat lon], closed: radial_bound_rev2 per receive point
%                     (farthest kept point on each whole degree, km rounded up,
%                     1 km circle), convex hull across receive points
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
    margin_db (:, 1) double
    margin_pp_db (:, :) double
    miti_dB (1, 1) double {mustBeFinite}
    azi_table (:, :) double {mustBeNonempty}
end
z = struct(n_kept=0, max_knn_km=[], convex=[], radial=[], convex_from_radial=false, ...
    max_margin_db=[], buffer_exceeded_convex=false, buffer_exceeded_radial=false);
keep = (margin_db - miti_dB) >= 0;
z.n_kept = nnz(keep);
if z.n_kept == 0
    return
end
kept = bs(keep, 1:2);
rx = rx_pts(:, 1:2);

idx = knnsearch(rx, kept, K=1);                         % nearest receive point (in degrees, as rev15)
z.max_knn_km = ceil(max(deg2km(distance(rx(idx, 1), rx(idx, 2), kept(:, 1), kept(:, 2)))));

P = size(rx, 1);
if P == 1
    z.radial = radial_one(rx, kept);
else
    parts = cell(P, 1);
    for p = 1:P                                         % a few receive points: a loop is clearer
        keep_p = (margin_pp_db(:, p) - miti_dB) >= 0;
        parts{p} = radial_one(rx(p, :), bs(keep_p, 1:2));
    end
    all_pts = vertcat(parts{:});
    h = convhull(all_pts(:, 2), all_pts(:, 1));
    z.radial = all_pts(h, :);
end

pts = [kept; rx];
w = warning("off", "MATLAB:boundary:CollinearPoints");
restore = onCleanup(@() warning(w));
b = boundary(pts(:, 2), pts(:, 1), 0);
extent = max([range(pts(:, 1)), range(pts(:, 2))]);
if numel(b) < 4 || polyarea(pts(b, 2), pts(b, 1)) <= 1e-9 * extent^2   % collinear points give area ~1e-26, not 0
    z.convex = z.radial;
    z.convex_from_radial = true;
else
    z.convex = pts(b, :);
end
clear restore

z.max_margin_db = max(round(margin_db(keep) - miti_dB));

check = buffer_polygon(rx, azi_table);
z.buffer_exceeded_radial = outside(z.radial, check);
z.buffer_exceeded_convex = outside(z.convex, check);
end

% -------------------------------------------------------------------------
function radial = radial_one(pt, kept)
% radial_bound_rev2 (matlab_single_entry lib) with min_dist_km = 1, vectorized
[cl, co] = scircle1(pt(1), pt(2), km2deg(1 - 0.1), [], [], [], 360);
kept = [kept; cl co];
a = azimuth(pt(1), pt(2), kept(:, 1), kept(:, 2));
d = ceil(deg2km(distance(pt(1), pt(2), kept(:, 1), kept(:, 2))));
[bins, ~, j] = unique([floor(a); ceil(a)]);
far = accumarray(j, [d; d], [], @max);
[la, lo] = reckon(pt(1), pt(2), km2deg(far), bins);
radial = [la lo; la(1) lo(1)];
end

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
w = warning("off", "all");                              % polyshape repair messages
restore = onCleanup(@() warning(w));
% NumRegions, not isempty: isempty is false for a polyshape with no
% regions (R2025b), so rev15's ~isempty(outlier_poly) was always true
tf = subtract(polyshape(zone(:, 2), zone(:, 1)), check).NumRegions > 0;
end
