function part0_grid_pts_azi_pathloss_folders_rev13_custant(app,sim_number,tx_height_m,bs_eirp_reductions,grid_spacing,rev_folder,tf_server_status,cell_sim_data,array_dist_pl,sim_scale_factor,tf_clutter,FreqMHz,tf_recalc,tf_plot_part0)
%PART0_GRID_PTS_AZI_PATHLOSS_FOLDERS_REV13_CUSTANT Single entry's Part 0, under its old name.
%   It calls part0_sim_points_rev15, the Part 0 that single entry and the
%   aggregate share, with the same inputs, and the results are the same. The
%   calculation is in part0_grid_site_rev1. New code calls
%   part0_sim_points_rev15.
%
%   The Rev folder's reliability, confidence, Tpol, mitigation_dB, and
%   max_itm_dist_km files and this function's inputs are the fallback for a
%   blank cell in a site's row. A failed site no longer stops the others.
%   The call then ends with the first failed site's error.
%
%   sim_number isn't used: the folder's name holds it.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    sim_number %#ok<INUSA> kept for the callers
    tx_height_m
    bs_eirp_reductions
    grid_spacing
    rev_folder (1, 1) string
    tf_server_status
    cell_sim_data cell
    array_dist_pl double
    sim_scale_factor
    tf_clutter
    FreqMHz
    tf_recalc (1, 1) double = 0
    tf_plot_part0 (1, 1) double = 0
end
rev_inputs = struct(FreqMHz=FreqMHz, grid_spacing=grid_spacing, tx_height_m=tx_height_m, bs_eirp_reductions=bs_eirp_reductions, ...
    sim_scale_factor=sim_scale_factor, tf_clutter=tf_clutter);
rev_inputs = part0_rev_inputs_rev1(app, rev_folder, rev_inputs);
try
    part0_sim_points_rev15(app, rev_folder, cell_sim_data, table(), array_dist_pl=array_dist_pl, rev_inputs=rev_inputs, ...
        tf_recalc=tf_recalc, tf_plot=tf_plot_part0, tf_server_status=tf_server_status);
catch e
    if ~isempty(e.cause)                   % the first site's identifier, and a message that names every failed site
        throw(addCause(MException(e.cause{1}.identifier, "%s", e.message), e.cause{1}))
    end
    rethrow(e)
end
end
