function array_ant_gain = part0_appendix8_pattern_rev1(FreqMHz, ant_diamter_m, ant_gain_dBi, phi_array)
%PART0_APPENDIX8_PATTERN_REV1 RR Appendix 8, Annex 3 gain for part 0, from matlab_antenna_patterns.
%   array_ant_gain = PART0_APPENDIX8_PATTERN_REV1(FreqMHz, ant_diamter_m,
%       ant_gain_dBi, phi_array)
%   returns [phi (degrees), gain (dBi)], one row per angle, in the layout
%   part 0 rev13 and part0_appendix8_azi_gain_rev2 use. The gain comes from
%   antenna_ap8_annex3_rev1 (matlab_antenna_patterns 1f43413), which picks
%   the equations by D/lambda as the Annex does (Nick, 2026-12-21). It
%   replaces itu_antenna_appendix8_annex3_rev2, which picked them by gain
%   >= 48 dBi and stopped for a dish under 48 dBi with D/lambda >= 100.
%
%   Built-ins: none needed beyond the library call; this only keeps part 0's
%   [phi gain] layout so the azimuth step is unchanged.

arguments
    FreqMHz (1, 1) double {mustBePositive}
    ant_diamter_m (1, 1) double {mustBePositive}
    ant_gain_dBi (1, 1) double {mustBeFinite}
    phi_array double {mustBeFinite}
end
phi = phi_array(:);
array_ant_gain = [phi, antenna_ap8_annex3_rev1(phi, ant_gain_dBi, FreqMHz, d_m=ant_diamter_m)];
end
