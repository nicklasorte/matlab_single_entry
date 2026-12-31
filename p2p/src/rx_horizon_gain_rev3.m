function [gain_dbi, off_axis_deg, gmax_dbi] = rx_horizon_gain_rev3(app, azimuth_deg, gs_azimuth, gs_elevation, diameter_m, FreqMHz, efficiency)
%RX_HORIZON_GAIN_REV3 Gain of tilted dishes toward the horizon, by azimuth.
%   [gain_dbi, off_axis_deg, gmax_dbi] = RX_HORIZON_GAIN_REV3(app,
%       azimuth_deg, gs_azimuth, gs_elevation, diameter_m, FreqMHz,
%       efficiency)
%   returns the gain toward a transmitter on the horizon (0 degrees
%   elevation) at each azimuth, for P dishes aimed at gs_azimuth and
%   gs_elevation. The pattern is APEREC015V01 (Rec. ITU-R S.580-6, extended
%   as in Appendices 7 and 8 and Rec. ITU-R S.465-5), from
%   s580_ap30b_pattern_rev3. The peak gain is the aperture gain.
%
%   Inputs
%     azimuth_deg                         N-by-1, degrees
%     gs_azimuth, gs_elevation            1-by-P or scalar, degrees
%     diameter_m, FreqMHz, efficiency     1-by-P or scalar
%   Outputs
%     gain_dbi, off_axis_deg  N-by-P
%     gmax_dbi                1-by-P
%
%   The off-axis angle is the great-circle angle between the two directions.
%   Terrain that raises the horizon isn't included.
%
%   Rev3 gives the same bits as rev2, which takes one dish.
%
%   Built-ins: distance (great circle, in degrees; it needs arrays of one
%   size). aperture2gain considered; it takes an area, so the circular dish
%   formula is as short.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    azimuth_deg (:, 1) double {mustBeFinite}
    gs_azimuth (1, :) double {mustBeFinite}
    gs_elevation (1, :) double {mustBeInRange(gs_elevation, 0, 90)}
    diameter_m (1, :) double {mustBePositive}
    FreqMHz (1, :) double {mustBePositive}
    efficiency (1, :) double {mustBeInRange(efficiency, 0, 1, "exclude-lower")}
end
dish = zeros(size(gs_azimuth + gs_elevation + diameter_m + FreqMHz + efficiency)); %#ok<ELARLOG> 1-by-P after implicit expansion, on purpose
zero = zeros(numel(azimuth_deg), numel(dish));
% ASSUMPTION: every transmitter is on a flat horizon, at 0 deg elevation
off_axis_deg = distance("gc", zero, azimuth_deg + zero, gs_elevation + zero, gs_azimuth + zero);
lambda_m = 299792458./(FreqMHz*1e6);
% EQ: peak gain (dBi) = 10*log10(efficiency * (pi * diameter_m / lambda_m)^2)
gmax_dbi = (10*log10(efficiency.*(pi*diameter_m./lambda_m).^2) + 300) - 300 + dish;   % rounded as rev1 rounds it
gain_dbi = s580_ap30b_pattern_rev3(off_axis_deg, gmax_dbi, efficiency);
end
