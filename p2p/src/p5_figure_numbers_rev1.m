function N = p5_figure_numbers_rev1(out)
%P5_FIGURE_NUMBERS_REV1 The numbers and headlines behind part 5's figures V8 to V17.
%   N = P5_FIGURE_NUMBERS_REV1(out) takes part5_zone_visuals_rev1's results.
%     typical    3 by 36: 25th, 50th, 75th percentile of the farthest point in
%                each 10-degree window, clockwise from the main beam (km)
%     reach50    [front behind]: distance out to which at least half of the
%                receivers exceed without a break, straight along the stack (km;
%                4 km cells; 0 if none)
%     any_km     receivers by 1: farthest point in any direction (km)
%     over100    [front behind any]: share of receivers with a zone of 100 km or more
%     rows       receivers by 36, longest zone first; columns -180 to 170
%                degrees from the main beam
%     gap_km     front minus back, largest first (receivers with both)
%     family     1 to 4 for each receiver, shortest zones first (NaN when a
%                window has no points); [] with fewer than 20 complete receivers
%     family_km  4 by 19: median distance of each family at 0 to 180 degrees
%     area_share 5 by 5: share of the exceeding area in each angle band (rows)
%                and distance band (columns); sums to 1
%     angle_edges, km_edges  the bands
%     drivers    names; rho, their Spearman correlation with the area
%     link_db    loss over free space, smallest first; stays, true where a
%                small shift doesn't clear a link over 20 dB
%     title      struct of headlines, one per figure
%   A family is a description of shapes, not a physical class. A correlation
%   isn't a cause: ground height, antenna height, and dish size go together.
%
%   Built-ins: prctile, sortrows, kmeans (its own seeded RandStream, so the
%   groups repeat), histcounts2 (considered; accumarray sums weights),
%   discretize, accumarray, corr.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    out (1, 1) struct
end
R = out.receivers;
B = out.by_step_km;
n = height(R);
N.typical = prctile(B, [25 50 75], 1);

st = out.stack;
N.reach50 = [run_out(st, 1), run_out(st, -1)];

N.any_km = max(B, [], 2);
of = @(v) mean(v(isfinite(v)) >= 100);
N.over100 = [of(R.front_km), of(R.back_km), of(N.any_km)];

[~, order] = sort(N.any_km, "descend", MissingPlacement="last");
N.rows = circshift(B(order, :), 18, 2);

gap = R.front_km - R.back_km;
N.gap_km = sort(gap(isfinite(gap)), "descend");

% Families: both sides averaged, so left and right don't split a shape
fold = (B(:, 1:19) + B(:, [1, 36:-1:19])) / 2;
full = all(isfinite(fold), 2);
N.family = [];
N.family_km = [];
if nnz(full) >= 20 && size(unique(fold(full, :), "rows"), 1) >= 4
    % RANDOM: the k-means starts, with a fixed seed, so the families repeat
    s = RandStream("mrg32k3a", Seed=1);
    g = kmeans(fold(full, :), 4, Replicates=20, MaxIter=500, Options=statset(Streams=s, UseSubstreams=false));
    [~, rank] = sort(accumarray(g, mean(fold(full, :), 2), [4 1], @mean));
    place(rank) = 1:4;
    N.family = NaN(n, 1);
    N.family(full) = place(g);
    N.family_km = NaN(4, 19);
    for k = 1:4
        N.family_km(k, :) = median(fold(N.family == k, :), 1);
    end
end

% Area by angle and distance: mean exceeding area per receiver in each cell
N.angle_edges = [0 10 45 90 140 180];
N.km_edges = [0 25 50 100 150 600];
a = discretize(abs(atan2d(st.x, st.y)), N.angle_edges);
d = discretize(hypot(st.x, st.y), N.km_edges);
w = st.share;
w(isnan(w)) = 0;
area = accumarray([a, d], w, [5 5]);
N.area_share = area / max(sum(area, "all"), eps);

N.drivers = ["Ground_Elevation_m", "rx_height", "ant_diamter_m", "fdr_dB"];
N.rho = corr(R{:, N.drivers}, R.area_km2, Type="Spearman", Rows="pairwise").';

ok = isfinite(R.link_excess_db);
[N.link_db, i] = sort(R.link_excess_db(ok));
shifted = R.link_excess_shifted_db(ok);
N.stays = shifted(i) > 20;

% Headlines
t.V8 = sprintf("The typical zone reaches %.0f km in the main beam and %.0f km straight behind", N.typical(2, 1), N.typical(2, 19));
t.V9 = sprintf("Half of the receivers still exceed %.0f km out in front, and %.0f km out behind", N.reach50(1), N.reach50(2));
t.V10 = sprintf("%.0f%% of zones reach 100 km or more in some direction, but only %.0f%% do straight behind", 100*N.over100(3), 100*N.over100(2));
t.V11 = sprintf("Every receiver's zone, longest first: the longest reaches %.0f km, the median %.0f km", ...
    max(N.any_km), median(N.any_km, "omitnan"));
t.V12 = sprintf("At %d of %d receivers, the zone is longer behind the antenna than in front", nnz(N.gap_km < 0), numel(N.gap_km));
if isempty(N.family)
    t.V13 = "";
else
    t.V13 = sprintf("The largest of four shape families holds %d of %d receivers", max(histcounts(N.family, 0.5:4.5)), nnz(full));
end
t.V14 = sprintf("%.0f%% of the exceeding area is more than 10 degrees off the main beam", 100*(1 - sum(N.area_share(1, :))));
names = ["ground height", "antenna height", "dish size", "FDR"];
[r, k] = max(abs(N.rho));
if isnan(r)
    t.V15 = "Area against four receiver values";
elseif r < 0.4
    t.V15 = sprintf("None of four receiver values tracks area closely; %s comes nearest (rank correlation %.2f)", names(k), N.rho(k));
else
    t.V15 = sprintf("Of these four values, %s goes most closely with area (rank correlation %.2f)", names(k), N.rho(k));
end
t.V16 = sprintf("Zones in front of and behind %d receivers, drawn to scale", nnz(isfinite(R.front_km) | isfinite(R.back_km)));
t.V17 = sprintf("%d of %d links lose more than 20 dB over free space, or %d after a small shift", ...
    nnz(N.link_db > 20), numel(N.link_db), nnz(N.stays));
N.title = t;
end

function km = run_out(st, sgn)
% Last cell with a share of 0.5 or more before the first one under it
on = find(st.x == 0 & sgn*st.y > 0);
[y, i] = sort(abs(st.y(on)));
low = find(~(st.share(on(i)) >= 0.5), 1);
if isempty(low)
    low = numel(y) + 1;
end
km = 0;
if low > 1
    km = y(low - 1);
end
end
