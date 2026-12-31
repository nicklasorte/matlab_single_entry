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
%   opts.bin_deg degrees of azimuth from it (359.6 degrees is bin 0). Each
%   kept point is measured against part 0's reach on its own azimuth, read
%   the way the grid reads it (hybrid_radial_reach_rev1's rule: the nearest
%   table row, ties to the larger reach; computed by p2_nearest_reach_rev1),
%   with distance and azimuth on WGS84, as
%   hybrid_radial_points_rev1 lays the points. Part 0 searches out to that
%   reach, so a kept point near it means a larger area could find more.
%   (Red team RT-01, 2026-12-21: a sphere and linear interpolation read
%   some flank radials' reach up to 1.16 times too long, so a zone running
%   to the end of the search couldn't be flagged there.) A kept point is past the limit when its distance exceeds
%   min(opts.edge_fraction*reach, reach - grid_spacing_km): 90% of the
%   reach, or one grid step in from it, whichever is closer in.
%
%   Why the reach and not the farthest point searched: part 0's grid stops
%   at the US + 50 km clip (ds_poly_us_cont_50km) at borders and coasts,
%   where it places no base stations. A zone that runs to the clip ends
%   where deployment ends; it isn't a search that stopped short. Measured
%   against the farthest point searched, those bins read 1.0, and 6 of 10
%   real sites failed (2026-12-21); against the reach they pass.
%   It checks points, not zone polygons, so the zone's fixed 1 km circle
%   and the convex hull's edges can't raise it (the polygon check in
%   p2_zones_rev1 does both where the back reach is under 1.1 km).
%
%   It reads only the grid's own points and margins: it adds no points
%   and no path loss (Nick, 2026-12-22). So a zone that starts past the
%   reach, detached from the receiver, is outside what it can see (red
%   team RT-07); the reach's scale factor (sim_scale_factor) covers that.
%
%   Free-space cut (2026-12-23): with a fourth column in azi_table (the
%   reach before part0_free_space_reach_rev1), an azimuth whose reach was cut
%   was searched completely: nothing past the cut can exceed. Its points are
%   never past the limit, and reach_km, limit_km, and ratio use the reach
%   before the cut, so they compare with a run without it.
%
%   Inputs
%     bs               N by 2 or more: sim points [lat lon ...]
%     rx_pts           P by 2 or more: receive points [lat lon ...]
%     margin_db        N by 1: margin at each sim point (dB)
%     miti_dB          mitigation (dB)
%     azi_table        part 0's azimuth table: column 1 azimuth (degrees),
%                      column 3 reach (km), and column 4, if part 0 cut the
%                      reach at the free-space distance, the reach before it
%     grid_spacing_km  part 0's grid spacing (km)
%   Options
%     edge_fraction    0.9 (rev15's 90% buffer check)
%     bin_deg          1; 360 must be a whole number of bins
%
%   Output struct b
%     status       "none" (nothing kept), "pass", or "insufficient"
%     worst_ratio  largest ratio over the bins (NaN when nothing is kept)
%     bins         table, one row per receive point and bin with a kept
%                  point, for the bin's kept point with the largest ratio:
%                  rx_index, azimuth_deg (the bin), reach_km, kept_km,
%                  limit_km, ratio (kept_km / reach_km), insufficient (any
%                  kept point in the bin past its limit), and searched_km
%                  (the farthest sim point in the bin; below the reach
%                  where the clip cut the radial)
%
%   Errors: p2p:BoundaryCheck (margin_db and bs differ in length,
%   or bin_deg doesn't divide 360).
%
%   Built-ins: distance with wgs84Ellipsoid (vectorized over points and
%   receive points), min (nearest receive point), sort + unique (worst
%   point per bin), accumarray (any past the limit and farthest searched,
%   per bin); the reach lookup is p2_nearest_reach_rev1 (the grid's rule,
%   vectorized with interp1; near-duplicate table azimuths are one azimuth,
%   RT-06).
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
names = ["rx_index", "azimuth_deg", "reach_km", "kept_km", "limit_km", "ratio", "insufficient", "searched_km"];
b = struct(status="none", worst_ratio=NaN, bins=table(zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), ...
    zeros(0, 1), zeros(0, 1), false(0, 1), zeros(0, 1), VariableNames=names));
keep = (margin_db - miti_dB) >= 0;
if ~any(keep)
    return
end

% Distance and azimuth from every receive point; each point goes to the nearest
rx = rx_pts(:, 1:2);
P = size(rx, 1);
[dist, az] = distance(repmat(rx(:, 1).', N, 1), repmat(rx(:, 2).', N, 1), ...
    repmat(bs(:, 1), 1, P), repmat(bs(:, 2), 1, P), wgs84Ellipsoid("km"));
[d_near, p_near] = min(dist, [], 2);
az_near = az(sub2ind([N P], (1:N).', p_near));
key = (p_near - 1)*nb + mod(round(az_near / opts.bin_deg), nb) + 1;

% Each point against part 0's reach on its own azimuth, as the grid reads it
% (p2_nearest_reach_rev1: hybrid_radial_reach_rev1's rule, vectorized)
reach = p2_nearest_reach_rev1(azi_table, az_near);
limit = min(opts.edge_fraction * reach, reach - grid_spacing_km);
ratio = d_near ./ reach;
cut = false(N, 1);
if size(azi_table, 2) >= 4
    full = p2_nearest_reach_rev1(azi_table(:, [1 2 4]), az_near);
    cut = reach < full;
    reach = full;
    limit = min(opts.edge_fraction * reach, reach - grid_spacing_km);
    ratio = d_near ./ reach;
end
% OUTPUT: true for a kept point near the edge of the search, where the zone could go on past the
% last point
bad = keep & ~cut & d_near > limit;

% One row per bin: its kept point with the largest ratio
kk = find(keep);
[~, order] = sort(ratio(kk), "descend");
kk = kk(order);
[~, first] = unique(key(kk));
top = kk(first);                                                % sorted by bin key
any_bad = accumarray(key, bad, [P*nb 1], @any);
searched = accumarray(key, d_near, [P*nb 1], @max, NaN);
b.bins = table(p_near(top), mod(key(top) - 1, nb) * opts.bin_deg, reach(top), d_near(top), limit(top), ...
    ratio(top), any_bad(key(top)), searched(key(top)), VariableNames=names);
b.worst_ratio = max(ratio(kk));
if any(bad)
    b.status = "insufficient";
else
    b.status = "pass";
end
end
