function reach_km = p2_nearest_reach_rev1(table, az)
%P2_NEAREST_REACH_REV1 Reach of the nearest table row on the circle, vectorized.
%   reach_km = P2_NEAREST_REACH_REV1(table, az) returns, for each azimuth in
%   az (degrees), table column 3 (km) at the table azimuth (column 1)
%   nearest to it on the circle, ties to the larger reach: exactly the rule
%   of hybrid_radial_reach_rev1, which part 0's grid uses for each radial
%   (test_p2_nearest_reach_rev1 checks they agree). That function builds a
%   table-rows by azimuths matrix, which for a 0.1 degree table (3601 rows)
%   and every sim point of a site runs to hundreds of MB; this one sorts
%   the table once and finds each azimuth's two neighbours with interp1.
%     - Wraps: 359.6 is nearest 0 (0.4 away), not 359 (0.6).
%     - Azimuths within 1e-9 degrees are one azimuth, and 360 is 0; a
%       repeated azimuth takes the larger reach, as a tie does.
%     - A tie (within 1e-9 degrees) between the two neighbours takes the
%       larger reach.
%   The output has the size of az.
%
%   Errors: p2p:NearestReach (fewer than 3 columns, no rows, or an azimuth
%   or reach that isn't finite, or a negative reach).
%
%   Built-ins: uniquetol (absolute 1e-9 degrees), accumarray (largest reach
%   per azimuth), interp1 ("previous", "next", on row numbers), mod, max.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    table (:, :) double
    az double {mustBeFinite}
end
if size(table, 2) < 3 || isempty(table) || any(~isfinite(table(:, [1 3])), "all") || any(table(:, 3) < 0)
    error("p2p:NearestReach", "The table needs finite azimuths (column 1) and reaches >= 0 km (column 3).");
end
[a0, ~, g] = uniquetol(mod(table(:, 1), 360), 1e-9, DataScale=1);    % sorted azimuths
r0 = accumarray(g, table(:, 3), [], @max);
ae = [a0 - 360; a0; a0 + 360];                   % one turn either side, for the wrap
re = [r0; r0; r0];
n = (1:numel(ae)).';
q = mod(az(:), 360);
lo = interp1(ae, n, q, "previous");
hi = interp1(ae, n, q, "next");
d_lo = q - ae(lo);
d_hi = ae(hi) - q;
reach_km = re(hi);
use_lo = d_lo < d_hi - 1e-9;
reach_km(use_lo) = re(lo(use_lo));
% A tie takes the longer reach
tie = abs(d_lo - d_hi) <= 1e-9;
reach_km(tie) = max(re(lo(tie)), re(hi(tie)));
reach_km = reshape(reach_km, size(az));
end
