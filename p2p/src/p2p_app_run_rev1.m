function r = p2p_app_run_rev1(app, rev_folder, s)
%P2P_APP_RUN_REV1 Run parts 0 to 2 on a Rev folder that's already built: what the app's Run button does.
%   r = P2P_APP_RUN_REV1(app, rev_folder, s) checks rev_folder and the
%   settings, then calls wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20.
%   app is the app (progress goes to its text areas) or [] (progress goes
%   to the Command Window). s holds the window's settings:
%     parallel          true: a pool of s.workers workers for path loss
%     workers           pool size when parallel (part 1 caps it at 2 GB
%                       of RAM a worker and the cores)
%     tf_server_status  true: the compiled app saves which server runs
%                       which location (server_status_rev3)
%     tf_recalculate    true: recompute parts 0 to 2 from scratch
%     tf_itm_dll        true: SEADLib ITM DLL with USGS terrain in C:\USGS
%                       (Windows); false: matlab_itm
%     tf_plot_part0     true: save part 0's figures
%     tf_plot           true: save part 2's zone maps
%   Several servers can run the same Rev folder at once; each takes
%   locations the others haven't.
%
%   A built Rev folder is a folder named Rev<number> holding
%   cell_sim_data.mat and the run values (init_p2p_rev_folder_rev1, or the
%   runner with stop_after = "rev_folder").
%
%   r: status ("done"), wall_s, and rev_folder.
%
%   Errors: p2p:App (not a built Rev folder, or SEADLib missing), and
%   the pipeline's own errors.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string
    s (1, 1) struct
end
p2p_trace_rev1(app, "start: " + rev_folder);
[~, name] = fileparts(rev_folder);
if ~isfolder(rev_folder) || isempty(regexp(name, "^Rev\d+$", "once"))
    error("p2p:App", "%s isn't a folder named Rev<number>.", rev_folder);
end
if ~isfile(fullfile(rev_folder, "cell_sim_data.mat"))
    error("p2p:App", "%s isn't a built Rev folder (no cell_sim_data.mat). Build it first with init_p2p_rev_folder_rev1 or the runner.", rev_folder);
end
if s.tf_itm_dll
    dll = p2p_seadlib_dll_rev1();
    if ~ispc || dll == "" || ~isfile(dll) || ~isfolder("C:\USGS")
        error("p2p:App", "SEADLib needs Windows, SEADLib.dll, and the USGS terrain in C:\\USGS. Clear the SEADLib box to use matlab_itm.");
    end
end
p2p_trace_rev1(app, "Rev folder checked; tf_itm_dll " + s.tf_itm_dll + ", parallel " + s.parallel + ", workers " + s.workers);
parallel_flag = double(s.parallel);
workers = 1;
if s.parallel
    workers = s.workers;
end
disp_progress(app, rev_folder + " --> Starting Simulation")
p2p_trace_rev1(app, "calling the wrapper");
t0 = tic;
wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20(app, char(rev_folder), parallel_flag, workers, ...
    double(s.tf_server_status), double(s.tf_recalculate), double(s.tf_recalculate), double(s.tf_itm_dll), ...
    tf_plot=double(s.tf_plot), tf_plot_part0=double(s.tf_plot_part0));
r = struct(status="done", wall_s=toc(t0), rev_folder=rev_folder);
p2p_trace_rev1(app, sprintf("wrapper returned after %.0f s", r.wall_s));
disp_progress(app, sprintf("%s --> Done in %.1f h", rev_folder, r.wall_s / 3600))
end

function dll = p2p_seadlib_dll_rev1()
% Where ITMP2P_mechanism_rev4_embed_height loads SEADLib.dll from: packed
% in the app when compiled, C:\USGS otherwise
if isdeployed
    dll = string(which("SEADLib.dll"));
else
    dll = string(fullfile("C:\USGS", "SEADLib.dll"));
end
end
