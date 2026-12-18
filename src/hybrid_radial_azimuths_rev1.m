function az = hybrid_radial_azimuths_rev1(anchor_deg, step_deg, fine_halfwidth_deg, fine_step_deg)
%HYBRID_RADIAL_AZIMUTHS_REV1 Radial azimuths anchored on boresight, with an optional fine sector.
%   az = HYBRID_RADIAL_AZIMUTHS_REV1(anchor_deg, step_deg) returns azimuths
%   anchor_deg + k*step_deg, k = 0, 1, ..., 360/step_deg - 1, wrapped into
%   [0, 360), as a sorted row. One of them is anchor_deg exactly (mod 360).
%   step_deg must divide 360, so the radials are evenly spaced all the way
%   around.
%
%   az = HYBRID_RADIAL_AZIMUTHS_REV1(anchor_deg, step_deg,
%       fine_halfwidth_deg, fine_step_deg) adds anchor_deg +
%   (-fine_halfwidth_deg:fine_step_deg:fine_halfwidth_deg). Azimuths within
%   1e-9 degrees of each other count as one.
%
%   Errors: single_entry:HybridGrid (step_deg doesn't divide 360).
%
%   Built-ins: mod, uniquetol.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    anchor_deg (1, 1) double {mustBeFinite}
    step_deg (1, 1) double {mustBePositive, mustBeFinite}
    fine_halfwidth_deg (1, 1) double {mustBeNonnegative, mustBeFinite} = 0
    fine_step_deg (1, 1) double {mustBePositive, mustBeFinite} = 0.1
end

n = 360 / step_deg;
if abs(n - round(n)) > 1e-9
    error("single_entry:HybridGrid", "radial_step_deg (%g) must divide 360.", step_deg);
end
az = anchor_deg + (0:round(n) - 1) * step_deg;
if fine_halfwidth_deg > 0
    k = floor(fine_halfwidth_deg / fine_step_deg + 1e-9);
    az = [az, anchor_deg + (-k:k) * fine_step_deg];
end
az = mod(az, 360);
az(az >= 360 - 1e-9) = 0;          % mod can return 360 - eps for -eps
az = uniquetol(az, 1e-9, DataScale=1);
end
