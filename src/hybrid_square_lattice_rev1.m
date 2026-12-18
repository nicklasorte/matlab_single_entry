function pts = hybrid_square_lattice_rev1(border_bound, grid_spacing)
%HYBRID_SQUARE_LATTICE_REV1 Vectorized grid_points_app: edge points plus a lat/lon lattice inside a bound.
%   pts = HYBRID_SQUARE_LATTICE_REV1(border_bound, grid_spacing)
%   returns the same points as grid_points_app (lib), without its loops,
%   printing or app argument:
%     1. Edge points: the bound's outline (rmholes, as polyshape orders it,
%        closed), resampled at equal steps in degree space (curvspace_app),
%        ceil(outline length in km / grid_spacing) + 1 points.
%     2. Lattice: linspace over the bound's longitude and latitude ranges,
%        with the fewest columns (rows) whose step along the southern edge
%        (western edge) is at most grid_spacing (spherical distance,
%        deg2km), keeping the points inside the bound.
%   A one-row bound is returned as is. The edge points repeat the first
%   point at the end, as grid_points_app does.
%
%   Inputs
%     border_bound  [lat, lon] (degrees), one region, from hybrid_sim_area_rev1
%     grid_spacing  km
%
%   Output
%     pts  [lat, lon], edge points first, then lattice points
%
%   Built-ins: polyshape, rmholes, distance, deg2km, interp1, linspace,
%   meshgrid, isinterior.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    border_bound (:, 2) double {mustBeFinite}
    grid_spacing (1, 1) double {mustBePositive, mustBeFinite}
end

if size(border_bound, 1) == 1
    pts = border_bound;
    return
end
w = warning("off", "MATLAB:polyshape:repairedBySimplify");
restore = onCleanup(@() warning(w));
poly = polyshape(border_bound(:, 2), border_bound(:, 1));
edge = fliplr(rmholes(poly).Vertices);
edge = [edge; edge(1, :)];

% 1. Edge points (curvspace_app: equal steps in degrees along the outline)
seg_km = deg2km(distance(edge(1:end-1, 1), edge(1:end-1, 2), edge(2:end, 1), edge(2:end, 2)));
n_edge = ceil(sum(seg_km) / grid_spacing) + 1;
seg_deg = hypot(diff(edge(:, 1)), diff(edge(:, 2)));
s = [0; cumsum(seg_deg)];
keep = [true; seg_deg > 0];                      % interp1 needs distinct s
t = min((0:n_edge - 1).' * (s(end) / (n_edge - 1)), s(end));
edge_pts = interp1(s(keep), edge(keep, :), t);

% 2. Lattice
min_lon = min(edge(:, 2)); max_lon = max(edge(:, 2));
min_lat = min(edge(:, 1)); max_lat = max(edge(:, 1));
n_lon = local_count(@(n) deg2km(distance(min_lat, min_lon, min_lat, min_lon + (max_lon - min_lon) ./ (n - 1))), ...
    max_lon - min_lon, grid_spacing);
n_lat = local_count(@(n) deg2km(distance(min_lat, min_lon, min_lat + (max_lat - min_lat) ./ (n - 1), min_lon)), ...
    max_lat - min_lat, grid_spacing);
[lon_g, lat_g] = meshgrid(linspace(min_lon, max_lon, n_lon), linspace(min_lat, max_lat, n_lat));
lattice = [lat_g(:), lon_g(:)];
pts = [edge_pts; lattice(isinterior(poly, lattice(:, 2), lattice(:, 1)), :)];
end

function n = local_count(step_km, span_deg, grid_spacing)
% Fewest points n >= 2 with step_km(n) <= grid_spacing (the lib while loop).
% A great circle is no longer than the arc along a parallel, so n_max works.
n_max = ceil(deg2km(span_deg) / grid_spacing) + 2;
n_all = (2:n_max).';
n = n_all(find(step_km(n_all) <= grid_spacing, 1));
end
