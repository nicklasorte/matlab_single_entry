function array_gain = itu_antenna_appendix8_annex3_rev2(app, FreqMHz, ant_diamter_m, ant_gain_dBi, phi_array)
%ITU_ANTENNA_APPENDIX8_ANNEX3_REV2 ITU RR Appendix 8, Annex 3 antenna gain, vectorized.
%   SUPERSEDED (2026-12-21): part 0 uses part0_appendix8_pattern_rev1, which
%   calls antenna_ap8_annex3_rev1 in matlab_antenna_patterns (equations picked
%   by D/lambda, as the Annex does). Kept for its tests and earlier results.
%   array_gain = ITU_ANTENNA_APPENDIX8_ANNEX3_REV2(app, FreqMHz,
%       ant_diamter_m, ant_gain_dBi, phi_array)
%   returns [phi (degrees), gain (dBi)], one row per element of phi_array,
%   the same values as itu_antenna_appendix8_annex3 (matlab_single_entry
%   lib/ at 0e2928f) without its loop over angles. The branches are the
%   same: option A (G >= 48 dBi and D/lambda >= 100), option B (G < 48 dBi
%   and D/lambda < 100), option C (G >= 48 dBi, any D/lambda).
%
%   Errors: p2p:Appendix8 (an angle outside 0 to 180 degrees, or G < 48 dBi
%   with D/lambda >= 100, which has no branch). The original paused there.
%
%   Built-ins: logical indexing. The wavelength is c/f with c = 299,792,458
%   m/s, the value freq2wavelen uses, so no toolbox beyond MATLAB is needed
%   (freq2wavelen is in Phased Array System Toolbox).

arguments
    app %#ok<INUSA> app keeps the shared call signature
    FreqMHz (1, 1) double {mustBePositive}
    ant_diamter_m (1, 1) double {mustBePositive}
    ant_gain_dBi (1, 1) double {mustBeFinite}
    phi_array double {mustBeFinite}
end
phi = phi_array(:);
if any(phi < 0 | phi > 180)
    error("p2p:Appendix8", "Angles must be 0 to 180 degrees.");
end
wavelen_m = 299792458/(FreqMHz*10^6);   % c/f, the speed of light freq2wavelen uses (no Phased Array toolbox)
g_max = ant_gain_dBi;
d_lambda = ant_diamter_m/wavelen_m;
g1 = 2 + 15*log10(d_lambda);
phi_m = ((20*wavelen_m)/ant_diamter_m)*sqrt(g_max - g1);
phi_r = 15.85*(d_lambda^(-0.6));

gain = NaN(size(phi));
main = phi > 0 & phi < phi_m;
gain(phi == 0) = g_max;
gain(main) = g_max - 2.5*10^(-3)*((d_lambda*phi(main)).^2);
if ant_gain_dBi >= 48                     % options A and C use the same formulas
    edge = phi_r;
    side = @(p) 32 - 25*log10(p);
    back = -10;
elseif d_lambda < 100                     % option B
    edge = 100*(wavelen_m/ant_diamter_m);
    side = @(p) 52 - 10*log10(d_lambda) - 25*log10(p);
    back = 10 - 10*log10(d_lambda);
else
    error("p2p:Appendix8", "No Appendix 8 branch for G %.1f dBi with D/lambda %.1f.", ant_gain_dBi, d_lambda);
end
near = phi >= phi_m & phi < edge;
far = phi >= edge & phi < 48;
gain(near) = g1;
gain(far) = side(phi(far));
gain(phi >= 48 & phi <= 180) = back;
array_gain = [phi, gain];
end
