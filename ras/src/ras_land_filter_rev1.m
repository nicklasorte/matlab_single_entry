function n_dropped = ras_land_filter_rev1(app, rev_folder, labels, opts)
%RAS_LAND_FILTER_REV1 Drop part 0's grid points that fall in the sea.
%   n_dropped = RAS_LAND_FILTER_REV1(app, rev_folder, labels) reads each
%   site's <label>_sim_array_list_bs.mat, looks up the terrain under each
%   point (the tiles part 1 uses), drops the points in the sea, renumbers
%   the rest, and saves the file. Run it between parts 0 and 1. Running it
%   again changes nothing.
%
%   Part 0 clips its grid to the lower 48 states plus 50 km, and not at all
%   for a site elsewhere, so without this a Hawaii site gets towers in the
%   ocean.
%
%   Sea means itm_terrain_elevation_rev1 found no elevation there (source
%   code 0, which it allows only for water) or the elevation is exactly 0 m,
%   as the terrain tiles store sea. Lakes have an elevation and stay.
%
%   Name-value option
%     elevation_fn  @(lat, lon) returning [elevation_m, info]; for tests
%
%   Errors: ras:Land (no point left).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string {mustBeFolder}
    labels (:, 1) string
    opts.elevation_fn (1, 1) function_handle = @itm_terrain_elevation_rev1
end
n_dropped = zeros(numel(labels), 1);
for k = 1:numel(labels)
    file = fullfile(rev_folder, labels(k), labels(k) + "_sim_array_list_bs.mat");
    sim_array_list_bs = load(file, "sim_array_list_bs").sim_array_list_bs;
    [z, info] = feval(opts.elevation_fn, sim_array_list_bs(:, 1), sim_array_list_bs(:, 2));
    sea = info.source_code(:) == 0 | z(:) == 0;
    n_dropped(k) = nnz(sea);
    if all(sea)
        error("ras:Land", "%s: every grid point is in the sea; check the coordinates.", labels(k));
    end
    if n_dropped(k) > 0
        sim_array_list_bs = sim_array_list_bs(~sea, :);
        sim_array_list_bs(:, 5) = 1:size(sim_array_list_bs, 1);
        ras_save_grid_rev1(file, sim_array_list_bs);
    end
    p2p_trace_rev1(app, labels(k) + ": " + n_dropped(k) + " points in the sea dropped, " + size(sim_array_list_bs, 1) + " left");
end
end
