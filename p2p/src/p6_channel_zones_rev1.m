function z = p6_channel_zones_rev1(rx, bs, margin_db, offset_db)
%P6_CHANNEL_ZONES_REV1 One receiver's radial zones for a list of offsets.
%   z = P6_CHANNEL_ZONES_REV1(rx, bs, margin_db, offset_db)
%     rx         [lat lon] of the receive point
%     bs         N by 2 or more: simulated points
%     margin_db  N by 1: the run's margin at each (p2_margin_rev1)
%     offset_db  1 by C: subtracted from the margin, like a mitigation
%   Fields: n_kept, reach_km (1 by C; 0 when no point is kept), polygon (1 by C cell
%   of [lat lon]). The polygon is part 2's radial zone (p2_zones_rev1): the
%   farthest kept point on each whole degree, rounded up to a km, 1 km at least.
%   With no point kept, it's the 1 km circle.
%
%   Built-ins: distance, azimuth, accumarray over degree and channel, reckon. It
%   replaces p2_zones_rev1's one call for each offset.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rx (1, 2) double {mustBeFinite}
    bs (:, :) double {mustBeFinite}
    margin_db (:, 1) double
    offset_db (1, :) double {mustBeFinite}
end
C = numel(offset_db);
use = margin_db >= min(offset_db);                            % points that matter to any channel
bs = bs(use, 1:2);
keep = margin_db(use) - offset_db >= 0;                       % points by channels
d = ceil(deg2km(distance(rx(1), rx(2), bs(:, 1), bs(:, 2))));
a = azimuth(rx(1), rx(2), bs(:, 1), bs(:, 2));
z.n_kept = sum(keep, 1);
z.reach_km = max([d .* keep; zeros(1, C)], [], 1);
[p, c] = find(keep);
p = p(:);
c = c(:);
far = accumarray([[floor(a(p)); ceil(a(p))] + 1, [c; c]], [d(p); d(p)], [361 C], @max, 0);
deg = repmat((0:360).', 1, C);
[la, lo] = reckon(rx(1), rx(2), km2deg(max(far, 1)), deg);
z.polygon = cell(1, C);
for k = 1:C                                                   % a cell for each channel
    use = [true(360, 1); far(361, k) > 0];                    % 360 degrees only with a point between 359 and 360, as in part 2
    z.polygon{k} = [la(use, k), lo(use, k); la(1, k), lo(1, k)];
end
end
