function keep = hybrid_thin_radials_rev1(az_rows, dist_km, anchor_deg, step_deg, grid_spacing, sector_halfwidth_deg)
%HYBRID_THIN_RADIALS_REV1 Thin radial points near the center, keep the main-beam sector.
%   keep = HYBRID_THIN_RADIALS_REV1(az_rows, dist_km, anchor_deg, step_deg,
%       grid_spacing, sector_halfwidth_deg)
%   returns a logical mask of the radial points to keep, so points from
%   neighboring radials are no closer than grid_spacing, the square grid's
%   own spacing:
%     - Radial k is the one at anchor_deg + k*step_deg (k = 0 is the anchor),
%       of N = 360/step_deg radials. At distance r, a radial point is kept
%       when k is a multiple of m, the first number in the divisor chain
%       of N (cumprod of its prime factors, smallest first; for 360:
%       1 2 4 8 24 72 360) at or above grid_spacing / (r * step in
%       radians). So kept radials are evenly spaced, the arc between them
%       is at least grid_spacing, every radial is kept past
%       grid_spacing/step in radians (286 km for 5 km and 1 degree), the
%       anchor radial is always kept, and a radial kept at one distance is
%       kept at every larger distance.
%     - Every point within sector_halfwidth_deg of anchor_deg is kept,
%       including radials that aren't on the step (the fine sector).
%
%   Inputs: az_rows (degrees) and dist_km (km), one per radial point, same
%   size; anchor_deg; step_deg (degrees between radials); grid_spacing (km);
%   sector_halfwidth_deg (degrees, 0 for no sector).
%
%   Errors: single_entry:HybridGrid (sizes differ).
%
%   Built-ins: mod, ceil, deg2rad, factor, cumprod.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    az_rows double {mustBeFinite}
    dist_km double {mustBeFinite, mustBePositive}
    anchor_deg (1, 1) double {mustBeFinite}
    step_deg (1, 1) double {mustBePositive, mustBeFinite}
    grid_spacing (1, 1) double {mustBePositive, mustBeFinite}
    sector_halfwidth_deg (1, 1) double {mustBeNonnegative, mustBeFinite}
end

if numel(az_rows) ~= numel(dist_km)
    error("single_entry:HybridGrid", "az_rows and dist_km need one value per point (%d and %d).", numel(az_rows), numel(dist_km));
end
off = mod(az_rows - anchor_deg, 360);              % 0 to 360, clockwise from the anchor
k = off / step_deg;
on_step = abs(k - round(k)) < 1e-6;
n_rad = round(360 / step_deg);
k = mod(round(k), n_rad);
% m from a chain of divisors of n_rad (360: 1 2 4 8 24 72 360), the first at
% or above the need, so kept radials are evenly spaced around the circle
% (no short gap at the wrap) and nested (each m divides the larger ones).
chain = cumprod([1, sort(factor(n_rad))]);
% EQ: keep one radial in every grid_spacing / (dist_km * step in rad), rounded up, so neighbors on a
% circle are not closer than grid_spacing
need = ceil(grid_spacing ./ (dist_km(:) * deg2rad(step_deg)) - 1e-9);
m = chain(min(numel(chain), 1 + sum(need > chain, 2)));
m = reshape(m, size(k));
in_sector = min(off, 360 - off) <= sector_halfwidth_deg + 1e-9;
keep = (on_step & mod(k, m) == 0) | in_sector;
end
