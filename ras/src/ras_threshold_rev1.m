function dbm = ras_threshold_rev1(spfd_dbw_m2_hz, FreqMHz, bw_mhz)
%RAS_THRESHOLD_REV1 Spectral power flux density limit as received power at 0 dBi.
%   dbm = RAS_THRESHOLD_REV1(spfd_dbw_m2_hz, FreqMHz, bw_mhz) returns the
%   power (dBm in bw_mhz) that a 0 dBi antenna receives at the limit, as
%   Recommendation ITU-R RA.769 relates its two threshold columns:
%     dbm = S + 10 log10(lambda^2 / (4 pi)) + 10 log10(bandwidth in Hz) + 30
%
%   Built-ins: physconst needs a toolbox the run doesn't, so c is typed in.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    spfd_dbw_m2_hz double {mustBeFinite}
    FreqMHz (1, 1) double {mustBePositive, mustBeFinite}
    bw_mhz (1, 1) double {mustBePositive, mustBeFinite}
end
lambda_m = 299792458 / (FreqMHz * 1e6);
dbm = spfd_dbw_m2_hz + 10*log10(lambda_m^2 / (4*pi)) + 10*log10(bw_mhz * 1e6) + 30;
end
