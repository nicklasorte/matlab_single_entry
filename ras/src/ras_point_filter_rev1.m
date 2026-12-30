function bs = ras_point_filter_rev1(app, bs, info, tf_land, opts)
%RAS_POINT_FILTER_REV1 Part 0's point filter for radio astronomy: check the grid, then keep the points on land.
%   bs = RAS_POINT_FILTER_REV1(app, bs, info, tf_land) stops when the grid
%   isn't around the site, and with tf_land true drops the points in the sea
%   (ras_land_points_rev1). bs is sim_array_list_bs, and info is the struct of
%   part0_grid_site_rev1: label, base_protection_pts, and spacing_km. The
%   check comes first, because a site on the coast can lose its nearest
%   points to the sea.
%
%   Part 0 clips its grid to the lower 48 states plus 50 km whenever any point
%   falls inside, so a site outside them with a long radius keeps only its far
%   points. The nearest point belongs one spacing out, or 1 km for a finer grid.
%
%   Name-value option
%     elevation_fn  passed to ras_land_points_rev1; for tests
%
%   Errors: ras:Grid, ras:Land.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    bs (:, :) double
    info (1, 1) struct
    tf_land (1, 1) logical
    opts.elevation_fn (1, 1) function_handle = @itm_terrain_elevation_rev1
end
rx = info.base_protection_pts;
for p = 1:size(rx, 1)
    d = min(distance(rx(p, 1), rx(p, 2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km")));
    if isempty(d) || d > max(1, info.spacing_km) + info.spacing_km
        error("ras:Grid", "%s: no grid point near antenna %d. The grid is cut at the lower 48 states plus 50 km; " + ...
            "for a site outside them, lower max_radius_km until the circle doesn't reach the lower 48.", info.label, p);
    end
end
if tf_land
    bs = ras_land_points_rev1(app, bs, info.label, elevation_fn=opts.elevation_fn);
end
end
