function files = p2p_write_rev_folder_rev1(app, rev_folder, cell_sim_data, run, skipped, opts)
%P2P_WRITE_REV_FOLDER_REV1 Write a Rev folder from cell_sim_data, with the area-mode table.
%   files = P2P_WRITE_REV_FOLDER_REV1(app, rev_folder, cell_sim_data, run,
%       skipped)
%   does the last two steps of init_p2p_rev_folder_rev1:
%     5. Computes the ITM area-mode loss-versus-distance table that part 0
%        sizes the grid from: matlab_itm area mode (itm_area_dist_array_rev1,
%        default) or SEADLib (itm_area_dist_array_sea_rev2, Windows), at
%        run.FreqMHz, unless opts.tf_array_dist_pl is false.
%     6. Writes the Rev folder (write_rev_folder_rev1): cell_sim_data, the
%        run values, and the table, plus skipped_sites.csv. It creates no
%        subfolder: the Generic_Bugsplat parts treat every subfolder as a
%        location.
%   cell_sim_data can be every site from p2p_cell_sim_data_rev1 or a few
%   chosen with select_cell_sim_data_rev1; run comes from
%   p2p_cell_sim_data_rev1.
%
%   Name-value options:
%     tf_array_dist_pl  true; false skips the table
%     area_engine       "auto" (default): the engine run.tf_itm_dll picks for
%                       part 1, matlab_itm area mode (itm_area_rev1) for 0
%                       and SEADLib for 1; or "matlab_itm" or "seadlib"
%     area_rx_height_m  30
%
%   Output: files (paths written).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string
    cell_sim_data cell
    run (1, 1) struct
    skipped table
    opts.tf_array_dist_pl (1, 1) logical = true
    opts.area_engine (1, 1) string {mustBeMember(opts.area_engine, ["auto", "matlab_itm", "seadlib"])} = "auto"
    opts.area_rx_height_m (1, 1) double = 30
end

% 5. Area-mode loss versus distance (part 0 sizes the grid from it)
area_engine = opts.area_engine;
if area_engine == "auto"                  % the same ITM engine as part 1
    if run.tf_itm_dll == 1
        area_engine = "seadlib";
    else
        area_engine = "matlab_itm";
    end
end
if opts.tf_array_dist_pl
    if area_engine == "matlab_itm"
        run.array_dist_pl = itm_area_dist_array_rev1(app, run.reliability, run.tx_height_m, ...
            opts.area_rx_height_m, run.max_itm_dist_km, run.FreqMHz);
    else
        run.array_dist_pl = itm_area_dist_array_sea_rev2(app, run.reliability, run.tx_height_m, ...
            opts.area_rx_height_m, run.max_itm_dist_km, run.FreqMHz);
    end
end

% 6. Rev folder. No subfolders here: the Generic_Bugsplat parts treat every
% subfolder of rev_folder as a location (check_rev_folders), so the list of
% sites left out goes in rev_folder itself.
files = write_rev_folder_rev1(app, rev_folder, cell_sim_data, run);
skipped_file = fullfile(rev_folder, "skipped_sites.csv");
writetable(skipped, skipped_file);
files(end + 1) = skipped_file;
end
