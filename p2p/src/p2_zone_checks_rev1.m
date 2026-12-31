function c = p2_zone_checks_rev1(zone, rx_pts)
%P2_ZONE_CHECKS_REV1 Zone validity checks from PLAN.md step 3 (P2-12).
%   c = P2_ZONE_CHECKS_REV1(zone, rx_pts) for a closed zone [lat lon] and
%   receive points [lat lon ...] returns:
%     c.simple       true if the polygon doesn't cross itself (issimplified)
%     c.contains_rx  true if every receive point is inside or on the zone
%   An empty zone gives false for both. Part 2 records these; a failed
%   check warns and doesn't stop the location (PLAN_part2.md).
%
%   Built-ins: polyshape (Simplify false, so a crossing isn't repaired
%   away before the check), issimplified, isinterior.

arguments
    zone (:, :) double {mustBeLatLon(zone)}
    rx_pts (:, :) double {mustBeNonempty, mustBeLatLon(rx_pts)}
end
c = struct(simple=false, contains_rx=false);
if isempty(zone)
    return
end
raw = polyshape(zone(:, 2), zone(:, 1), Simplify=false);
c.simple = issimplified(raw);
w = warning("off", "all");
restore = onCleanup(@() warning(w));
p = polyshape(zone(:, 2), zone(:, 1));
c.contains_rx = all(isinterior(p, rx_pts(:, 2), rx_pts(:, 1)));
end

function mustBeLatLon(p)
% Two columns or more, latitude and then longitude. An empty zone passes
if ~isempty(p) && size(p, 2) < 2
    error("p2p:Part2Inputs", "Expected rows of [lat lon]. Got %d column(s).", size(p, 2));
end
end
