function tract_zone = s5_tract_zone_rev1(polygons, lat, lon)
%S5_TRACT_ZONE_REV1 Which zones cover each census tract center (step 5).
%   tract_zone = S5_TRACT_ZONE_REV1(polygons, lat, lon)
%     polygons   cell array, one [lat lon] polygon per zone; rings of a
%                zone in several pieces are separated by a NaN row; an
%                empty polygon is a zone that covers nothing
%     lat, lon   tract centers (the census file's internal points)
%   Returns a sparse logical matrix, tracts by zones. A center on a zone's
%   edge counts as inside (Nick, 2026-12-20), through the same helper part 2
%   uses (p2_zone_population_rev1), so steps 2 and 5 count tracts alike.
%
%   Built-ins: sparse for the many-to-many result; the per-zone test is
%   polyshape and isinterior after a bounding-box cut (in the helper).

arguments
    polygons cell
    lat (:, 1) double
    lon (:, 1) double {mustBeEqualSize(lon, lat)}
end
n = numel(lat);
z = numel(polygons);
rows = cell(z, 1);
cols = cell(z, 1);
none = zeros(n, 1);
for k = 1:z
    zone = polygons{k};
    if ~isempty(zone) && size(zone, 2) ~= 2
        error("p2p:Step5Inputs", "Zone %d is not an N-by-2 [lat lon] polygon.", k);
    end
    [~, ~, inside] = p2_zone_population_rev1(zone, lat, lon, none, none);
    rows{k} = find(inside);
    cols{k} = repmat(k, numel(rows{k}), 1);
end
tract_zone = sparse(vertcat(rows{:}, zeros(0, 1)), vertcat(cols{:}, zeros(0, 1)), true, n, z);
end

function mustBeEqualSize(a, b)
% Stop when the two inputs have different lengths
if numel(a) ~= numel(b)
    error("p2p:Step5Inputs", "lat and lon must have the same number of tracts.");
end
end
