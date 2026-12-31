function [pop, geoids, inside] = p2_zone_population_rev1(zone, lat, lon, tract_pop, tract_geoid)
%P2_ZONE_POPULATION_REV1 Population of census tracts whose center is in a zone.
%   [pop, geoids, inside] = P2_ZONE_POPULATION_REV1(zone, lat, lon, tract_pop, tract_geoid)
%     zone         closed [lat lon] polygon, or empty
%     lat, lon     tract centers (the census file's internal points)
%     tract_pop    tract population; tract_geoid tract geo IDs
%   A center on the zone's edge counts as inside (Nick, 2026-12-20);
%   rev15 left out a center exactly on the bounding box edge
%   (find_points_inside_contour_two_step). Returns the total population,
%   the geo IDs in tract order, and a logical mask over the tracts.
%
%   Built-ins: a bounding-box cut, then polyshape and isinterior on every
%   remaining center at once (rev15 called inpolygon one point at a time).

arguments
    zone (:, :) double
    lat (:, 1) double
    lon (:, 1) double {mustMatchRows(lon, lat)}
    tract_pop (:, 1) double {mustMatchRows(tract_pop, lat)}
    tract_geoid (:, 1) double {mustMatchRows(tract_geoid, lat)}
end
inside = false(size(lat));
if ~isempty(zone)
    box = lat >= min(zone(:, 1)) & lat <= max(zone(:, 1)) & lon >= min(zone(:, 2)) & lon <= max(zone(:, 2));
    w = warning("off", "all");                          % polyshape repair messages
    restore = onCleanup(@() warning(w));
    % ASSUMPTION: zone edges are straight lines in latitude and longitude
    p = polyshape(zone(:, 2), zone(:, 1));
    if any(box)                                         % isinterior errors on zero query points
        % ASSUMPTION: a tract counts, with all its people, when the zone holds its centroid
        inside(box) = isinterior(p, lon(box), lat(box));
    end
end
pop = sum(tract_pop(inside));
geoids = tract_geoid(inside);
end

function mustMatchRows(a, b)
% Stop when a doesn't have one row for each tract of b. A shorter one would be used without an error
if size(a, 1) ~= size(b, 1)
    error("p2p:Part2Inputs", "Expected one value for each tract: %d. Got %d.", size(b, 1), size(a, 1));
end
end
