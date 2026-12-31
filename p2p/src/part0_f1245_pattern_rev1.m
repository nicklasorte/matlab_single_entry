function [custom_antenna_pattern, phi_deg, G_dBi] = part0_f1245_pattern_rev1(app, temp_single_cell_sim_data, data_header, FreqMHz)
%PART0_F1245_PATTERN_REV1 ITU-R F.1245 gain by azimuth, pointed at gs_azimuth, for part 0.
%   [custom_antenna_pattern, phi_deg, G_dBi] = PART0_F1245_PATTERN_REV1(app,
%       temp_single_cell_sim_data, data_header, FreqMHz)
%   returns the receive antenna gain at each azimuth around the site, from
%   antenna_f1245_rev1 (matlab_antenna_patterns, ITU-R F.1245-3) with the
%   site's own main-beam gain and diameter, at FreqMHz (the location's one
%   frequency, the same that ITM uses), at the exact angle off boresight:
%     azimuths  0:0.1:359.9 degrees, plus gs_azimuth itself, sorted, so the
%               main beam is sampled exactly and max(gain) = rx_ant_gain_mb
%     phi       abs(mod(azimuth - gs_azimuth + 180, 360) - 180)
%   It replaces part 0 rev10's F.1245 block, which used the older
%   calc_antenna_f1245_rev1 with a fixed 1.8 m dish, at FreqMHz, and
%   rotated the pattern with circshift by an array index (0.1 degree off,
%   plus the rounding of gs_azimuth to the 0.1 degree grid).
%
%   Inputs
%     temp_single_cell_sim_data  one row of cell_sim_data (1-by-N cell)
%     data_header                cell_sim_data(1,:)' (column names)
%     FreqMHz                    the location's FreqMHz (MHz), from its
%                                cell_sim_data row
%
%   Columns read: rx_ant_gain_mb, gs_azimuth (required); ant_diamter_m
%   (blank or NaN: F.1245 Note 2 sets D/lambda from the gain).
%
%   Outputs
%     custom_antenna_pattern  M-by-2 [azimuth (deg), gain (dBi)], sorted
%     phi_deg, G_dBi          the pattern against angle off boresight,
%                             0:0.1:180 degrees (for part 0's plot)
%
%   Errors: p2p:Part0Pattern (a required column missing or not a finite
%   scalar), and antenna_f1245_rev1's errors (frequency outside 1 to
%   86 GHz, gain below G1).
%
%   Built-ins: matches, mod, sort, unique.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    temp_single_cell_sim_data cell
    data_header cell
    FreqMHz (1, 1) double {mustBePositive, mustBeFinite}
end

gmax_dbi = required_value(temp_single_cell_sim_data, data_header, "rx_ant_gain_mb");
gs_azimuth = mod(required_value(temp_single_cell_sim_data, data_header, "gs_azimuth"), 360);
d_m = optional_value(temp_single_cell_sim_data, data_header, "ant_diamter_m");
f_mhz = FreqMHz;   % one frequency for ITM and the antenna

azimuth_deg = unique([(0:0.1:359.9).'; gs_azimuth]);   % sorted; repeats dropped
phi = abs(mod(azimuth_deg - gs_azimuth + 180, 360) - 180);
phi_deg = 0:0.1:180;
if isnan(d_m)
    gain = antenna_f1245_rev1(phi, gmax_dbi, f_mhz);
    G_dBi = antenna_f1245_rev1(phi_deg, gmax_dbi, f_mhz);
else
    gain = antenna_f1245_rev1(phi, gmax_dbi, f_mhz, d_m=d_m);
    G_dBi = antenna_f1245_rev1(phi_deg, gmax_dbi, f_mhz, d_m=d_m);
end
custom_antenna_pattern = [azimuth_deg, gain];
end

function v = required_value(row, header, name)
% The value of a column. Stops when it is blank
v = optional_value(row, header, name);
if isnan(v)
    error("p2p:Part0Pattern", "%s must be a finite number.", name);
end
end

function v = optional_value(row, header, name)
% The value of a column, or NaN when the column is missing or blank
idx = find(matches(string(header), name));
if numel(idx) > 1
    error("p2p:Part0Pattern", "cell_sim_data has %d %s columns.", numel(idx), name);
end
v = NaN;
if isempty(idx) || isempty(row{idx})
    return
end
x = row{idx};
if ~(isnumeric(x) && isscalar(x)) || isinf(x)
    error("p2p:Part0Pattern", "%s must be a finite number or blank.", name);
end
v = double(x);
end
