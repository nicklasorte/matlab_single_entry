function [dpa_threshold, required_pathloss] = part0_dpa_threshold_rev1(app, temp_single_cell_sim_data, data_header, bs_eirp_reductions)
%PART0_DPA_THRESHOLD_REV1 Receiver threshold and boresight required path loss for one location, from cell_sim_data.
%   [dpa_threshold, required_pathloss] = PART0_DPA_THRESHOLD_REV1(app,
%       temp_single_cell_sim_data, data_header, bs_eirp_reductions)
%   computes, as init_p2p_example_rev109_github (nicklasorte/p2p_adjacent)
%   does in its last loop over cell_sim_data:
%     dpa_threshold     = -138.7 + 10*log10(rx_if_bw_mhz) + 10*log10(Noise_TempK)
%                         + in_ratio + X_POL_dB - rx_ant_gain_mb + fdr_dB   (dBm)
%     required_pathloss = ceil(bs_eirp_reductions - dpa_threshold)          (dB)
%   -138.7 dBm is kTB for 1 MHz at 1 K (10*log10(1.38e-23 * 1e6) + 30).
%   The threshold is at the antenna's main beam (rx_ant_gain_mb is taken
%   out here); part 0 adds the normalized pattern off boresight. The one
%   exception is Antenna_Pattern_Str 'itu_antenna_appendix8_annex3' and, since
%   part 0 rev15, 'itu_antenna_aperec015v01': part 0
%   keeps those patterns' absolute gain, so the gain term is 0 here, as in
%   build_cell_sim_data_rev1 (red team RT-01, 2026-12-19).
%
%   Inputs
%     temp_single_cell_sim_data  one row of cell_sim_data (1-by-N cell)
%     data_header                cell_sim_data(1,:)' (column names)
%     bs_eirp_reductions         base station EIRP (dBm in the carrier
%                                bandwidth), the Rev folder's value
%
%   Columns read: rx_if_bw_mhz, Noise_TempK, in_ratio, X_POL_dB,
%   rx_ant_gain_mb, fdr_dB, and Antenna_Pattern_Str and
%   TF_Custom_Ant_Pattern when present.
%
%   Errors: p2p:Part0Threshold (a column missing, a value not a finite
%   scalar, or rx_if_bw_mhz or Noise_TempK not positive, or one of the two
%   patterns above with TF_Custom_Ant_Pattern 0: the row says two things).
%
%   Built-ins: matches, log10, ceil.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    temp_single_cell_sim_data cell
    data_header cell
    bs_eirp_reductions (1, 1) double {mustBeFinite}
end

rx_bw_mhz = column_value(temp_single_cell_sim_data, data_header, "rx_if_bw_mhz");
rx_temp_k = column_value(temp_single_cell_sim_data, data_header, "Noise_TempK");
in_ratio = column_value(temp_single_cell_sim_data, data_header, "in_ratio");
x_pol_dB = column_value(temp_single_cell_sim_data, data_header, "X_POL_dB");
rx_ant_gain = column_value(temp_single_cell_sim_data, data_header, "rx_ant_gain_mb");
pattern_idx = find(matches(string(data_header), "Antenna_Pattern_Str"), 1);
name = "";
if ~isempty(pattern_idx)
    name = string(temp_single_cell_sim_data{pattern_idx});
end
custom_idx = find(matches(string(data_header), "TF_Custom_Ant_Pattern"), 1);
if ismember(name, ["itu_antenna_appendix8_annex3", "itu_antenna_aperec015v01"])
    if ~isempty(custom_idx) && ~isequal(double(temp_single_cell_sim_data{custom_idx}), 1)
        error("p2p:Part0Threshold", "Antenna_Pattern_Str is %s, but TF_Custom_Ant_Pattern isn't 1. For a flat gain, set " + ...
            "Antenna_Pattern_Str to flat_gain and TF_Custom_Ant_Pattern to 1.", name);
    end
    rx_ant_gain = 0;   % part 0 keeps these patterns' absolute gain
end
fdr_dB = column_value(temp_single_cell_sim_data, data_header, "fdr_dB");
if rx_bw_mhz <= 0 || rx_temp_k <= 0
    error("p2p:Part0Threshold", "rx_if_bw_mhz (%g) and Noise_TempK (%g) must be positive.", rx_bw_mhz, rx_temp_k);
end

% EQ: threshold (dBm in the receiver bandwidth) = -138.7 + 10*log10(rx_bw_mhz) + 10*log10(rx_temp_k)
% + I/N (dB) + polarization loss (dB) - peak gain (dBi) + FDR (dB)
% CHECK: -138.7 stands for thermal noise in 1 MHz at 1 K, but 10*log10(1.38e-23*1e6) + 30 is -138.60
% dBm. The threshold is 0.10 dB lower than that, so zones are slightly larger
dpa_threshold = -138.7 + 10*log10(rx_bw_mhz) + 10*log10(rx_temp_k) + in_ratio + x_pol_dB - rx_ant_gain + fdr_dB;
% EQ: required path loss (dB) = EIRP (dBm in the carrier bandwidth) - threshold (dBm), rounded up to
% a whole dB
required_pathloss = ceil(bs_eirp_reductions - dpa_threshold);
end

function v = column_value(row, header, name)
% One finite number from the named column of the row
idx = find(matches(string(header), name));
if numel(idx) ~= 1
    error("p2p:Part0Threshold", "cell_sim_data needs exactly one %s column (found %d).", name, numel(idx));
end
v = row{idx};
if ~(isnumeric(v) && isscalar(v) && isfinite(v))
    error("p2p:Part0Threshold", "%s must be a finite number.", name);
end
v = double(v);
end
