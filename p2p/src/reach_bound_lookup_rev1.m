function bound_km = reach_bound_lookup_rev1(dist_km, loss_db, required_db, margin_db)
%REACH_BOUND_LOOKUP_REV1 First distance where a loss table reaches each requirement plus a margin.
%   bound_km = REACH_BOUND_LOOKUP_REV1(dist_km, loss_db, required_db, margin_db)
%   returns, for each element of required_db, the first distance in dist_km
%   whose loss_db is at least required_db + margin_db. A dip in the table
%   after the first crossing doesn't move the answer.
%
%   Inputs
%     dist_km      distances (km), increasing
%     loss_db      loss at each distance (dB), same size as dist_km
%     required_db  required path loss (dB), any size
%     margin_db    margin added to every requirement (dB), scalar
%
%   Output: bound_km, the size of required_db.
%
%   Errors: p2p:ReachBound (a requirement plus margin above the table's
%   largest loss; raise max_itm_dist_km).
%
%   Built-ins: cummax, unique, interp1 ('next'). The running maximum makes
%   "first loss >= x" a lookup on an increasing curve; interp1 'next'
%   returns the first table row at or past x.

arguments
    dist_km (:, 1) double {mustBeFinite}
    loss_db (:, 1) double {mustBeFinite}
    required_db double {mustBeFinite}
    margin_db (1, 1) double {mustBeFinite}
end
if numel(dist_km) ~= numel(loss_db) || numel(dist_km) < 2 || any(diff(dist_km) <= 0)
    error("p2p:ReachBound", "dist_km must increase and match loss_db.");
end
target = required_db + margin_db;
if any(target(:) > max(loss_db))
    error("p2p:ReachBound", "Required path loss plus %.1f dB reaches %.1f dB, above the table's %.1f dB at %.1f km; raise max_itm_dist_km.", ...
        margin_db, max(target(:)), max(loss_db), dist_km(end));
end
running_max = cummax(loss_db);
[level, first_row] = unique(running_max, "first");
if isscalar(level)                          % flat table: every target is at or below it
    row = repmat(first_row, size(target));
else
    row = interp1(level, first_row, target, "next");
    row(target <= level(1)) = first_row(1);
end
bound_km = reshape(dist_km(row), size(required_db));
end
