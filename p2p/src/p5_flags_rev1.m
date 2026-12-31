function T = p5_flags_rev1(T, opts)
%P5_FLAGS_REV1 Receivers whose data or result needs a cause, and labels that don't.
%   T = P5_FLAGS_REV1(T) adds these columns to part 5's receiver table:
%     flags         "; "-joined: "link blocked", "ground height", "azimuth",
%                   "link length", "short main beam", "search too short"
%     labels        "; "-joined, no cause needed: "unusual shape" (outside the
%                   99% limit of a robust fit on the logs of front_km and
%                   back_km), "front under first point" and "back
%                   under first point" (no simulated point exceeds there, so the
%                   zone ends short of the first one, front_first_km or
%                   back_first_km), "cut by coast or border"
%     review_order  1 is first, NaN with no flag: links that stay blocked
%                   after a small shift, then the most flags, then by place
%   T needs data_label1, place, front_km, back_km, boundary_status, clip_cut,
%   and p5_link_check_rev1's columns (NaN when the link check didn't run).
%   A flag isn't an error, and a receiver with no flag isn't proven correct.
%
%   Options (a value at its limit isn't flagged): link_db 20, ground_m 30,
%   azimuth_deg 5, length_km 1, front_km 10.
%
%   Built-ins: robustcov (Method "ogk", which draws no random numbers),
%   chi2inv, sortrows, join.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    T table
    opts.link_db (1, 1) double = 20   % Loss over free space that counts as blocked (dB)
    opts.ground_m (1, 1) double = 30   % Difference in ground height (m)
    opts.azimuth_deg (1, 1) double = 5   % Difference in azimuth (deg)
    opts.length_km (1, 1) double = 1   % Difference in link length (km)
    opts.front_km (1, 1) double = 10   % Main beam distance that counts as short (km)
end
blocked = T.link_excess_db > opts.link_db;           % NaN compares as false
hit = [blocked, abs(T.ground_diff_m) > opts.ground_m, abs(T.azimuth_diff_deg) > opts.azimuth_deg, ...
    abs(T.length_diff_km) > opts.length_km, T.front_km < opts.front_km & T.link_excess_db <= opts.link_db, ...
    T.boundary_status == "insufficient"];
T.flags = names_of(hit, ["link blocked", "ground height", "azimuth", "link length", "short main beam", "search too short"]);

unusual = false(height(T), 1);
both = T.front_km > 0 & T.back_km > 0;               % a zero has no log (red team ZV-07)
x = log([T.front_km(both), T.back_km(both)]);
if size(x, 1) >= 20 && rank(cov(x)) == 2             % too few points, or no spread, give no fit
    [~, ~, dist] = robustcov(x, Method="ogk");
    % ASSUMPTION: the logs of the front and back distances are close to a bivariate normal. About 1% of
    % ordinary sites are over this limit
    unusual(both) = dist.^2 > chi2inv(0.99, 2);
end
T.labels = names_of([unusual, T.front_km == 0, T.back_km == 0, T.clip_cut], ...
    ["unusual shape", "front under first point", "back under first point", "cut by coast or border"]);

T.review_order = NaN(height(T), 1);
k = find(any(hit, 2));
stays = T.link_excess_shifted_db(k) > opts.link_db;
[~, order] = sortrows([-double(stays), -sum(hit(k, :), 2), T.place(k)]);
T.review_order(k(order)) = 1:numel(k);
end

function s = names_of(hit, names)
% "; "-joined names of the true columns
parts = repmat(names + "; ", size(hit, 1), 1);
parts(~hit) = "";
s = strip(join(parts, "", 2), "right");
s = strip(s, "right", ";");
end
