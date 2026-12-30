function ras_run_parts_rev1(app, rev_folder, parallel_flag, workers, opts)
%RAS_RUN_PARTS_REV1 Parts 0, 1, and 2 on a radio astronomy Rev folder.
%   RAS_RUN_PARTS_REV1(app, rev_folder, parallel_flag, workers) runs the
%   7 GHz pipeline's parts unchanged, as
%   wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20 does, with
%   two grid steps of its own inside part 0 (ras_point_filter_rev1):
%     part 0  grid points around each site
%     check   stops when the grid isn't around the site
%     land    drops grid points in the sea (land_only = yes)
%     part 1  ITM path loss from each grid point to each antenna
%     part 2  zones and population for each level, mitigation, and percentage
%   A rerun picks up where the last run stopped. After you add terrain
%   tiles, use tf_recalculate 1: a finished site keeps its points.
%   Errors: ras:Grid (the lower-48 clip took the points near a site).
%
%   Name-value options
%     tf_recalculate  1 recomputes everything (default 0)
%     census_file     passed to part 2 ("" finds it on the path)
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string {mustBeFolder}
    parallel_flag (1, 1) double {mustBeMember(parallel_flag, [0 1])}
    workers (1, 1) double {mustBePositive, mustBeInteger}
    opts.tf_recalculate (1, 1) double {mustBeMember(opts.tf_recalculate, [0 1])} = 0
    opts.census_file (1, 1) string = ""
end
rev_folder = strip(rev_folder, "right", filesep);
[~, name] = fileparts(rev_folder);
cell_sim_data = load(fullfile(rev_folder, "cell_sim_data.mat")).cell_sim_data;
v = struct();
for f = ["FreqMHz", "grid_spacing", "tx_height_m", "bs_eirp_reductions", "sim_scale_factor", "tf_clutter"]
    v.(f) = load(fullfile(rev_folder, f + ".mat")).(f);
end
array_dist_pl = load(fullfile(rev_folder, name + "_array_dist_pl.mat")).array_dist_pl;
in = load(fullfile(rev_folder, "ras_inputs.mat")).ras_inputs;

old_folder = cd(rev_folder);
restore = onCleanup(@() cd(old_folder));
% The sea points go before part 0 marks a site as finished, so another
% server's part 1 never starts from the unfiltered grid
tf_land = in.Run.land_only == 1;
points_fn = @(a, bs, info) ras_point_filter_rev1(a, bs, info, tf_land);
points_sha = "land " + tf_land + " " + part0_code_sha256_rev1(fileparts(mfilename("fullpath")), ["ras_land_points_rev1"; "ras_point_filter_rev1"]);
try
    part0_sim_points_rev15(app, rev_folder, cell_sim_data, table(), array_dist_pl=array_dist_pl, ...
        rev_inputs=part0_rev_inputs_rev1(app, rev_folder, v), point_filter_fn=points_fn, point_filter_sha=points_sha, tf_recalc=opts.tf_recalculate);
catch e
    if ~isempty(e.cause)                   % the first site's identifier, and a message that names every failed site
        throw(addCause(MException(e.cause{1}.identifier, "%s", e.message), e.cause{1}))
    end
    rethrow(e)
end
part1_calc_pathloss_clutter2108_dist_max64_rev18(app, rev_folder, parallel_flag, workers, cell_sim_data, 0, opts.tf_recalculate, 0)
part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(app, rev_folder, cell_sim_data, opts.tf_recalculate, 0, ...
    tf_plot=0, census_file=opts.census_file)
clear restore
end
