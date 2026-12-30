function [bs, n_dropped] = ras_land_points_rev1(app, bs, label, opts)
%RAS_LAND_POINTS_REV1 A grid without its points in the sea.
%   [bs, n_dropped] = RAS_LAND_POINTS_REV1(app, bs, label) looks up the
%   terrain under each point of sim_array_list_bs (the tiles part 1 uses),
%   drops the points in the sea, and renumbers the rest (column 5). See
%   ras_land_filter_rev1 for what counts as sea.
%
%   Name-value option
%     elevation_fn  @(lat, lon) returning [elevation_m, info]; for tests
%
%   Errors: ras:Land (no point left).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    bs (:, :) double
    label (1, 1) string
    opts.elevation_fn (1, 1) function_handle = @itm_terrain_elevation_rev1
end
[z, info] = feval(opts.elevation_fn, bs(:, 1), bs(:, 2));
sea = info.source_code(:) == 0 | z(:) == 0;
n_dropped = nnz(sea);
if all(sea)
    error("ras:Land", "%s: every grid point is in the sea; check the coordinates.", label);
end
if n_dropped > 0
    bs = bs(~sea, :);
    bs(:, 5) = 1:size(bs, 1);
end
p2p_trace_rev1(app, label + ": " + n_dropped + " points in the sea dropped, " + size(bs, 1) + " left");
end
