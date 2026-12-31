function q = curvspace_app_rev2(app, p, N)
%CURVSPACE_APP_REV2 N points evenly spaced along a polyline, vectorized.
%   q = CURVSPACE_APP_REV2(app, p, N) returns N points (N-by-2 or N-by-3)
%   evenly spaced by straight-line distance along the polyline p (rows of
%   points), from its first point to its last. Same results as
%   curvspace_app (matlab_single_entry lib/ at 0e2928f), which walks the
%   polyline point by point; this one interpolates on cumulative length.
%   Distances are in p's own units (degrees for [lat lon]), as in the
%   original.
%
%   A polyline in several parts (NaN rows between them, as polyshape's
%   Vertices gives for several regions) is spaced along the parts only:
%   the gaps between parts count as zero length and get no points (red team
%   RT-07, 2026-12-21; rev2 drew a made-up segment across each gap).
%
%   Built-ins: vecnorm, cumsum, interp1, linspace. Repeated vertices are
%   dropped first, because interp1 needs increasing lengths.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    p (:, :) double
    N (1, 1) double {mustBeInteger, mustBePositive}
end
if ~ismember(size(p, 2), [2 3])
    error("p2p:Curvspace", "Number of dimensions should be 2 or 3.");
end
gap = any(isnan(p), 2);
part = cumsum(gap);                          % part number of each row
p = p(~gap, :);
part = part(~gap);
if isempty(p)
    error("p2p:Curvspace", "The polyline has no points.");
end
% ASSUMPTION: length is in the units of p. For [lat lon] in degrees, points are closer in km at high
% latitude
seg = vecnorm(diff(p, 1, 1), 2, 2);
seg(diff(part) ~= 0) = 0;                    % no length across a gap
keep = [true; seg > 0 | diff(part) ~= 0];    % keep each part's first vertex
p = p(keep, :);
part = part(keep);
seg = vecnorm(diff(p, 1, 1), 2, 2);
seg(diff(part) ~= 0) = 0;
s = [0; cumsum(seg)];
if N == 1 || s(end) == 0
    q = repmat(p(1, :), N, 1);
    return
end
target = linspace(0, s(end), N).';
q = zeros(N, size(p, 2));
for k = unique(part).'                       % a few parts at most
    rows = find(part == k);
    lo = s(rows(1));
    hi = s(rows(end));
    if k == part(end)
        take = target >= lo & target <= hi;
    else
        take = target >= lo & target < hi;
    end
    if isscalar(rows)
        q(take, :) = repmat(p(rows, :), nnz(take), 1);
    else
        q(take, :) = interp1(s(rows), p(rows, :), target(take), "linear");
    end
end
q(end, :) = p(end, :);
end
