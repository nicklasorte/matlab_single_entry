function [cell_sim_data, skipped, files] = init_p2p_rev_folder_rev1(app, workbook, rev_folder, opts)
%INIT_P2P_REV_FOLDER_REV1 Build a Rev folder for P2P receivers from a links workbook.
%   [cell_sim_data, skipped, files] = INIT_P2P_REV_FOLDER_REV1(app,
%       workbook, rev_folder)
%   follows init_p2p_example_rev109_github in nicklasorte/p2p_adjacent:
%     1. Reads the links workbook (read_p2p_links_rev1) and makes one
%        receive site per link end (p2p_receive_sites_rev3), with every
%        frequency the other end transmits (Original Freq1 to Freq4).
%     2. Computes each site's FDR against the 5G base station OOBE mask
%        (oobe_eirp_mask_rev1, fdr_mask_from_psd_rev1, p2p_channel_fdr_rev1)
%        at abs(tx_center_mhz - receive frequency), and keeps the lowest.
%     3. Sets the rev109 receiver values (I/N, noise temperature,
%        polarization, the ITU-R F.1245 custom pattern, keyhole).
%     4. Builds cell_sim_data (build_cell_sim_data_rev1).
%     5. Computes the ITM area-mode loss-versus-distance table that part 0
%        sizes the grid from: matlab_itm area mode (itm_area_dist_array_rev1,
%        default) or SEADLib (itm_area_dist_array_sea_rev2, Windows), at
%        FreqMHz, unless opts.tf_array_dist_pl is false.
%     6. Writes the Rev folder (write_rev_folder_rev1), and the sites left
%        out to skipped_sites.csv in rev_folder. It creates no subfolder:
%        the Generic_Bugsplat parts treat every subfolder as a location.
%   Steps 1 to 4 are p2p_cell_sim_data_rev1 (every site), the data_label1
%   choice is select_cell_sim_data_rev1, and steps 5 and 6 are
%   p2p_write_rev_folder_rev1.
%   The generic_bugsplat_rev2_0 app, or
%   wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17, then runs it.
%
%   Name-value options (defaults are the rev109 values, except the base
%   station band, which is all of 7125-7400 MHz):
%     sheet               "Revised Table for FCC"
%     data_label1         [] (all sites), or the labels to keep, for
%                         example "LINK_A" for a single-point test
%     tx_bw_mhz           275, emission bandwidth: base stations on all of
%                         7125-7400 MHz as one emission (Nick, 2026-12-21;
%                         rev109 used one 100 MHz carrier at 7350 MHz)
%     tx_center_mhz       7262.5, emission center
%     cond_pwr_dbm        37.5 + 10log10(275/100) = 41.89, conducted power
%                         per transceiver: rev109's 37.5 dBm per 100 MHz,
%                         so the PSD and the EIRP per MHz are unchanged
%     oobe_seg            [7400 7420 -13; 7420 7440 -30; 7430 Inf -40]
%                         (rev109: the third segment starts at edge + 30,
%                         inside the second; the later one wins)
%     tx_eirp_dbm_mhz     42.5; bs_eirp_reductions =
%                         tx_eirp_dbm_mhz + 10log10(tx_bw_mhz)
%     fdr_dB              [] computes FDR from the OOBE mask; a number
%                         sets every site's FDR to it (0 = co-channel, no
%                         frequency rejection)
%     rx_if_norm          [210 180 150 120 90 60 30 18 15.1 15 0]/30,
%                         P2P receiver IF selectivity offsets per MHz of
%                         bandwidth (rev109)
%     rx_loss_db          [310 270 230 190 150 110 70 30 15 0.1 0] (rev109)
%     tx_slope_db_dec     -60, rx_slope_db_dec -80 (rev109 outer slopes)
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
%     sim_scale_factor    7 (5 before 2026-12-22)
%     tf_clutter          0
%     max_itm_dist_km     500
%     tf_itm_dll          0: matlab_itm for part 1 ITM and the area table
%                         (terrain downloads); 1: SEADLib with C:\USGS
%                         terrain (Windows)
%     freq_rule           "lowest_fdr": the assigned frequency with the
%                         lowest FDR; "first": Original Freq1 only, as
%                         before 2026-12-22
%     max_rx_freq_mhz     7450: a site that receives only above this isn't
%                         run, and frequencies above it are left out for
%                         the others (Nick, 2026-12-23); Inf: no limit
%     tf_fspl_cut         1: part 0 stops each azimuth's search where
%                         free-space loss equals the required path loss plus
%                         fspl_allowance_db (Nick, 2026-12-23); 0: off
%     fspl_allowance_db   []: 1 dB, or 6 dB when a reliability is under 50%
%     channel_table       "" (none), or a channel CSV: adds channel_id and
%                         channel_match, and writes channel_report.csv to
%                         the Rev folder; it changes no result
%     tf_array_dist_pl    true
%     area_engine         "auto" (default): follows tf_itm_dll, so part 0's
%                         table and part 1 use the same ITM; or
%                         "matlab_itm" (itm_area_rev1, the same settings
%                         as the SEADLib table) or "seadlib"
%     area_rx_height_m    30 (rev109's max_rx_height for the area table)
%
%   Outputs: cell_sim_data (as saved), skipped (sites left out, with the
%   reason), files (paths written).
%
%   Errors: p2p:Init (a requested data_label1 isn't a site, or is left out), and the
%   errors of the functions above.
%
%   Needs matlab_single_entry on the path (p2p/setup_p2p_rev1).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    workbook (1, 1) string {mustBeFile}
    rev_folder (1, 1) string
    opts.sheet (1, 1) string = "Revised Table for FCC"
    opts.data_label1 string = string.empty
    opts.tx_bw_mhz (1, 1) double = 275                % base stations on all of 7125-7400 MHz (Nick, 2026-12-21)
    opts.tx_center_mhz (1, 1) double = 7262.5
    opts.cond_pwr_dbm (1, 1) double = 37.5 + 10*log10(275/100)   % 37.5 dBm per 100 MHz, same PSD
    opts.oobe_seg (:, 3) double = [7400 7420 -13; 7420 7440 -30; 7430 Inf -40]
    opts.tx_eirp_dbm_mhz (1, 1) double = 42.5
    opts.fdr_dB double {mustBeScalarOrEmpty, mustBeFinite} = []
    opts.rx_if_norm (1, :) double = [210 180 150 120 90 60 30 18 15.1 15 0] / 30
    opts.rx_loss_db (1, :) double = [310 270 230 190 150 110 70 30 15 0.1 0]
    opts.tx_slope_db_dec (1, 1) double = -60
    opts.rx_slope_db_dec (1, 1) double = -80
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
    opts.sim_scale_factor (1, 1) double = 7   % Nick, 2026-12-22 (PLAN_sim_size.md)
    opts.tf_clutter (1, 1) double = 0
    opts.max_itm_dist_km (1, 1) double = 500
    opts.tf_itm_dll (1, 1) double {mustBeMember(opts.tf_itm_dll, [0 1])} = 0
    opts.antenna_pattern (1, 1) string {mustBeMember(opts.antenna_pattern, ["itu_antenna_f1245", "itu_antenna_f699", "fcc_101_115_cat_a", "ntia_5_3_5", "manufacturer_fb", "itu_antenna_appendix8_annex3"])} = "itu_antenna_f1245"   % passed to p2p_cell_sim_data_rev1 (PLAN_antenna_backlobe.md)
    opts.pattern_base (1, 1) string {mustBeMember(opts.pattern_base, ["itu_antenna_f1245", "itu_antenna_f699"])} = "itu_antenna_f1245"
    opts.fb_table (1, 1) string = ""
    opts.fb_from_deg (1, 1) double {mustBeInRange(opts.fb_from_deg, 5, 180, "exclude-upper")} = 140
    opts.freq_rule (1, 1) string {mustBeMember(opts.freq_rule, ["lowest_fdr", "first"])} = "lowest_fdr"   % passed on (PLAN_channel_fdr.md)
    opts.max_rx_freq_mhz (1, 1) double {mustBePositive} = 7450   % receivers only above this aren't run (Nick, 2026-12-23); Inf runs all
    opts.tf_fspl_cut (1, 1) double {mustBeMember(opts.tf_fspl_cut, [0 1])} = 1   % part 0 stops each azimuth at the free-space distance (Nick, 2026-12-23)
    opts.fspl_allowance_db double {mustBeScalarOrEmpty, mustBeNonnegative} = []   % [] is 1 dB, or 6 dB when a reliability is under 50%
    opts.channel_table (1, 1) string = ""
    opts.tf_array_dist_pl (1, 1) logical = true
    opts.area_engine (1, 1) string {mustBeMember(opts.area_engine, ["auto", "matlab_itm", "seadlib"])} = "auto"
    opts.area_rx_height_m (1, 1) double = 30
end

% 1 to 4. cell_sim_data for every receive site in the workbook
build = rmfield(opts, ["data_label1", "tf_array_dist_pl", "area_engine", "area_rx_height_m"]);
build_args = namedargs2cell(build);
[cell_sim_data, skipped, run] = p2p_cell_sim_data_rev1(app, workbook, build_args{:});

% Keep only the requested sites
if ~isempty(opts.data_label1)
    labels = string(cell_sim_data(2:end, matches(string(cell_sim_data(1, :)), "data_label1")));
    unknown = setdiff(opts.data_label1, labels);
    unknown = unknown(:);
    why = repmat("not a receive site in the workbook", numel(unknown), 1);
    [left_out, k] = ismember(unknown, skipped.data_label1);
    why(left_out) = skipped.reason(k(left_out));
    if ~isempty(unknown)
        error("p2p:Init", "These sites can't be run: %s.", strjoin(unknown + " (" + why + ")", ", "));
    end
    cell_sim_data = select_cell_sim_data_rev1(app, cell_sim_data, opts.data_label1);
end

% 5 and 6. Area-mode table and Rev folder
files = p2p_write_rev_folder_rev1(app, rev_folder, cell_sim_data, run, skipped, ...
    tf_array_dist_pl=opts.tf_array_dist_pl, area_engine=opts.area_engine, ...
    area_rx_height_m=opts.area_rx_height_m);

% 7. Receivers by channel match, and whether the receive channel overlaps
% the base stations' band (counts only)
if opts.channel_table ~= ""
    col = @(name) cell_sim_data(2:end, matches(string(cell_sim_data(1, :)), name));
    t = table(string(col("channel_match")), VariableNames="channel_match");
    t.overlaps_band = double(abs(cell2mat(col("fdr_freq_mhz")) - opts.tx_center_mhz) < (opts.tx_bw_mhz + cell2mat(col("rx_bw_mhz")))/2);
    t = groupsummary(t, ["channel_match", "overlaps_band"]);
    t = renamevars(t, "GroupCount", "receivers");
    writetable(t, fullfile(rev_folder, "channel_report.csv"));
end
end
