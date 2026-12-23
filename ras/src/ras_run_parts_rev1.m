function ras_run_parts_rev1(app, rev_folder, parallel_flag, workers, opts)
%RAS_RUN_PARTS_REV1 Parts 0, 1, and 2 on a radio astronomy Rev folder.
%   RAS_RUN_PARTS_REV1(app, rev_folder, parallel_flag, workers) runs the
%   7 GHz pipeline's parts unchanged, as
%   wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20 does, with
%   two grid steps of its own between parts 0 and 1:
%     part 0  grid points around each site
%     check   stops when the grid isn't around the site
%     land    drops grid points in the sea (land_only = yes)
%     part 1  ITM path loss from each grid point to each antenna
%     part 2  zones and population for each level, mitigation, and percentage
%   A rerun picks up where the last run stopped. Run one computer per Rev
%   folder: the land step isn't checked out the way the parts are.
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
sim_number = str2double(extractAfter(name, "Rev"));
cell_sim_data = load(fullfile(rev_folder, "cell_sim_data.mat")).cell_sim_data;
v = struct();
for f = ["FreqMHz", "grid_spacing", "tx_height_m", "bs_eirp_reductions", "sim_scale_factor", "tf_clutter"]
    v.(f) = load(fullfile(rev_folder, f + ".mat")).(f);
end
array_dist_pl = load(fullfile(rev_folder, name + "_array_dist_pl.mat")).array_dist_pl;
in = load(fullfile(rev_folder, "ras_inputs.mat")).ras_inputs;
labels = string(cell_sim_data(2:end, 1));

old_folder = pwd;                          % part 0 changes the current folder
restore = onCleanup(@() cd(old_folder));
cd(rev_folder)
old_stream = RandStream.setGlobalStream(RandStream("mt19937ar", Seed="shuffle"));   % as wrapper rev20: part 0 reseeds it
restore_stream = onCleanup(@() RandStream.setGlobalStream(old_stream));

part0_grid_pts_azi_pathloss_folders_rev13_custant(app, sim_number, v.tx_height_m, v.bs_eirp_reductions, v.grid_spacing, ...
    char(rev_folder), 0, cell_sim_data, array_dist_pl, v.sim_scale_factor, v.tf_clutter, v.FreqMHz, opts.tf_recalculate, 0)
check_grid(rev_folder, labels)
if in.Run.land_only == 1
    ras_land_filter_rev1(app, rev_folder, labels);
end
part1_calc_pathloss_clutter2108_dist_max64_rev17(app, rev_folder, parallel_flag, workers, cell_sim_data, 0, opts.tf_recalculate, 0)
part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(app, rev_folder, cell_sim_data, opts.tf_recalculate, 0, ...
    tf_plot=0, census_file=opts.census_file)
clear restore restore_stream
end

% ------------------------------------------------------------------------
function check_grid(rev_folder, labels)
% Part 0 clips its grid to the lower 48 states plus 50 km whenever any point
% falls inside, so a site outside them with a long radius keeps only its far
% points. The nearest point belongs one spacing out, or 1 km for a finer grid.
for k = 1:numel(labels)
    f = fullfile(rev_folder, labels(k), labels(k));
    bs = load(f + "_sim_array_list_bs.mat").sim_array_list_bs;
    rx = load(f + "_base_protection_pts.mat").base_protection_pts;
    spacing = load(f + "_site_spacing.mat").site_spacing.spacing_km;
    for p = 1:size(rx, 1)
        d = min(distance(rx(p, 1), rx(p, 2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km")));
        if isempty(d) || d > max(1, spacing) + spacing
            error("ras:Grid", "%s: no grid point near antenna %d. The grid is cut at the lower 48 states plus 50 km; " + ...
                "for a site outside them, lower max_radius_km until the circle doesn't reach the lower 48.", labels(k), p);
        end
    end
end
end
