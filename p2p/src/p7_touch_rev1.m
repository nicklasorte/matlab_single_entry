function hit = p7_touch_rev1(zones, areas, known)
%P7_TOUCH_REV1 Which zones overlap which areas, for many small areas.
%   hit = P7_TOUCH_REV1(zones, areas, known)
%     zones, areas  cell arrays of [lat lon] polygons, parts separated by NaN rows; an
%                   empty one overlaps nothing
%     known         sparse logical, areas by zones: pairs that are already a yes, such as a
%                   tract whose center is in the zone. They stay a yes and aren't tested
%   Returns a sparse logical matrix, areas by zones. Sharing only an edge isn't an overlap.
%   p4_zone_overlap_rev1 gives the same answer with the size of each overlap; this skips the
%   sizes and the known pairs, which are most of them for tracts.
%
%   Built-ins: polyshape, overlaps, in blocks of pairs.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    zones (:, 1) cell
    areas (:, 1) cell
    known (:, :) logical {mustBePairs(known, areas, zones)}
end
[lo, hi] = boxes(areas);
[zlo, zhi] = boxes(zones);
% Only pairs whose bounding boxes overlap get the polygon test
near = lo(:, 1) < zhi(:, 1).' & hi(:, 1) > zlo(:, 1).' & lo(:, 2) < zhi(:, 2).' & hi(:, 2) > zlo(:, 2).';
[a, z] = find(near & ~known);
a = a(:);
z = z(:);
w = warning("off", "MATLAB:polyshape:repairedBySimplify");    % closed rings and shared points are expected
restore = onCleanup(@() warning(w));
[used, ~, at] = unique(a);
P = repmat(polyshape, numel(used), 1);
for k = 1:numel(used)                                         % polyshape builds one shape a call
    P(k) = polyshape(areas{used(k)}(:, 2), areas{used(k)}(:, 1));
end
Z = repmat(polyshape, numel(zones), 1);
for k = unique(z).'
    Z(k) = polyshape(zones{k}(:, 2), zones{k}(:, 1));
end
yes = false(numel(a), 1);
for first = 1:20000:numel(a)                                  % blocks, for memory
    k = first:min(first + 19999, numel(a));
    yes(k) = overlaps(P(at(k)), Z(z(k)));
end
hit = known | sparse(a(yes), z(yes), true, numel(areas), numel(zones));
end

function [lo, hi] = boxes(c)
% Lowest and highest latitude and longitude of each shape
n = numel(c);
lo = inf(n, 2);
hi = -lo;
for k = 1:n
    if ~isempty(c{k})
        lo(k, :) = min(c{k}, [], 1);
        hi(k, :) = max(c{k}, [], 1);
    end
end
end

function mustBePairs(h, areas, zones)
% Stop when h isn't areas by zones
if ~isequal(size(h), [numel(areas), numel(zones)])
    error("p2p:Part7Inputs", "Expected areas by zones, %d by %d. Got %d by %d.", numel(areas), numel(zones), size(h, 1), size(h, 2));
end
end
