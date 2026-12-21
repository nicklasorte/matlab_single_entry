function p2p_run_part0_rev1(app, rev_folder, tf_server_status, tf_recalc, tf_plot_part0)
%P2P_RUN_PART0_REV1 Run only part 0 (grid points) of the rev19 wrapper on a Rev folder.
%   P2P_RUN_PART0_REV1(app, rev_folder) loads the Rev folder's run values
%   the way wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev19 does,
%   then calls part0_grid_pts_azi_pathloss_folders_rev13_custant. Use it
%   where part 1 can't run: part 1 needs SEADLib.dll and USGS terrain on
%   C:\USGS (Windows). Each location folder then holds its threshold,
%   antenna pattern, keyhole, buffer, and grid points (sim_array_list_bs).
%
%   P2P_RUN_PART0_REV1(app, rev_folder, tf_server_status, tf_recalc)
%   passes tf_server_status (default 0) and tf_recalc (default 0; 1
%   recomputes every location from scratch) to part 0.
%
%   P2P_RUN_PART0_REV1(app, rev_folder, tf_server_status, tf_recalc,
%   tf_plot_part0) also saves part 0's figures when tf_plot_part0 is 1
%   (default 0).
%
%   The wrapper's loaders read from the current folder, so this function
%   changes to rev_folder and changes back when it returns or fails.
%
%   Errors: p2p:RunPart0 (rev_folder missing), and part 0's errors.

arguments
    app
    rev_folder (1, 1) string
    tf_server_status (1, 1) double = 0
    tf_recalc (1, 1) double {mustBeMember(tf_recalc, [0 1])} = 0
    tf_plot_part0 (1, 1) double {mustBeMember(tf_plot_part0, [0 1])} = 0
end
if ~isfolder(rev_folder)
    error("p2p:RunPart0", "Rev folder not found: %s", rev_folder);
end

old_folder = cd(rev_folder);
restore = onCleanup(@() cd(old_folder));

% Same loads as the wrapper, in its order
[~] = load_data_reliability(app);
[FreqMHz] = load_data_FreqMHz(app);
[grid_spacing] = load_data_grid_spacing(app);
[tx_height_m] = load_data_tx_height_m(app);
[bs_eirp_reductions] = load_data_bs_eirp_reductions(app);
[sim_number] = get_rev_folder_number(app, char(rev_folder));
[cell_sim_data] = load_data_cell_sim_data(app);
[sim_scale_factor] = load_data_sim_scale_factor(app);
[tf_clutter] = load_data_tf_clutter(app);
array_dist_pl = load(strcat('Rev', num2str(sim_number), '_array_dist_pl.mat'), 'array_dist_pl').array_dist_pl;

% Part 0 rev13 reseeds the global stream with reset(..., seed), which
% errors on a worker (batch job or pool), whose global stream has
% NumStreams > 1: make the global stream a single mt19937ar stream first
RandStream.setGlobalStream(RandStream("mt19937ar", Seed="shuffle"));
part0_grid_pts_azi_pathloss_folders_rev13_custant(app, sim_number, tx_height_m, bs_eirp_reductions, ...
    grid_spacing, char(rev_folder), tf_server_status, cell_sim_data, array_dist_pl, sim_scale_factor, ...
    tf_clutter, FreqMHz, tf_recalc, tf_plot_part0)
end
