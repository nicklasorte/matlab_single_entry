function pathloss = seadlib_error_level_rev1(pathloss, prop_mode)
%SEADLIB_ERROR_LEVEL_REV1 Give every failed SEADLib path a loss of 9999 dB.
%   pathloss = SEADLIB_ERROR_LEVEL_REV1(pathloss, prop_mode) takes the
%   N-by-K loss (dB) and the N-by-1 or wider mode of
%   ITMP2P_mechanism_rev4_embed_height. SEADLib marks a failed path with
%   exactly 1000 or 999 dB, a loss that isn't finite, or mode 999 or 333.
%   Those become 9999 dB (the whole row for a mode), and every other value
%   is unchanged. A real loss can pass 1000 dB behind steep terrain, so
%   part 1 rejects 9999 dB and more, not 999 (Nick, 2026-12-23).
%
%   Built-ins: ismember, isfinite.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    pathloss (:, :) double
    prop_mode (:, :) double {mustMatchRows(prop_mode, pathloss)}
end

% ASSUMPTION: a loss of exactly 999 or 1000 dB is an error code, not a path loss
pathloss(~isfinite(pathloss) | pathloss == 999 | pathloss == 1000) = 9999;
pathloss(ismember(prop_mode(:, 1), [999 333]), :) = 9999;
end

function mustMatchRows(a, b)
% Stop when a doesn't have one row for each path of b. A shorter one would be used without an error
if size(a, 1) ~= size(b, 1)
    error("p2p:SeadlibError", "Expected one mode for each path: %d. Got %d.", size(b, 1), size(a, 1));
end
end
