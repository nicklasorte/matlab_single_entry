function t = ras_allowed_columns_rev1(in, gain_dbi, pathloss_dB)
%RAS_ALLOWED_COLUMNS_REV1 Allowed EIRP and ERP for each protection level.
%   t = RAS_ALLOWED_COLUMNS_REV1(in, gain_dbi, pathloss_dB) returns a table
%   with allowed_eirp_dbm_<level> and allowed_erp_w_<level>, one row per
%   path loss, for the levels of in (read_ras_workbook_rev1):
%     EIRP = threshold - gain + path loss;  ERP = EIRP - 2.15 dB
%
%   DRAFT//PRE-DECISIONAL.

arguments
    in (1, 1) struct
    gain_dbi (:, 1) double {mustBeFinite}
    pathloss_dB (:, 1) double {mustBeFinite}
end
t = table();
for k = 1:height(in.Levels)
    eirp = ras_threshold_rev1(in.Levels.protect_dbw_m2_hz(k), in.Run.FreqMHz, in.Run.bs_bw_mhz) - gain_dbi + pathloss_dB;
    t.("allowed_eirp_dbm_" + in.Levels.level_name(k)) = eirp;
    t.("allowed_erp_w_" + in.Levels.level_name(k)) = 10.^((eirp - 2.15 - 30) / 10);
end
end
