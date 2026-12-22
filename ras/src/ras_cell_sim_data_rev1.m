function [cell_sim_data, run, cases, in] = ras_cell_sim_data_rev1(app, in)
%RAS_CELL_SIM_DATA_REV1 cell_sim_data, run values, and zone cases from the workbook.
%   [cell_sim_data, run, cases, in] = RAS_CELL_SIM_DATA_REV1(app, in) takes
%   the struct from read_ras_workbook_rev1 and returns
%     cell_sim_data  header row plus one row per site with run = yes
%     run            run values for write_rev_folder_rev1
%     cases          table, one row per protection level, EIRP case, and
%                    mitigation: level_name, spfd_dbw_m2_hz, offset_below_dB,
%                    protect_dbw_m2_hz, eirp_case, eirp_density_dbm_mhz,
%                    toward_horizon_dbm_mhz, eirp_dbm, mitigation_dB,
%                    offset_dB, threshold_dbm (at 0 dBi, in bs_bw_mhz)
%     in             the workbook struct with the tower and search radius
%                    filled in (ras_resolve_inputs_rev1)
%
%   One path loss run serves every level and EIRP case. cell_sim_data has the
%   strictest level's threshold and the highest EIRP. A level that is x dB
%   higher, or an EIRP that is x dB lower, gives the same zone as x dB of
%   mitigation. So part 2's mitigation_dB holds
%     offset_dB = (level - strictest level) + (highest EIRP - EIRP) + mitigation
%   and cases says what each offset stands for.
%
%   Threshold: in_ratio is set so that part0_dpa_threshold_rev1's formula
%   gives the strictest level at the site's gain. required_pathloss rounds
%   up to a whole dB, as every Generic_Bugsplat run does, so a zone can be
%   up to 1 dB larger than the exact threshold gives.
%
%   Search radius: array_dist_pl, the loss-versus-distance table part 0
%   sizes the grid from, has two rows here, so every azimuth's reach is
%   max_radius_km. Radio astronomy thresholds are low enough that the
%   area-mode distance can run to many hundreds of kilometers.
%
%   Errors: ras:Threshold (the EIRP is already below the threshold).
%
%   Library: ras_resolve_inputs_rev1, build_cell_sim_data_rev1, stable_hash_rev1.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    in (1, 1) struct
end
in = ras_resolve_inputs_rev1(app, in);
r = in.Run;
loc = in.Locations(in.Locations.run == 1, :);
n = height(loc);

% Levels by EIRP cases by mitigations
strictest = min(in.Levels.protect_dbw_m2_hz);
[lv, tw, mi] = ndgrid(1:height(in.Levels), 1:height(in.Towers), 1:numel(r.mitigation_dB));
cases = in.Levels(lv(:), ["level_name", "spfd_dbw_m2_hz", "offset_below_dB", "protect_dbw_m2_hz"]);
cases = [cases, in.Towers(tw(:), :)];
cases.mitigation_dB = reshape(r.mitigation_dB(mi(:)), [], 1);
cases.offset_dB = round(cases.protect_dbw_m2_hz - strictest + r.bs_eirp_dbm - cases.eirp_dbm + cases.mitigation_dB, 6);   % 1e-6 dB: equal offsets share one zone
cases.threshold_dbm = ras_threshold_rev1(cases.protect_dbw_m2_hz, r.FreqMHz, r.bs_bw_mhz);

% Run values
run = struct(FreqMHz=r.FreqMHz, reliability=r.reliability, confidence=r.confidence, Tpol=r.Tpol, ...
    tx_height_m=r.tx_height_m, bs_eirp_reductions=r.bs_eirp_dbm, mitigation_dB=unique(cases.offset_dB).', ...
    grid_spacing=r.grid_spacing_km, sim_scale_factor=1, tf_clutter=r.tf_clutter, ...
    max_itm_dist_km=r.max_radius_km, tf_itm_dll=0);
run.array_dist_pl = [0, repmat(-1000, 1, numel(r.reliability)); r.max_radius_km, repmat(1000, 1, numel(r.reliability))];

% Sites
t = table(loc.data_label1, VariableNames="data_label1");
t.latitude = loc.latitude;
t.longitude = loc.longitude;
t.rx_height = loc.rx_height_m;
t.location_name = loc.location_name;
t.notes = loc.notes;
t.workbook_row = loc.workbook_row;
t.rx_ant_gain_mb = loc.rx_ant_gain_dbi;
t.ant_hor_beamwidth = repmat(360, n, 1);
t.max_azimuth = repmat(360, n, 1);
t.fdr_dB = zeros(n, 1);
t.rx_if_bw_mhz = repmat(r.bs_bw_mhz, n, 1);
t.Noise_TempK = repmat(r.rx_temp_k, n, 1);
ktb = -138.7 + 10*log10(r.bs_bw_mhz) + 10*log10(r.rx_temp_k);     % part0_dpa_threshold_rev1's noise power
t.in_ratio = repmat(ras_threshold_rev1(strictest, r.FreqMHz, r.bs_bw_mhz) - ktb, n, 1);
t.bs_eirp_reductions = loc.bs_eirp_dbm;                           % NaN takes the run value
t.grid_spacing = loc.grid_spacing_km;
t.FreqMHz = repmat(r.FreqMHz, n, 1);                              % part 2 reads it from the row (location_sim_inputs_rev2)
t.main_beam_halfwidth_deg = repmat(3*r.main_beam_points, n, 1);   % 0: no extra points along the boresight (part0_grid_points_rev2)
cell_sim_data = build_cell_sim_data_rev1(app, t, run);
col = @(name) find(matches(string(cell_sim_data(1, :)), name));

for k = 1:n
    need = cell_sim_data{k + 1, col("required_pathloss")};
    if need <= 0
        error("ras:Threshold", "%s: the EIRP is at or below the threshold with no path loss.", loc.data_label1(k));
    end
    % An array site: build_cell_sim_data_rev1 sets one receive point
    p = in.Points(in.Points.data_label1 == loc.data_label1(k), :);
    if height(p) > 0
        cell_sim_data{k + 1, col("base_protection_pts")} = [p.latitude, p.longitude, p.rx_height_m];
        cell_sim_data{k + 1, col("base_polygon")} = [p.latitude, p.longitude];
        cell_sim_data{k + 1, col("input_hash")} = '';
        cell_sim_data{k + 1, col("input_hash")} = stable_hash_rev1(cell_sim_data(k + 1, :));
    end
end
end
