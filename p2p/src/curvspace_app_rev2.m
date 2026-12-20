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
seg = vecnorm(diff(p, 1, 1), 2, 2);
keep = [true; seg > 0];
p = p(keep, :);
s = [0; cumsum(seg(seg > 0))];
if N == 1 || isscalar(s)
    q = repmat(p(1, :), N, 1);
    return
end
target = linspace(0, s(end), N).';
q = interp1(s, p, target, "linear");
q(end, :) = p(end, :);
end
