function wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20(app,rev_folder,parallel_flag,workers,tf_server_status,tf_recalculate,tf_rescrap_rev_data,tf_itm_dll,opts)
%WRAPPER_BUGSPLAT_MERGE_FOLDERS_GEOPLOT_PEA2023_P2P_REV20 Parts 0, 1, and 2 on a Rev folder.
%   wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20(app, rev_folder,
%       parallel_flag, workers, tf_server_status, tf_recalculate,
%       tf_rescrap_rev_data, tf_itm_dll)
%   Same inputs as rev19. Changes from rev19 (PLAN_part2.md, milestone 4):
%     - Part 2 runs: part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16
%       (zones and population for every mitigation and reliability, from
%       each location's cell_sim_data row).
%     - No pause when there is more than one reliability (rev19 stopped
%       there, P2-11): part 1 rev17 and part 2 rev16 handle K reliabilities.
%     - The global random stream is a single mt19937ar stream, so part 0
%       rev13's reseed works on a worker too (it errored there in rev19).
%     - The current folder is restored when the wrapper ends, even on an
%       error (rev19 left MATLAB in rev_folder), and the wait to enter
%       rev_folder is bounded.
%   Part 0 rev13 and part 1 rev17 are called as in rev19. The population
%   scrap step stays out: its successor is PLAN.md step 5.
%
%   Inputs
%     app                  app handle, or 1 for none
%     rev_folder           Rev folder built by p2p_write_rev_folder_rev1
%     parallel_flag        1: part 1 uses a pool of `workers`
%     workers              pool size
%     tf_server_status     passed to the parts
%     tf_recalculate       1 recomputes parts 0, 1, and 2 from scratch
%     tf_rescrap_rev_data  kept for rev19's signature; unused (no scrap step)
%     tf_itm_dll           0 matlab_itm, 1 SEADLib (Windows)
%   Name-value options
%     tf_plot              1 saves a zone map per location in part 2 (default 0)
%     tf_plot_part0        1 saves part 0's figures (antenna patterns, buffer
%                          and grid maps) per location (default 0)
%     census_file          passed to part 2 ("" finds it on the path)
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder
    parallel_flag (1, 1) double
    workers (1, 1) double
    tf_server_status (1, 1) double
    tf_recalculate (1, 1) double
    tf_rescrap_rev_data (1, 1) double %#ok<INUSA> rev19's signature
    tf_itm_dll (1, 1) double
    opts.tf_plot (1, 1) double = 0
    opts.tf_plot_part0 (1, 1) double = 0
    opts.census_file (1, 1) string = ""
end

if ~ismember(tf_itm_dll, [0 1])
    error('p2p:ItmEngine','tf_itm_dll must be 0 (matlab_itm) or 1 (SEADLib).')
end
rev_folder = char(rev_folder);
old_folder = pwd;
restore_folder = onCleanup(@() cd(old_folder));
for attempt = 1:50                       % the load_data_* readers work in rev_folder
    try
        cd(rev_folder)
        break
    catch err
        if attempt == 50
            error('p2p:Wrapper','Can''t enter %s: %s', rev_folder, err.message)
        end
        pause(0.2)
    end
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Run values in the Rev folder
p2p_trace_rev1(app, "in the Rev folder, reading run values");
[reliability]=load_data_reliability(app); %#ok<NASGU> each location's row has its own
[FreqMHz]=load_data_FreqMHz(app);
[grid_spacing]=load_data_grid_spacing(app);
[tx_height_m]=load_data_tx_height_m(app);
[bs_eirp_reductions]=load_data_bs_eirp_reductions(app);
[sim_number]=get_rev_folder_number(app,rev_folder);
[cell_sim_data]=load_data_cell_sim_data(app);
[sim_scale_factor]=load_data_sim_scale_factor(app);
[tf_clutter]=load_data_tf_clutter(app);
if isfile('tf_itm_dll.mat')
    rev_tf_itm_dll=load('tf_itm_dll.mat','tf_itm_dll').tf_itm_dll;
    if rev_tf_itm_dll~=tf_itm_dll
        disp_TextArea_PastText(app,strcat('Wrapper: tf_itm_dll=',num2str(tf_itm_dll),' but the Rev folder (area-mode table) was built with tf_itm_dll=',num2str(rev_tf_itm_dll)))
    end
end
p2p_trace_rev1(app, "run values read, Rev " + sim_number + ", tf_itm_dll " + tf_itm_dll);
dist_file=fullfile(rev_folder,strcat('Rev',num2str(sim_number),'_array_dist_pl.mat'));
array_dist_pl=[];
for attempt = 1:10
    try
        array_dist_pl=load(dist_file,'array_dist_pl').array_dist_pl;
        break
    catch err
        if attempt == 10
            error('p2p:Wrapper','Can''t load %s: %s', dist_file, err.message)
        end
        pause(0.5)
    end
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%Part 0, 1, 2
% Part 0 rev13 reseeds the global stream with reset(..., seed), which
% errors on a worker (batch job or pool), whose global stream has
% NumStreams > 1. rev19's RandStream('mt19937ar','Seed','shuffle') made a
% stream and dropped it; this sets it as the global stream.
RandStream.setGlobalStream(RandStream('mt19937ar','Seed','shuffle'));
disp_TextArea_PastText(app,'Entering into Part0: Creating Grid Points')
p2p_trace_rev1(app, "part 0, tf_plot_part0 " + opts.tf_plot_part0);
part0_grid_pts_azi_pathloss_folders_rev13_custant(app,sim_number,tx_height_m,bs_eirp_reductions,grid_spacing,rev_folder,tf_server_status,cell_sim_data,array_dist_pl,sim_scale_factor,tf_clutter,FreqMHz,tf_recalculate,opts.tf_plot_part0)

disp_TextArea_PastText(app,'Entering into Part1')
p2p_trace_rev1(app, "part 1, workers " + workers);
part1_calc_pathloss_clutter2108_dist_max64_rev17(app,rev_folder,parallel_flag,workers,cell_sim_data,tf_itm_dll,tf_recalculate,tf_server_status)

disp_TextArea_PastText(app,'Entering into Part2: Zones and Population')
p2p_trace_rev1(app, "part 2, tf_plot " + opts.tf_plot);
part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(app,rev_folder,cell_sim_data,tf_recalculate,tf_server_status, ...
    tf_plot=opts.tf_plot,census_file=opts.census_file)

p2p_trace_rev1(app, "parts 0 to 2 done");
if parallel_flag==1
    delete(gcp('nocreate'));
end
disp_TextArea_PastText(app,'Sim Done')
disp_progress(app,'Sim Done')
clear restore_folder
end
