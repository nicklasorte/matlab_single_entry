function share = p7_share_rev1(zones, areas, hit)
%P7_SHARE_REV1 Share of each area's land inside any of its zones.
%   share = P7_SHARE_REV1(zones, areas, hit)
%     zones, areas  cell arrays of [lat lon] polygons
%     hit           areas by zones: the zones to count for each area
%   Returns a column, 0 to 1. Zones that overlap each other count once. An area with no
%   zone is 0. An area with no polygon is NaN.
%   Shares are measured on longitude and the sine of latitude, an equal-area projection.
%   Built-ins: polyshape, subtract, area. union was considered: taking each zone away in
%   turn stops at the first zone that covers the area, which matters for 85,000 tracts.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    zones (:, 1) cell
    areas (:, 1) cell
    hit (:, :) {mustBeNumericOrLogical, mustBePairs(hit, areas, zones)}
end
w = warning("off", "MATLAB:polyshape:repairedBySimplify");    % closed rings and shared points are expected
restore = onCleanup(@() warning(w));
Z = repmat(polyshape, numel(zones), 1);
for k = find(any(hit, 1))
    Z(k) = equal_area(zones{k});
end
share = zeros(numel(areas), 1);
for k = find(any(hit, 2)).'                                   % each area has its own zones
    P = equal_area(areas{k});
    left = P;
    for z = find(hit(k, :))
        left = subtract(left, Z(z));
        if left.NumRegions == 0
            break
        end
    end
    % OUTPUT: share of the area inside at least one of its zones, 0 to 1. Overlapping zones count once
    share(k) = 1 - area(left) / area(P);
end
share(cellfun(@isempty, areas)) = NaN;
end

function p = equal_area(b)
% EQ: x = longitude (deg), y = (180/pi)*sin(latitude). Equal areas on a sphere are equal in this
% plane
if isempty(b)
    p = polyshape;
else
    p = polyshape(b(:, 2), rad2deg(sind(b(:, 1))));
end
end

function mustBePairs(h, areas, zones)
% Stop when h isn't areas by zones
if ~isequal(size(h), [numel(areas), numel(zones)])
    error("p2p:Part7Inputs", "Expected areas by zones, %d by %d. Got %d by %d.", numel(areas), numel(zones), size(h, 1), size(h, 2));
end
end
