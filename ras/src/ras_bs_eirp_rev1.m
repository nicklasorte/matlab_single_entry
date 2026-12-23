function [towers, by_azimuth, height_m] = ras_bs_eirp_rev1(environment, density_dbm_mhz, bw_mhz, opts)
%RAS_BS_EIRP_REV1 5G base station EIRP toward the horizon, from imt-matlab.
%   [towers, by_azimuth, height_m] = RAS_BS_EIRP_REV1(environment,
%       density_dbm_mhz, bw_mhz)
%   runs imt-matlab's Monte Carlo of one sector (runR23AasEirpCdfGrid, 2.7 GHz
%   option: beams steered at random users) and returns
%     towers      one row per density and case: eirp_case ("average" or
%                 "peak"), eirp_density_dbm_mhz (the sector's peak, as
%                 given), toward_horizon_dbm_mhz, eirp_dbm (in bw_mhz)
%     by_azimuth  azimuth_deg from the sector's boresight, and
%                 mean_below_peak_dB, the mean EIRP of that sector at the
%                 horizon relative to its peak
%     height_m    the model's antenna height for the environment
%
%   Cases
%     average  the mean power of all the site's sectors (three), averaged over
%              the direction of the telescope, times activity_factor. RA.769
%              levels are for 2000 s of integration, and the beams change
%              many times in that.
%     peak     one sector's peak EIRP. It's an upper bound for one sector:
%              the model steers beams at users below the horizon.
%   The horizon is elevation 0 degrees in imt-matlab's global frame.
%
%   EIRP scales with the density, so one Monte Carlo run serves them all. The
%   model's channel is 100 MHz in 2700-2800 MHz; the run assumes the same
%   power per MHz in its own band.
%
%   Name-value options
%     activity_factor  share of the time the base station transmits (default 1)
%     num_mc, seed     draws and random number seed (defaults 2000 and 1)
%
%   Errors: ras:BsEirp (the model isn't on the path, or a result isn't
%   finite), and imt-matlab's own errors.
%
%   Library: imt-matlab runR23AasEirpCdfGrid, imtBandDefaultParams.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    environment (1, 1) string {mustBeMember(environment, ["urban", "suburban"])}
    density_dbm_mhz (1, :) double {mustBeFinite, mustBeNonempty}
    bw_mhz (1, 1) double {mustBePositive}
    opts.activity_factor (1, 1) double {mustBePositive, mustBeLessThanOrEqual(opts.activity_factor, 1)} = 1
    opts.num_mc (1, 1) double {mustBePositive, mustBeInteger} = 2000
    opts.seed (1, 1) double {mustBeNonnegative, mustBeInteger} = 1
end
if exist("runR23AasEirpCdfGrid", "file") ~= 2
    error("ras:BsEirp", "imt-matlab isn't on the path; run setup_ras_rev1.");
end
params = imtBandDefaultParams("2p7ghz", environment);
height_m = params.deployment.bsHeight_m;
az = -180:5:175;                              % each direction once
out = runR23AasEirpCdfGrid(struct(band="2p7ghz", environment=char(environment), numMc=opts.num_mc, seed=opts.seed, ...
    azGridDeg=az, elGridDeg=0, outputFrame="global", percentiles=50, computePointingHeatmap=false));
below_peak = out.stats.mean_dBm(:) - out.stats.sectorEirpDbm;
if numel(below_peak) ~= numel(az) || any(~isfinite(below_peak)) || any(below_peak > 0)
    error("ras:BsEirp", "imt-matlab returned a mean EIRP that isn't finite or is above the sector's peak.");
end
by_azimuth = table(az(:), below_peak, VariableNames=["azimuth_deg", "mean_below_peak_dB"]);

% Averaged over direction, the sectors add up the same whatever way they point
average_dB = 10*log10(params.deployment.numSectorsPerSite * mean(10.^(below_peak/10)) * opts.activity_factor);
d = density_dbm_mhz(:);
n = numel(d);
towers = table([repmat("average", n, 1); repmat("peak", n, 1)], [d; d], [d + average_dB; d], ...
    VariableNames=["eirp_case", "eirp_density_dbm_mhz", "toward_horizon_dbm_mhz"]);
towers.eirp_dbm = towers.toward_horizon_dbm_mhz + 10*log10(bw_mhz);
end
