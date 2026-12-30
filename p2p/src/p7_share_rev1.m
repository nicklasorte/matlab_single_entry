function share = p7_share_rev1(zones, areas, hit)
%P7_SHARE_REV1 Share of each area's land inside any of its zones.
%   share = P7_SHARE_REV1(zones, areas, hit)
%     zones, areas  cell arrays of [lat lon] polygons
%     hit           areas by zones: the zones to count for each area
%   Returns a column, 0 to 1. Zones that overlap each other count once. An area with no
%   zone is 0.
%   Shares are measured on longitude and the sine of latitude, an equal-area projection.
%   Built-ins: polyshape, union, intersect, area.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    zones (:, 1) cell
    areas (:, 1) cell
    hit (:, :)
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
    share(k) = min(1, area(intersect(P, union(Z(hit(k, :) > 0)))) / area(P));   % 1 + 1e-9 is roundoff
end
end

function p = equal_area(b)
if isempty(b)
    p = polyshape;
else
    p = polyshape(b(:, 2), rad2deg(sind(b(:, 1))));
end
end
