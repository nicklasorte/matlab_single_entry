function z = p2_radial_zones_rev1(rx, bs, margin_db, offset_db, grid_km, step_km)
%P2_RADIAL_ZONES_REV1 One receive point's radial zones for a list of offsets, with thinned directions filled.
%   z = P2_RADIAL_ZONES_REV1(rx, bs, margin_db, offset_db, grid_km)
%     rx         [lat lon] of the receive point
%     bs         N by 2 or more: every simulated point, exceeding or not
%     margin_db  N by 1: margin at each (p2_margin_rev1)
%     offset_db  1 by C: subtracted from the margin (a mitigation, or a 5G
%                channel's offset)
%     grid_km    the site's grid spacing
%     step_km    optional, 1: distances are rounded up to a multiple of it, and
%                it is the shortest one. "km" below means one step. Under 1 km,
%                distance is on the ellipsoid, as the grid's is, so that a point
%                0.1 km out isn't rounded up to 0.2
%   Fields
%     n_kept, reach_km  1 by C: points with margin - offset >= 0, and the farthest
%                       one (km, rounded up; 0 for none)
%     filled            1 by C: directions that the fill made longer
%     polygon           1 by C cell of [lat lon], closed: 360 directions, filled
%     polygon_unfilled  the same without the fill, for comparison
%   A direction's distance is its farthest exceeding point, rounded up to a km, at
%   least 1 km. A point counts for the whole degrees on both sides of it
%   (radial_bound_rev2).
%
%   Fill (Nick, 2026-12-25). Part 0 thins its lines near the receiver
%   (hybrid_thin_radials_rev1), so many directions have no point close in. Without a
%   fill, such a direction drops to 1 km when the zone ends before its line starts,
%   although the directions beside it reach much farther. Here, directions are taken in
%   the order of how close their line starts. Each one is at least as long as its two
%   nearest neighbors that start closer give (interpolated on the log of distance),
%   but never longer than the start of its own line, where the simulation takes over.
%   A direction that was
%   simulated close in and doesn't exceed keeps its 1 km.
%   Thinning ends where 1 degree is one grid step wide (57.3 grid steps). A line that
%   starts farther out, or no line, is where the grid was cut (outside the US), so
%   it isn't filled.
%   Check on 70 receivers of a 1 km run, thinned again as if the grid were 5 km: the
%   filled area was 0.92 to 1.02 of the 1 km run's for zones with a radius over 4 grid
%   steps (0.19 to 0.34 with no fill). It was 1.15 at 2 to 4 steps, 1.5 at 1 to 2, and
%   2 under 1, so zones of a few grid steps come out too large.
%
%   Built-ins: distance, azimuth, accumarray over direction and offset, interp1,
%   reckon. The loop is over the few distances at which lines start.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rx (1, 2) double {mustBeFinite}
    bs (:, :) double {mustBeFinite}
    margin_db (:, 1) double {mustMatchRows(margin_db, bs)}
    offset_db (1, :) double {mustBeFinite}
    grid_km (1, 1) double {mustBePositive, mustBeFinite}
    step_km (1, 1) double {mustBePositive, mustBeFinite} = 1
end
C = numel(offset_db);
if step_km == 1
    % ASSUMPTION: distances are rounded up to a whole km, so a radial zone reaches up to 1 km past its
    % last point
    d = ceil(deg2km(distance(rx(1), rx(2), bs(:, 1), bs(:, 2))));
else
    d = step_km*ceil(distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"))/step_km - 1e-4);
end
a = azimuth(rx(1), rx(2), bs(:, 1), bs(:, 2));
bin = 1 + mod([floor(a); ceil(a)], 360);                      % 360 degrees is 0
% EQ: a grid point is in the zone when margin (dB) - offset (dB) is 0 or more
keep = margin_db - offset_db >= 0;                            % points by offsets
z.n_kept = sum(keep, 1);
z.reach_km = max([d .* keep; zeros(1, C)], [], 1);
[p, c] = find(keep);
p = p(:);
c = c(:);
far = accumarray([bin(p), c; bin(p + numel(a)), c], [d(p); d(p)], [360 C], @max, step_km);
far = max(far, step_km);
start = accumarray(bin, [d; d], [360 1], @min, Inf);          % where each direction's points begin

long = far;
% 57.3 is 180/pi: past 57.3 grid steps, radials that are 1 deg apart are a full step apart, so none
% is thinned
last = 57.3*grid_km + step_km;
at = unique(start(start <= last)).';
for s = at(2:end)                                             % lines that start at the first distance need no fill
    known = find(start < s);
    if isscalar(known)
        between = repmat(long(known, :), nnz(start == s), 1);
    else
        % ASSUMPTION: a thinned direction takes its reach from its neighbors, by linear interpolation in
        % log(distance)
        between = interp1([known - 360; known; known + 360], log(repmat(long(known, :), 3, 1)), find(start == s));
        between = exp(reshape(between, [], C));
    end
    long(start == s, :) = max(far(start == s, :), min(s, step_km*ceil(between/step_km - 1e-6)));
end
z.filled = sum(long > far, 1);
z.polygon = outline(rx, long);
z.polygon_unfilled = outline(rx, far);
end

function p = outline(rx, km)
% A closed [lat lon] polygon for each column of distances
[la, lo] = reckon(rx(1), rx(2), km2deg(km), repmat((0:359).', 1, size(km, 2)));
p = cell(1, size(km, 2));
for k = 1:size(km, 2)                                         % a cell for each offset
    p{k} = [la(:, k), lo(:, k); la(1, k), lo(1, k)];
end
end

function mustMatchRows(a, b)
% Stop when a doesn't have one row for each sim point of b. A shorter one would be used without an error
if size(a, 1) ~= size(b, 1)
    error("p2p:Part2Inputs", "Expected one margin for each sim point: %d. Got %d.", size(b, 1), size(a, 1));
end
end
