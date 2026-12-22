function b = p2_boundary_check_rev1(bs, rx_pts, margin_db, miti_dB, azi_table, grid_spacing_km, opts)
%P2_BOUNDARY_CHECK_REV1 Did part 0 search far enough where the link exceeds?
%   b = P2_BOUNDARY_CHECK_REV1(bs, rx_pts, margin_db, miti_dB, azi_table,
%       grid_spacing_km)
%   checks, azimuth by azimuth, whether the points where the link exceeds
%   its threshold (margin minus mitigation >= 0) reach the outer part of
%   the area part 0 searched. If they do, the zone may continue past the
%   searched area and the location needs a larger one.
%
%   Each sim point goes to its nearest receive point and to a bin of
%   opts.bin_deg degrees of azimuth from it (359.6 degrees is bin 0). In
%   each bin with a kept point:
%     searched_km       how far part 0 searched: with one receive point,
%                       the farthest sim point in the bin (part 0 lays one
%                       radial per degree out to that azimuth's reach); with
%                       two or more (a square grid, too sparse per degree),
%                       part 0's reach on the bin's azimuth (azi_table
%                       column 3, interpolated around the circle)
%     farthest_kept_km  the farthest kept point
%     limit_km          min(opts.edge_fraction*searched_km,
%                       searched_km - grid_spacing_km): 90% of the extent,
%                       or one grid step in from it, whichever is closer in
%     ratio             farthest_kept_km / searched_km
%     insufficient      farthest_kept_km > limit_km
%   It checks points, not zone polygons, so the zone's fixed 1 km circle
%   and the convex hull's edges can't raise it (the polygon check in
%   p2_zones_rev1 does both where the back reach is under 1.1 km).
%   Distances are spherical (distance, deg2km), as in p2_zones_rev1.
%
%   Inputs
%     bs               N by 2 or more: sim points [lat lon ...]
%     rx_pts           P by 2 or more: receive points [lat lon ...]
%     margin_db        N by 1: margin at each sim point (dB)
%     miti_dB          mitigation (dB)
%     azi_table        part 0's azimuth table: column 1 azimuth (degrees),
%                      column 3 reach (km); used with two or more receive
%                      points
%     grid_spacing_km  part 0's grid spacing (km)
%   Options
%     edge_fraction    0.9 (rev15's 90% buffer check)
%     bin_deg          1; 360 must be a whole number of bins
%
%   Output struct b
%     status       "none" (nothing kept), "pass", or "insufficient"
%     worst_ratio  largest ratio over the bins (NaN when nothing is kept)
%     bins         table, one row per receive point and bin with a kept
%                  point: rx_index, azimuth_deg, searched_km,
%                  farthest_kept_km, limit_km, ratio, insufficient
%
%   Errors: p2p:BoundaryCheck (margin_db and bs differ in length, or
%   bin_deg doesn't divide 360).
%
%   Built-ins: distance (vectorized over points and receive points),
%   deg2km, min (nearest receive point), accumarray (farthest per bin),
%   interp1 (reach around the circle).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    bs (:, :) double {mustBeFinite}
    rx_pts (:, :) double {mustBeFinite, mustBeNonempty}
    margin_db (:, 1) double
    miti_dB (1, 1) double {mustBeFinite}
    azi_table (:, :) double {mustBeNonempty}
    grid_spacing_km (1, 1) double {mustBePositive, mustBeFinite}
    opts.edge_fraction (1, 1) double {mustBePositive, mustBeLessThanOrEqual(opts.edge_fraction, 1)} = 0.9
    opts.bin_deg (1, 1) double {mustBePositive} = 1
end
N = size(bs, 1);
if numel(margin_db) ~= N
    error("p2p:BoundaryCheck", "margin_db has %d values for %d sim points.", numel(margin_db), N);
end
nb = round(360 / opts.bin_deg);
if abs(nb * opts.bin_deg - 360) > 1e-9
    error("p2p:BoundaryCheck", "bin_deg %g doesn't divide 360 degrees.", opts.bin_deg);
end
names = ["rx_index", "azimuth_deg", "searched_km", "farthest_kept_km", "limit_km", "ratio", "insufficient"];
b = struct(status="none", worst_ratio=NaN, ...
    bins=table(zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), false(0, 1), VariableNames=names));
keep = (margin_db - miti_dB) >= 0;
if ~any(keep)
    return
end

% Distance and azimuth from every receive point; each point goes to the nearest
rx = rx_pts(:, 1:2);
P = size(rx, 1);
[arc, az] = distance(repmat(rx(:, 1).', N, 1), repmat(rx(:, 2).', N, 1), ...
    repmat(bs(:, 1), 1, P), repmat(bs(:, 2), 1, P));
[d_near, p_near] = min(deg2km(arc), [], 2);
az_near = az(sub2ind([N P], (1:N).', p_near));
key = (p_near - 1)*nb + mod(round(az_near / opts.bin_deg), nb) + 1;

far_kept = accumarray(key(keep), d_near(keep), [P*nb 1], @max, NaN);
if P == 1
    searched = accumarray(key, d_near, [P*nb 1], @max, NaN);      % the farthest point on each radial
else
    [a0, i] = unique(mod(azi_table(:, 1), 360));
    r0 = azi_table(i, 3);
    reach = interp1([a0 - 360; a0; a0 + 360], [r0; r0; r0], (0:nb - 1).' * opts.bin_deg, "linear");
    searched = repmat(reach, P, 1);
end
has = ~isnan(far_kept);
limit = min(opts.edge_fraction * searched, searched - grid_spacing_km);
ratio = far_kept ./ searched;
bad = has & far_kept > limit;

k = find(has);
b.bins = table(ceil(k / nb), mod(k - 1, nb) * opts.bin_deg, searched(k), far_kept(k), limit(k), ratio(k), bad(k), ...
    VariableNames=names);
b.worst_ratio = max(ratio(has));
if any(bad)
    b.status = "insufficient";
else
    b.status = "pass";
end
end
