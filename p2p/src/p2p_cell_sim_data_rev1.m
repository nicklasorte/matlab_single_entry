function [cell_sim_data, skipped, run] = p2p_cell_sim_data_rev1(app, workbook, opts)
%P2P_CELL_SIM_DATA_REV1 cell_sim_data for every receive site in a P2P links workbook.
%   [cell_sim_data, skipped, run] = P2P_CELL_SIM_DATA_REV1(app, workbook)
%   reads every link in the workbook and builds one cell_sim_data row per
%   receive site (two per link, FDD), as init_p2p_example_rev109_github
%   (nicklasorte/p2p_adjacent) does:
%     1. Reads the links (read_p2p_links_rev1) and makes one receive site
%        per link end (p2p_receive_sites_rev3, with every assigned frequency and the antenna
%        manufacturer and model). With fb_table, joins each site's
%        front-to-back ratio (p2p_antenna_fb_join_rev1). Sites with no antenna data
%        or no receive frequency go in skipped, with the reason, and so
%        do sites that receive only above max_rx_freq_mhz (7450 by default;
%        Nick, 2026-12-23: the baseline). A site with frequencies on both
%        sides of the limit runs on those at or below it.
%     2. Computes each site's FDR against the 5G base station OOBE mask
%        (oobe_eirp_mask_rev1, fdr_mask_from_psd_rev1, fdr_receivers_rev1)
%        at abs(tx_center_mhz - receive frequency), for every frequency
%        the site receives (the other end's Original Freq1 to Freq4), and
%        keeps the lowest (p2p_channel_fdr_rev1); or sets it to fdr_dB.
%        freq_rule = "first" uses only Original Freq1, as before
%        2026-12-22. With channel_table, labels each site's channel
%        (p2p_channel_match_rev1); that changes no result.
%     3. Sets the rev109 receiver values (I/N, noise temperature,
%        polarization, the antenna pattern name (antenna_pattern, default
%        the ITU-R F.1245 pattern), its base and fb_from_deg, keyhole).
%     4. Builds cell_sim_data (build_cell_sim_data_rev1), with
%        dpa_threshold and required_pathloss, and the run inputs in every
%        row (reliability, confidence, FreqMHz, Tpol, grid_spacing,
%        mitigation_dB, tx_height_m, bs_eirp_reductions,
%        sim_scale_factor, tf_clutter, max_itm_dist_km). FreqMHz is the one
%        frequency column: ITM and the antenna pattern both use it.
%        gmf_freq_mhz is the site's current frequency assignment (its
%        receive frequency from the original frequencies), which sets
%        only fdr_dB. gmf_freq_all_mhz (text) lists every assigned receive
%        frequency, and fdr_freq_mhz is the one that set fdr_dB (with a
%        fixed fdr_dB, it's gmf_freq_mhz). With
%        channel_table, channel_id and channel_match describe fdr_freq_mhz.
%   It writes nothing. Pick locations with select_cell_sim_data_rev1 and
%   write the Rev folder with p2p_write_rev_folder_rev1;
%   init_p2p_rev_folder_rev1 does all three.
%
%   Name-value options: the build options of init_p2p_rev_folder_rev1
%   (everything except data_label1, tf_array_dist_pl, area_engine, and
%   area_rx_height_m), with the same defaults, and the antenna pattern
%   options (PLAN_antenna_backlobe.md): antenna_pattern
%   ("itu_antenna_f1245"; also itu_antenna_f699, fcc_101_115_cat_a,
%   ntia_5_3_5, manufacturer_fb, itu_antenna_appendix8_annex3),
%   pattern_base ("itu_antenna_f1245"), fb_table ("": none), fb_from_deg
%   (140); and the frequency options (PLAN_channel_fdr.md): freq_rule
%   ("lowest_fdr"; also "first"), max_rx_freq_mhz (7450; Inf: no limit), and channel_table ("": no channel columns).
%
%   Outputs
%     cell_sim_data  header row plus one row per receive site
%     skipped        sites left out, with the reason
%     run            run values for write_rev_folder_rev1 (FreqMHz,
%                    reliability, ..., tf_itm_dll)
%
%   Needs matlab_single_entry on the path (p2p/setup_p2p_rev1).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    workbook (1, 1) string {mustBeFile}
    opts.sheet (1, 1) string = "Revised Table for FCC"
    opts.tx_bw_mhz (1, 1) double = 275                % base stations on all of 7125-7400 MHz (Nick, 2026-12-21)
    opts.tx_center_mhz (1, 1) double = 7262.5   % Carrier center, the middle of 7125-7400 MHz (MHz)
    opts.cond_pwr_dbm (1, 1) double = 37.5 + 10*log10(275/100)   % 37.5 dBm per 100 MHz, same PSD
    % Conducted limits for each transceiver: start MHz, end MHz, dBm/MHz. The last two rows overlap, and
    % the later row wins, so -40 applies from 7430 MHz. TODO: state the rule that these limits come from
    opts.oobe_seg (:, 3) double = [7400 7420 -13; 7420 7440 -30; 7430 Inf -40]
    opts.tx_eirp_dbm_mhz (1, 1) double = 42.5   % Base station EIRP density (dBm/MHz). TODO: source
    opts.fdr_dB double {mustBeScalarOrEmpty, mustBeFinite} = []
    % Receiver selectivity: offset / receiver bandwidth, and the loss at each offset (dB). TODO: source
    opts.rx_if_norm (1, :) double = [210 180 150 120 90 60 30 18 15.1 15 0] / 30
    opts.rx_loss_db (1, :) double = [310 270 230 190 150 110 70 30 15 0.1 0]
    opts.tx_slope_db_dec (1, 1) double = -60   % Past the last emission point (dB/decade). TODO: source
    opts.rx_slope_db_dec (1, 1) double = -80   % Past the last selectivity point (dB/decade). TODO: source
    opts.in_ratio_db (1, 1) double = -10   % Protection criterion, I/N (dB). TODO: source
    opts.noise_temp_k (1, 1) double = 293   % Receiver noise temperature (K). TODO: source
    opts.x_pol_db (1, 1) double = 2   % Polarization loss (dB), raises the threshold. TODO: source
    opts.FreqMHz (1, 1) double = 7125   % Frequency for ITM and the antenna pattern (MHz), the low band edge
    opts.reliability double = 50   % ITM reliability (percent)
    opts.confidence (1, 1) double = 50   % ITM confidence (percent)
    opts.Tpol (1, 1) double = 1   % ITM polarization: 0 horizontal, 1 vertical
    opts.tx_height_m (1, 1) double = 25   % Base station antenna height above ground (m)
    opts.mitigation_dB double = 0   % Mitigation subtracted from each margin (dB), one zone set for each value
    opts.grid_spacing (1, 1) double = 1   % Largest distance between grid points (km)
    opts.sim_scale_factor (1, 1) double = 7   % Nick, 2026-12-22 (PLAN_sim_size.md)
    opts.tf_clutter (1, 1) double = 0   % 0 none, 1 P.2108 clutter, 3 P.2108 except rural
    opts.max_itm_dist_km (1, 1) double = 500   % End of the area-mode distance table (km)
    opts.tf_itm_dll (1, 1) double {mustBeMember(opts.tf_itm_dll, [0 1])} = 0
    opts.antenna_pattern (1, 1) string {mustBeMember(opts.antenna_pattern, ["itu_antenna_f1245", "itu_antenna_f699", "fcc_101_115_cat_a", "ntia_5_3_5", "manufacturer_fb", "itu_antenna_appendix8_annex3"])} = "itu_antenna_f1245"   % Antenna_Pattern_Str for every site (PLAN_antenna_backlobe.md)
    opts.pattern_base (1, 1) string {mustBeMember(opts.pattern_base, ["itu_antenna_f1245", "itu_antenna_f699"])} = "itu_antenna_f1245"      % the pattern the FCC, NTIA, and F/B caps lower (Nick, 2026-12-22)
    opts.fb_table (1, 1) string = ""                           % sourced F/B CSV; "" adds no ant_fb_db
    opts.fb_from_deg (1, 1) double {mustBeInRange(opts.fb_from_deg, 5, 180, "exclude-upper")} = 140   % F/B is defined at 180 +/- 40 degrees (Nick, 2026-12-22)
    opts.freq_rule (1, 1) string {mustBeMember(opts.freq_rule, ["lowest_fdr", "first"])} = "lowest_fdr"   % every assigned frequency (Nick, 2026-12-22)
    opts.max_rx_freq_mhz (1, 1) double {mustBePositive} = 7450   % receivers only above this aren't run (Nick, 2026-12-23); Inf runs all
    opts.tf_fspl_cut (1, 1) double {mustBeMember(opts.tf_fspl_cut, [0 1])} = 1   % part 0 stops each azimuth at the free-space distance (Nick, 2026-12-23)
    opts.fspl_allowance_db double {mustBeScalarOrEmpty, mustBeNonnegative} = []   % [] is 1 dB, or 6 dB when a reliability is under 50%
    opts.channel_table (1, 1) string = ""                      % channel CSV; "" adds no channel columns
end

% 1. Links to receive sites
links = read_p2p_links_rev1(app, workbook, sheet=opts.sheet);
[sites, skipped] = p2p_receive_sites_rev3(app, links, freq_rule=opts.freq_rule, max_rx_freq_mhz=opts.max_rx_freq_mhz);   % rev3: every assigned frequency up to the limit
if isempty(sites)
    [g, why] = findgroups(skipped.reason);
    error("p2p:NoSites", "No receive site is left to run: %s.", strjoin(splitapply(@numel, g, g) + " with " + why, ", "));
end
if opts.fb_table ~= ""
    sites = p2p_antenna_fb_join_rev1(sites, opts.fb_table);   % ant_fb_db, ant_fb_source
end
% 2. FDR against the base station OOBE mask, or one value for every site
% BRANCH: fdr_dB empty (the default) calculates FDR for each receiver. A number gives every receiver
% that FDR
if isempty(opts.fdr_dB)
    [off, eirp] = oobe_eirp_mask_rev1(app, opts.tx_bw_mhz, opts.tx_center_mhz, opts.cond_pwr_dbm, opts.oobe_seg);
    [tx_off, tx_att] = fdr_mask_from_psd_rev1(off, eirp);
    freq_all = sites.rx_freq_all_mhz;
    % BRANCH: freq_rule "lowest_fdr" (the default) tests every assigned frequency. "first" uses Original
    % Freq1 only
    if opts.freq_rule == "first"
        freq_all = sites.rx_freq_mhz;
    end
    [sites.fdr_dB, sites.fdr_freq_mhz] = p2p_channel_fdr_rev1(app, tx_off, tx_att, opts.rx_if_norm, opts.rx_loss_db, ...
        sites.rx_if_bw_mhz, freq_all, opts.tx_center_mhz, ...
        tx_slope_db_dec=opts.tx_slope_db_dec, rx_slope_db_dec=opts.rx_slope_db_dec);
else
    sites.fdr_dB = repmat(opts.fdr_dB, height(sites), 1);
    sites.fdr_freq_mhz = sites.rx_freq_mhz;
end
txt = compose("%.15g", sites.rx_freq_all_mhz);
txt(isnan(sites.rx_freq_all_mhz)) = "";
sites.gmf_freq_all_mhz = strtrim(regexprep(join(txt, " ", 2), " +", " "));
sites.rx_freq_all_mhz = [];                      % the text column keeps it
if opts.channel_table ~= ""
    [sites.channel_id, sites.channel_match] = p2p_channel_match_rev1(sites.fdr_freq_mhz, sites.rx_bw_mhz, opts.channel_table);
end

% 3. Receiver values from rev109
n = height(sites);
if isempty(opts.fspl_allowance_db)
    % ITM's loss for small time percentages can be further below free space;
    % part 1 rejects anything more than 6 dB below it
    opts.fspl_allowance_db = 1;
    if min(opts.reliability) < 50
        opts.fspl_allowance_db = 6;
    end
end
sites.tf_fspl_cut = repmat(opts.tf_fspl_cut, n, 1);
sites.fspl_allowance_db = repmat(opts.fspl_allowance_db, n, 1);
sites.in_ratio = repmat(opts.in_ratio_db, n, 1);
sites.Noise_TempK = repmat(opts.noise_temp_k, n, 1);
sites.X_POL_dB = repmat(opts.x_pol_db, n, 1);
sites.TF_Custom_Ant_Pattern = ones(n, 1);
sites.Antenna_Pattern_Str = repmat(opts.antenna_pattern, n, 1);
sites.pattern_base = repmat(opts.pattern_base, n, 1);
sites.fb_from_deg = repmat(opts.fb_from_deg, n, 1);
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

% One frequency column, FreqMHz (the run frequency), feeds ITM and the
% antenna pattern (Nick, 2026-12-19). build_cell_sim_data_rev1 writes the
% site's receive frequency as freq_mhz; rename it gmf_freq_mhz, the site's
% current frequency assignment, kept for reference. It sets fdr_dB (step 2)
% and nothing reads it after that.
header = string(cell_sim_data(1, :));
cell_sim_data(1, matches(header, "freq_mhz")) = {'gmf_freq_mhz'};
cell_sim_data(:, matches(header, "rx_freq_mhz")) = [];   % the same value; gmf_freq_mhz keeps it
header = string(cell_sim_data(1, :));
if ~any(matches(header, "FreqMHz"))
    cell_sim_data(:, end + 1) = [{'FreqMHz'}; repmat({run.FreqMHz}, size(cell_sim_data, 1) - 1, 1)];
end
end
