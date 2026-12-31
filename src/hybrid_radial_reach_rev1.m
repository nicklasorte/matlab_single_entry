function reach_km = hybrid_radial_reach_rev1(wider_keyhole, az)
%HYBRID_RADIAL_REACH_REV1 Reach of each radial from part 0's keyhole table.
%   reach_km = HYBRID_RADIAL_REACH_REV1(wider_keyhole, az) returns, for each
%   azimuth in az (degrees), wider_keyhole column 3 (km) at the tabulated
%   azimuth (column 1) nearest to it on the circle, so 359.9 and 0.1 are
%   0.2 degrees apart. Ties go to the larger reach (an azimuth halfway between a
%   main-beam row and a side-lobe row keeps the main-beam reach). The table can be in any
%   order and can hold both 0 and 360.
%
%   Output: reach_km, the size of az.
%
%   Errors: single_entry:HybridGrid (table without 3 columns, or with an
%   azimuth or reach that isn't finite, or a negative reach).
%
%   Built-ins: mod, min, max (implicit expansion: table rows by radials).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    wider_keyhole (:, :) double
    az double {mustBeFinite}
end

if size(wider_keyhole, 2) < 3 || isempty(wider_keyhole) ...
        || any(~isfinite(wider_keyhole(:, [1 3])), "all") || any(wider_keyhole(:, 3) < 0)
    error("single_entry:HybridGrid", "wider_keyhole needs finite azimuth (column 1) and reach >= 0 km (column 3).");
end
d = abs(mod(az(:).' - wider_keyhole(:, 1) + 180, 360) - 180);
% Nearest row; on a tie (an azimuth halfway between rows) the larger reach
tie = d <= min(d, [], 1) + 1e-9;
% OUTPUT: reach at each azimuth (km), from the nearest row of the table
reach_km = reshape(max(tie .* wider_keyhole(:, 3), [], 1), size(az));
end
