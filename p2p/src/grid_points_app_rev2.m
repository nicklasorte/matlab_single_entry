function filter_pts50 = grid_points_app_rev2(app, dpa_bound, step_size)
%GRID_POINTS_APP_REV2 Square grid inside a polygon plus its edge points, vectorized.
%   filter_pts50 = GRID_POINTS_APP_REV2(app, dpa_bound, step_size) returns
%   [lat lon] rows: points every step_size km along the polygon's edge,
%   then the points of a lat/lon grid (spacing at most step_size km) that
%   fall inside it. Same results as grid_points_app (matlab_single_entry
%   lib/ at 0e2928f), without its loops:
%     edge length    distance on all edge segments at once
%     grid spacing   the first number of grid lines whose spacing is at
%                    most step_size, found over a vector of candidates
%     inside test    one isinterior call for every grid point
%   A single row is returned as is; an all-NaN input returns NaN(1,2).
%
%   Built-ins: polyshape, rmholes, distance, deg2km, linspace, meshgrid,
%   isinterior. Edge points: curvspace_app_rev2.

arguments
    app
    dpa_bound (:, 2) double
    step_size (1, 1) double {mustBePositive}
end
if all(isnan(dpa_bound), "all")
    filter_pts50 = NaN(1, 2);
    return
end
if size(dpa_bound, 1) == 1                 % a point
    filter_pts50 = dpa_bound;
    return
end
dpa_poly = polyshape(dpa_bound(:, 2), dpa_bound(:, 1));
no_holes_dpa_poly = rmholes(dpa_poly);
border = fliplr(no_holes_dpa_poly.Vertices);
border = [border; border(1, :)];           % close it

seg_km = deg2km(distance(border(1:end-1, 1), border(1:end-1, 2), border(2:end, 1), border(2:end, 2)));
line_steps = ceil(sum(seg_km, "omitnan")/step_size) + 1;
dpa_edge_pt = curvspace_app_rev2(app, border, line_steps);

minx = min(border(:, 2)); maxx = max(border(:, 2));
miny = min(border(:, 1)); maxy = max(border(:, 1));
x_array = grid_line_positions(minx, maxx, step_size, @(a, b) deg2km(distance(miny, a, miny, b)));
y_array = grid_line_positions(miny, maxy, step_size, @(a, b) deg2km(distance(a, minx, b, minx)));
[x_grid, y_grid] = meshgrid(x_array, y_array);
sample_pts = [y_grid(:), x_grid(:)];
tf_inside = isinterior(dpa_poly, sample_pts(:, 2), sample_pts(:, 1));
filter_pts50 = [dpa_edge_pt; sample_pts(tf_inside, :)];
end

function positions = grid_line_positions(lo, hi, step_size, step_km)
% First n >= 2 with step_km(first two of linspace(lo, hi, n)) <= step_size,
% as the original's while loop finds it. Candidates are tested a block at
% a time; the block doubles until one passes.
n_max = 64;
while true
    n = (2:n_max).';
    second = lo + (hi - lo)./(n - 1);
    first_ok = find(step_km(lo, second) <= step_size, 1);
    if ~isempty(first_ok)
        positions = linspace(lo, hi, n(first_ok));
        return
    end
    n_max = 2*n_max;
end
end
