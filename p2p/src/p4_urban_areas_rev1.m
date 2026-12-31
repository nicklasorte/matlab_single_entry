function u = p4_urban_areas_rev1(zones, c, tz, ua_test, tf_share)
%P4_URBAN_AREAS_REV1 Which urban areas each zone counts for, by tract center or by boundary.
%   u = P4_URBAN_AREAS_REV1(zones, c, tz, ua_test)
%   u = P4_URBAN_AREAS_REV1(zones, c, tz, ua_test, true)
%     zones    cell of [lat lon] polygons, one for each zone
%     c        census struct (p4_load_census_rev1). "boundary" also needs
%              ua_boundary (p7_boundaries_rev1)
%     tz       tracts by zones: the tract's center is in the zone (s5_tract_zone_rev1)
%     ua_test  "center": a zone counts when it holds the center of at least one of
%              the area's tracts. "boundary": when it overlaps the area at all
%     tf_share true also finds the size of each overlap, which is slower (false)
%
%   u, a struct with one row per urban area:
%     areas    table with name, number, and the published 2020 population. "center"
%              lists only the areas that hold a tract center; "boundary" lists all
%     hit      sparse logical, areas by zones
%     tracts, people  areas by zones: tract centers in the zone, and their people.
%              An overlap at the edge can hold none
%     share    areas by zones: share of the area inside the zone, 0 to 1. NaN for each
%              hit with "center", which doesn't use the boundary, and without tf_share
%
%   Errors: p2p:UrbanAreas. Built-ins: ismember, sparse, find.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    zones (:, 1) cell
    c (1, 1) struct
    tz {mustBeNumericOrLogical, mustMatchZones(tz, zones)}
    ua_test (1, 1) string {mustBeMember(ua_test, ["center", "boundary"])}
    tf_share (1, 1) logical = false
end
[u.tracts, u.people] = p4_members_in_zone_rev1(c.ua, c.tracts(:, 1), c.tracts(:, 4), tz);
if ua_test == "center"
    u.areas = area_table(c.ua, 14);
    u.hit = u.tracts > 0;
    u.share = no_share(u.hit);
    return
end
if ~isfield(c, "ua_boundary")
    error("p2p:UrbanAreas", "The census struct has no ua_boundary: call p7_boundaries_rev1 first.");
end
u.areas = area_table(c.ua_boundary, 4);
if tf_share
    u.share = p4_zone_overlap_rev1(zones, c.ua_boundary(:, 3));
    u.hit = u.share > 0;
else
    m = height(u.areas);
    n = numel(zones);
    u.hit = p7_touch_rev1(zones, c.ua_boundary(:, 3), sparse([], [], false(0, 1), m, n));
    u.share = no_share(u.hit);
end
% The boundary list can hold small areas with no tract center: their counts stay 0
[found, at] = ismember(cell2mat(c.ua(:, 2)), u.areas.number);
if ~all(found)
    error("p2p:UrbanAreas", "%d urban area(s) have tracts and no boundary.", nnz(~found));
end
place = sparse(at, 1:numel(at), 1, height(u.areas), numel(at));
u.tracts = place * double(u.tracts);
u.people = place * double(u.people);
end

function s = no_share(hit)
% NaN at each hit
[a, z] = find(hit);
s = sparse(a, z, NaN, size(hit, 1), size(hit, 2));
end

function T = area_table(cells, pop_col)
% Name, number, and population of each area
T = table(string(cells(:, 1)), cell2mat(cells(:, 2)), cell2mat(cells(:, pop_col)), VariableNames=["name", "number", "population"]);
end

function mustMatchZones(tz, zones)
if size(tz, 2) ~= numel(zones)
    error("p2p:UrbanAreas", "tz has %d columns, and there are %d zones.", size(tz, 2), numel(zones));
end
end
