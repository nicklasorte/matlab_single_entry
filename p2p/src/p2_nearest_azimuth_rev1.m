function row = p2_nearest_azimuth_rev1(table_az, query_az)
%P2_NEAREST_AZIMUTH_REV1 Row of the nearest azimuth in a table, wrapping at 360.
%   row = P2_NEAREST_AZIMUTH_REV1(table_az, query_az) returns, for each
%   query azimuth (degrees), the row of table_az whose azimuth is nearest
%   on the circle. Part 2 rev16 uses it to look up required path loss in
%   part 0's azimuth table (PLAN_part2.md, P2-06).
%     - Wraps: 359.6 is nearest 0 (0.4 away), not 359 (0.6).
%     - Repeated azimuths (part 0's non-custom table repeats one): the
%       first row wins. A 360 row is the same azimuth as 0. Azimuths within
%       1e-9 degrees are the same azimuth (red team RT-06, 2026-12-21: a
%       45.3 typed separately sat 7e-15 from the table's 45.3 and interp1
%       stopped on "sample points must be unique").
%     - A tie goes to the lower azimuth, as nearestpoint_app does.
%   The output has the size of query_az.
%
%   Built-ins: uniquetol (absolute 1e-9 degrees), accumarray (first row
%   of each azimuth), interp1 ("previous", "next"), ismember. interp1(..., "nearest") errors on repeated sample points and
%   sends ties up, and nearestpoint_app doesn't wrap, so neither is used.

arguments
    table_az (:, 1) double {mustBeFinite, mustBeNonempty}
    query_az double {mustBeFinite}
end
[u, ~, g] = uniquetol(mod(table_az, 360), 1e-9, DataScale=1);   % sorted azimuths
first = accumarray(g, (1:numel(table_az)).', [], @min);         % first row of each azimuth
ue = [u - 360; u; u + 360];                             % one turn either side, for the wrap
fe = [first; first; first];
q = mod(query_az(:), 360);
lo = interp1(ue, ue, q, "previous");
hi = interp1(ue, ue, q, "next");
pick = hi;
use_lo = (q - lo) <= (hi - q);                          % tie -> lower azimuth
pick(use_lo) = lo(use_lo);
[~, loc] = ismember(pick, ue);
row = reshape(fe(loc), size(query_az));
end
