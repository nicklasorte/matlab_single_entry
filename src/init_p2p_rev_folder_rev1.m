function [cell_sim_data, skipped, files] = init_p2p_rev_folder_rev1(app, workbook, rev_folder, opts)
%INIT_P2P_REV_FOLDER_REV1 Build a Rev folder for P2P receivers from a links workbook.
%   [cell_sim_data, skipped, files] = INIT_P2P_REV_FOLDER_REV1(app,
%       workbook, rev_folder)
%   follows init_p2p_example_rev109_github in nicklasorte/p2p_adjacent:
%     1. Reads the links workbook (read_p2p_links_rev1) and makes one
%        receive site per link end (p2p_receive_sites_rev1).
%     2. Computes each site's FDR against the 5G base station OOBE mask
%        (oobe_eirp_mask_rev1, fdr_mask_from_psd_rev1, fdr_receivers_rev1)
%        at abs(tx_center_mhz - receive frequency).
%     3. Sets the rev109 receiver values (I/N, noise temperature,
%        polarization, the ITU-R F.1245 custom pattern, keyhole).
%     4. Builds cell_sim_data (build_cell_sim_data_rev1).
%     5. Computes the ITM area-mode loss-versus-distance table with
%        itm_area_dist_array_sea_rev2 (SEADLib, Windows), unless
%        opts.tf_array_dist_pl is false.
%     6. Writes the Rev folder (write_rev_folder_rev1), and the sites left
%        out to skipped_sites.csv in rev_folder. It creates no subfolder:
%        the Generic_Bugsplat parts treat every subfolder as a location.
%   The generic_bugsplat_rev2_0 app, or
%   wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17, then runs it.
%
%   Name-value options (defaults are the rev109 values):
%     sheet               "Revised Table for FCC"
%     data_label1         [] (all sites), or the labels to keep, for
%                         example "LINK_A" for a single-point test
%     tx_bw_mhz           100, carrier bandwidth
%     tx_center_mhz       7350, carrier center
%     cond_pwr_dbm        37.5, conducted power per transceiver
%     oobe_seg            [7400 7420 -13; 7420 7440 -30; 7430 Inf -40]
%                         (rev109: the third segment starts at edge + 30,
%                         inside the second; the later one wins)
%     tx_eirp_dbm_mhz     42.5; bs_eirp_reductions =
%                         tx_eirp_dbm_mhz + 10log10(tx_bw_mhz)
%     fdr_dB              [] computes FDR from the OOBE mask; a number
%                         sets every site's FDR to it (0 = co-channel, no
%                         frequency rejection)
%     in_ratio_db         -10
%     noise_temp_k        293
%     x_pol_db            2
%     FreqMHz             7125 (ITM frequency)
%     reliability         50
%     confidence          50
%     Tpol                1
%     tx_height_m         25
%     mitigation_dB       0
%     grid_spacing        1 (km)
%     sim_scale_factor    5
%     tf_clutter          0
%     max_itm_dist_km     500
%     tf_itm_dll          1 (SEADLib with C:\USGS terrain)
%     tf_array_dist_pl    true
%     area_rx_height_m    30 (rev109's max_rx_height for the area table)
%
%   Outputs: cell_sim_data (as saved), skipped (sites left out, with the
%   reason), files (paths written).
%
%   Errors: single_entry:InitP2P (a requested data_label1 isn't a site),
%   and the errors of the functions above.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    workbook (1, 1) string {mustBeFile}
    rev_folder (1, 1) string
    opts.sheet (1, 1) string = "Revised Table for FCC"
    opts.data_label1 string = string.empty
    opts.tx_bw_mhz (1, 1) double = 100
    opts.tx_center_mhz (1, 1) double = 7350
    opts.cond_pwr_dbm (1, 1) double = 37.5
    opts.oobe_seg (:, 3) double = [7400 7420 -13; 7420 7440 -30; 7430 Inf -40]
    opts.tx_eirp_dbm_mhz (1, 1) double = 42.5
    opts.fdr_dB double {mustBeScalarOrEmpty, mustBeFinite} = []
    opts.in_ratio_db (1, 1) double = -10
    opts.noise_temp_k (1, 1) double = 293
    opts.x_pol_db (1, 1) double = 2
    opts.FreqMHz (1, 1) double = 7125
    opts.reliability double = 50
    opts.confidence (1, 1) double = 50
    opts.Tpol (1, 1) double = 1
    opts.tx_height_m (1, 1) double = 25
    opts.mitigation_dB double = 0
    opts.grid_spacing (1, 1) double = 1
    opts.sim_scale_factor (1, 1) double = 5
    opts.tf_clutter (1, 1) double = 0
    opts.max_itm_dist_km (1, 1) double = 500
    opts.tf_itm_dll (1, 1) double = 1
    opts.tf_array_dist_pl (1, 1) logical = true
    opts.area_rx_height_m (1, 1) double = 30
end

% 1. Links to receive sites
links = read_p2p_links_rev1(app, workbook, sheet=opts.sheet);
[sites, skipped] = p2p_receive_sites_rev1(app, links);
if ~isempty(opts.data_label1)
    unknown = setdiff(opts.data_label1, sites.data_label1);
    if ~isempty(unknown)
        error("single_entry:InitP2P", "Not a receive site in the workbook: %s.", strjoin(unknown, ", "));
    end
    sites = sites(ismember(sites.data_label1, opts.data_label1), :);
end

% 2. FDR against the base station OOBE mask, or one value for every site
if isempty(opts.fdr_dB)
    [off, eirp] = oobe_eirp_mask_rev1(app, opts.tx_bw_mhz, opts.tx_center_mhz, opts.cond_pwr_dbm, opts.oobe_seg);
    [tx_off, tx_att] = fdr_mask_from_psd_rev1(off, eirp);
    sites.fdr_dB = fdr_receivers_rev1(app, tx_off, tx_att, sites.rx_if_bw_mhz, ...
        abs(opts.tx_center_mhz - sites.rx_freq_mhz));
else
    sites.fdr_dB = repmat(opts.fdr_dB, height(sites), 1);
end

% 3. Receiver values from rev109
n = height(sites);
sites.in_ratio = repmat(opts.in_ratio_db, n, 1);
sites.Noise_TempK = repmat(opts.noise_temp_k, n, 1);
sites.X_POL_dB = repmat(opts.x_pol_db, n, 1);
sites.TF_Custom_Ant_Pattern = ones(n, 1);
sites.Antenna_Pattern_Str = repmat("itu_antenna_f1245", n, 1);
sites.tf_keyhole_ant = ones(n, 1);
sites.system_name = repmat("7 GHz P2P", n, 1);
[~, name, ext] = fileparts(workbook);
sites.workbook_file = repmat(name + ext, n, 1);

% 4. cell_sim_data
run = struct(FreqMHz=opts.FreqMHz, reliability=opts.reliability, confidence=opts.confidence, ...
    Tpol=opts.Tpol, tx_height_m=opts.tx_height_m, ...
    bs_eirp_reductions=opts.tx_eirp_dbm_mhz + 10*log10(opts.tx_bw_mhz), ...
    mitigation_dB=opts.mitigation_dB, grid_spacing=opts.grid_spacing, ...
    sim_scale_factor=opts.sim_scale_factor, tf_clutter=opts.tf_clutter, ...
    max_itm_dist_km=opts.max_itm_dist_km, tf_itm_dll=opts.tf_itm_dll);
cell_sim_data = build_cell_sim_data_rev1(app, sites, run);

% 5. Area-mode loss versus distance (part 0 sizes the grid from it)
if opts.tf_array_dist_pl
    run.array_dist_pl = itm_area_dist_array_sea_rev2(app, opts.reliability, opts.tx_height_m, ...
        opts.area_rx_height_m, opts.max_itm_dist_km, opts.FreqMHz);
end

% 6. Rev folder. No subfolders here: the Generic_Bugsplat parts treat every
% subfolder of rev_folder as a location (check_rev_folders), so the list of
% sites left out goes in rev_folder itself.
files = write_rev_folder_rev1(app, rev_folder, cell_sim_data, run);
skipped_file = fullfile(rev_folder, "skipped_sites.csv");
writetable(skipped, skipped_file);
files(end + 1) = skipped_file;
end
