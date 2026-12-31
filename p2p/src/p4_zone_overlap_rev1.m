function share = p4_zone_overlap_rev1(zones, areas)
%P4_ZONE_OVERLAP_REV1 Share of each area that each zone covers, from the boundaries.
%   share = P4_ZONE_OVERLAP_REV1(zones, areas)
%     zones, areas  cell arrays of [lat lon] polygons, parts separated by NaN
%                   rows; an empty zone covers nothing
%   Returns a sparse matrix, areas by zones: the part of the area inside the
%   zone, over 0 to 1. share > 0 means "intersects". Sharing only an edge isn't an
%   overlap, and neither is a sliver too thin for polyshape (about 1e-9 degrees).
%   A zone that crosses longitude 180 is an error (p2p:Part4Inputs).
%   (Nick, 2026-12-25: PEAs use the PEA's area, not tract centroids.)
%   Areas are compared in degrees, so a share over a tall area is approximate;
%   whether they intersect isn't affected.
%
%   Built-ins: polyshape, boundingbox, overlaps, intersect, area. overlaps and
%   intersect take all pairs at once; the box cut leaves only the pairs that can
%   meet. polyshape builds one shape a call, so shapes() has the only loop.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    zones (:, 1) cell
    areas (:, 1) cell
end
if any(cellfun(@(z) ~isempty(z) && any(abs(diff(z(:, 2))) > 180), zones))
    error("p2p:Part4Inputs", "A zone crosses longitude 180, which this overlap test can't handle.");
end
[P, B] = shapes(areas);
[Z, X] = shapes(zones);
% Every area and zone whose boxes overlap, then one test for each pair
[a, z] = find(B(:, 1) < X(:, 2).' & B(:, 2) > X(:, 1).' & B(:, 3) < X(:, 4).' & B(:, 4) > X(:, 3).');
a = a(:);
z = z(:);
% ASSUMPTION: any overlap counts as an encumbrance, however small
hit = reshape(overlaps(P(a), Z(z)), [], 1);
a = a(hit);
z = z(hit);
part = reshape(area(intersect(P(a), Z(z))), [], 1);
size_of = reshape(area(P), [], 1);
% OUTPUT: overlap area / area of the shape, areas by zones. ASSUMPTION: both are in square degrees,
% so the share is not exact over a large area
share = sparse(a, z, max(part ./ size_of(a), realmin), numel(P), numel(Z));   % realmin keeps an overlap whose area rounds to 0
end

function [P, box] = shapes(c)
% polyshapes (x is longitude) and their boxes: lon min, max, lat min, max
n = numel(c);
P = repmat(polyshape, n, 1);
box = repmat([Inf -Inf Inf -Inf], n, 1);
w = warning("off", "MATLAB:polyshape:repairedBySimplify");    % closed rings and shared points are expected
restore = onCleanup(@() warning(w));
for k = 1:n
    if ~isempty(c{k})
        P(k) = polyshape(c{k}(:, 2), c{k}(:, 1));
    end
    if area(P(k)) > 0
        [x, y] = boundingbox(P(k));
        box(k, :) = [x, y];
    end
end
end
