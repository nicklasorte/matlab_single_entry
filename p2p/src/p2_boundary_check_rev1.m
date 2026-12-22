function b = p2_boundary_check_rev1(bs, rx_pts, margin_db, miti_dB, azi_table, grid_spacing_km, opts)
%P2_BOUNDARY_CHECK_REV1 Did part 0 search far enough where the link exceeds?
%   b = P2_BOUNDARY_CHECK_REV1(bs, rx_pts, margin_db, miti_dB, azi_table,
%       grid_spacing_km)
%   b = P2_BOUNDARY_CHECK_REV1(..., probe=probe_idx)
%   checks, azimuth by azimuth, whether the points where the link exceeds
%   its threshold (margin minus mitigation >= 0) reach the outer part of
%   the area part 0 searched. If they do, the zone may continue past the
%   searched area and the location needs a larger one.
%
%   Each sim point goes to its nearest receive point and to a bin of
%   opts.bin_deg degrees of azimuth from it (359.6 degrees is bin 0). Each
%   kept point is measured against part 0's reach on its own azimuth, read
%   the way the grid reads it: hybrid_radial_reach_rev1 (the nearest table
%   row, ties to the larger reach), with distance and azimuth on WGS84, as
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
%   Probes (red team RT-07): rows marked in opts.probe are points past the
%   reach (p2p_probe_points_rev1, added by part 0). A kept probe means the
%   zone continues outside the search, possibly detached from it, which no
%   test of the points inside can see: insufficient. Probes stay out of the
%   bins and worst_ratio.
%
%   Inputs
%     bs               N by 2 or more: sim points [lat lon ...]
%     rx_pts           P by 2 or more: receive points [lat lon ...]
%     margin_db        N by 1: margin at each sim point (dB)
%     miti_dB          mitigation (dB)
%     azi_table        part 0's azimuth table: column 1 azimuth (degrees),
%                      column 3 reach (km)
%     grid_spacing_km  part 0's grid spacing (km)
%   Options
%     edge_fraction    0.9 (rev15's 90% buffer check)
%     bin_deg          1; 360 must be a whole number of bins
%     probe            N by 1 logical, true for probe rows (default: none)
%
%   Output struct b
%     status       "none" (nothing kept), "pass", or "insufficient"
%     worst_ratio  largest ratio over the bins (NaN when no grid point is
%                  kept)
%     probes_checked, probes_kept   probe rows, and those kept
%     bins         table, one row per receive point and bin with a kept
%                  point, for the bin's kept point with the largest ratio:
%                  rx_index, azimuth_deg (the bin), reach_km, kept_km,
%                  limit_km, ratio (kept_km / reach_km), insufficient (any
%                  kept point in the bin past its limit), and searched_km
%                  (the farthest sim point in the bin; below the reach
%                  where the clip cut the radial)
%
%   Errors: p2p:BoundaryCheck (margin_db or probe and bs differ in length,
%   or bin_deg doesn't divide 360).
%
%   Built-ins: distance with wgs84Ellipsoid (vectorized over points and
%   receive points), min (nearest receive point), sort + unique (worst
%   point per bin), accumarray (any past the limit and farthest searched,
%   per bin), uniquetol (one reach lookup per radial); the reach lookup is
%   hybrid_radial_reach_rev1 (also immune to near-duplicate table
%   azimuths, RT-06).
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
    opts.probe (:, 1) logical = false(0, 1)
end
N = size(bs, 1);
if numel(margin_db) ~= N
    error("p2p:BoundaryCheck", "margin_db has %d values for %d sim points.", numel(margin_db), N);
end
probe = opts.probe;
if isempty(probe)
    probe = false(N, 1);
elseif numel(probe) ~= N
    error("p2p:BoundaryCheck", "probe has %d values for %d sim points.", numel(probe), N);
end
nb = round(360 / opts.bin_deg);
if abs(nb * opts.bin_deg - 360) > 1e-9
    error("p2p:BoundaryCheck", "bin_deg %g doesn't divide 360 degrees.", opts.bin_deg);
end
names = ["rx_index", "azimuth_deg", "reach_km", "kept_km", "limit_km", "ratio", "insufficient", "searched_km"];
b = struct(status="none", worst_ratio=NaN, probes_checked=nnz(probe), probes_kept=0, bins=table(zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), ...
    zeros(0, 1), zeros(0, 1), false(0, 1), zeros(0, 1), VariableNames=names));
kept_all = (margin_db - miti_dB) >= 0;
b.probes_kept = nnz(kept_all & probe);
keep = kept_all & ~probe;
if ~any(kept_all)
    return
end
if ~any(keep)                    % only probes kept
    b.status = "insufficient";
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

% Each point against part 0's reach on its own azimuth, as the grid reads it.
% Radial points share their radial's azimuth (to ~1e-12 degrees), so the
% lookup runs once per distinct azimuth, in blocks of 2000: it builds a
% table-rows by azimuths matrix (a 0.1 degree table has 3601 rows).
[ua, ~, j] = uniquetol(mod(az_near, 360), 1e-9, DataScale=1);
ur = zeros(size(ua));
for k = 1:2000:numel(ua)         % a few blocks at most
    i = k:min(k + 1999, numel(ua));
    ur(i) = hybrid_radial_reach_rev1(azi_table, ua(i));
end
reach = ur(j);
limit = min(opts.edge_fraction * reach, reach - grid_spacing_km);
ratio = d_near ./ reach;
bad = keep & d_near > limit;

% One row per bin: its kept point with the largest ratio
kk = find(keep);
[~, order] = sort(ratio(kk), "descend");
kk = kk(order);
[~, first] = unique(key(kk));
top = kk(first);                                                % sorted by bin key
any_bad = accumarray(key, bad, [P*nb 1], @any);
searched = accumarray(key(~probe), d_near(~probe), [P*nb 1], @max, NaN);
b.bins = table(p_near(top), mod(key(top) - 1, nb) * opts.bin_deg, reach(top), d_near(top), limit(top), ...
    ratio(top), any_bad(key(top)), searched(key(top)), VariableNames=names);
b.worst_ratio = max(ratio(kk));
if any(bad) || b.probes_kept > 0
    b.status = "insufficient";
else
    b.status = "pass";
end
end
