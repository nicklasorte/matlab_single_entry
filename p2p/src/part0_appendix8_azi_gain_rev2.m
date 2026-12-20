function array_azi_gain = part0_appendix8_azi_gain_rev2(app, array_ant_gain, gs_azimuth, gs_elevation, tf_square)
%PART0_APPENDIX8_AZI_GAIN_REV2 Appendix 8 gain at azimuths 0:1:360, vectorized.
%   array_azi_gain = PART0_APPENDIX8_AZI_GAIN_REV2(app, array_ant_gain,
%       gs_azimuth, gs_elevation, tf_square)
%   returns the gain (dBi) at each azimuth 0:1:360 (361-by-1), with the
%   same results as part 0 rev12's two loops over azimuth (rev13 lines
%   494-525) and none of their loop:
%     tf_square 1: angle = gs_elevation inside the elevation, else the
%       smaller of |gs_azimuth - gs_elevation| and |gs_azimuth - azimuth|
%     tf_square 0: angle = sqrt(|gs_azimuth - azimuth|^2 + gs_elevation^2)
%   and the gain is the row of array_ant_gain nearest that angle. The
%   Rev2 wraps the azimuth difference at 360 degrees (Nick, 2026-12-19;
%   red team RT-17), as part0_f1245_pattern_rev1 does: boresight 355 and
%   azimuth 5 are 10 degrees apart, not 350. Otherwise the same as rev1.
%
%   Built-ins: mod, abs, min, sqrt; nearestpoint_app takes a vector.

arguments
    app
    array_ant_gain (:, 2) double
    gs_azimuth (1, 1) double {mustBeFinite}
    gs_elevation (1, 1) double {mustBeFinite}
    tf_square (1, 1) double   % 1 square pattern; any other value the sqrt rule, as rev12's if/else
end
array_azi = (0:1:360).';
delta_azi = abs(mod(array_azi - gs_azimuth + 180, 360) - 180);   % 0 to 180 degrees
if tf_square == 1
    delta_ele = abs(gs_azimuth - gs_elevation);
    min_azi = min(delta_ele, delta_azi);
    min_azi(delta_azi < gs_elevation) = gs_elevation;
else
    min_azi = sqrt(delta_azi.^2 + gs_elevation^2);
end
nn_idx = nearestpoint_app(app, min_azi, array_ant_gain(:, 1));
array_azi_gain = array_ant_gain(nn_idx(:), 2);
end
