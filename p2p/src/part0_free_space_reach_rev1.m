function azi_table = part0_free_space_reach_rev1(azi_table, FreqMHz, allowance_db)
%PART0_FREE_SPACE_REACH_REV1 End each azimuth's search where free-space loss alone meets the requirement.
%   azi_table = PART0_FREE_SPACE_REACH_REV1(azi_table, FreqMHz, allowance_db)
%   takes part 0's azimuth table (column 1 azimuth, degrees; 2 required path
%   loss, dB; 3 reach, km) and returns it with:
%     column 3  the smaller of the reach and the free-space distance, where
%               20 log10(km) + 20 log10(MHz) + 32.45 = required + allowance
%     column 4  the reach as it came in, km
%   Past the free-space distance, path loss is over the requirement unless
%   it's more than allowance_db below free space, so no base station there
%   can exceed (Nick, 2026-12-23: "a hard cut of the fspl distance"). It
%   needs no terrain. On an azimuth where column 3 is under column 4, the
%   search is complete, and part 2's boundary check (p2_boundary_check_rev1)
%   doesn't treat the cut as the edge of the search.
%
%   The free-space distance is at least 2 km, so a very small zone keeps
%   points around the receiver.
%
%   Built-ins: log10, min, max. DRAFT//PRE-DECISIONAL.

arguments
    azi_table (:, 3) double {mustBeFinite}
    FreqMHz (1, 1) double {mustBePositive, mustBeFinite}
    allowance_db (1, 1) double {mustBeNonnegative, mustBeFinite}
end

% EQ: distance (km) = 10^((required + allowance - 32.45 - 20*log10(FreqMHz)) / 20), at least 2 km
free_space_km = max(2, 10.^((azi_table(:, 2) + allowance_db - 32.45 - 20*log10(FreqMHz)) / 20));
azi_table(:, 4) = azi_table(:, 3);
azi_table(:, 3) = min(azi_table(:, 3), free_space_km);
end
