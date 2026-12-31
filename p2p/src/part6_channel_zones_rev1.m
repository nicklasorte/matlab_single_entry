function out = part6_channel_zones_rev1(app, rev_folders, links, opts)
%PART6_CHANNEL_ZONES_REV1 Which 5G channels each receiver blocks, and the free channels in each PEA.
%   out = PART6_CHANNEL_ZONES_REV1(app, rev_folders, links, reliability=50, mitigation_dB=0)
%   Runs after part 1. It reads the saved points and path loss and calculates
%   neither again: for one receiver, a change of 5G channel changes the required path
%   loss by the same dB at every azimuth, so it works like a mitigation.
%     rev_folders  one Rev folder, or the list that together holds the run
%     links        the links table (read_p2p_links_rev1)
%   Rules (Nick, 2026-12-25)
%     - Same 5G power per MHz as the run
%     - Radial zones. A zone meets a PEA on any overlap, and an urban area when it
%       holds the centroid of one of its census tracts
%     - The limit between channels is a flat -13 dBm/MHz, conducted
%
%   Name-value options
%     reliability, mitigation_dB  required; every combination is made
%     zone_type     ["radial", "radial_unfilled"] (default): with part 2's fill of
%                   directions near the receiver, and without it
%     channels_mhz  25 (default): the 5G channel size, or several sizes, for example
%                   [25 50 100]. Each size gets its own tables. Channels start at the low
%                   edge of band_mhz and every step_mhz after it, or every channel size if
%                   that's smaller, as long as they fit. So 25 gives 11 channels side by
%                   side, and 100 gives 8 that overlap: every place for a 100 MHz
%                   channel made of 25 MHz blocks. Or give the channels themselves: rows of
%                   low and high edges in MHz
%     step_mhz      25: the license block, for channels wider than it
%     band_mhz      [7125 7400]
%     limits        rows of low MHz, high MHz, dBm/MHz. Default: -13 inside the band
%                   (47 CFR 27.53(l)'s limit) and to 20 MHz past it, -30 for the
%                   next 10 MHz, then -40 (NTIA's limits above 7400 MHz, mirrored
%                   below 7125 MHz as the run's own mask is)
%     compare_dB    45: a second case, in which a base station is this many dB down
%                   outside its channel and inside band_mhz, and limits apply
%                   outside the band; [] for none
%     ranges_mhz    [7125 7250; 7250 7400]: free MHz is also counted in each
%     tf_finished_only  false; true leaves out receivers that part 1 hasn't finished
%     tf_plot       true: figures V18 and V19
%     ua_test       "center" (default): a zone counts in an urban area when it holds
%                   the center of one of its tracts. "boundary": when it overlaps
%                   the area at all, which reads census.ua_boundary or the
%                   census_2020_dataset files
%     out_folder    default <first Rev folder>_part6
%     census        struct with tracts, ua, pea (tests)
%     run_options   the transmit and receiver options (default: p6_run_options_rev1)
%
%   Status of a receiver on a channel
%     "blocks"          a simulated point exceeds the threshold, or the channel
%                       overlaps the receiver's bandwidth (then at least 1 km)
%     "close-in check"  no point does, but free-space loss alone doesn't clear the
%                       threshold beyond 0.1 km. Points start at 1 km
%     "clear"           neither
%
%   Returns a struct array, one per case and combination, with name, zone_type, folder,
%   reliability, mitigation_dB, and these tables, each also a CSV file:
%     receiver_channels, pea_channels, urban_area_channels, pea_free_spectrum,
%     channel_summary, summary
%   and zones (not written): one row per receiver and channel it blocks, with the
%   columns that part4_clearing_lists_rev1's zones option takes, and channel.
%   A zone that reaches under 30 km rests on few points (low_confidence).
%   low_confidence_only marks an area and channel that only such zones block.
%   comparison.csv in out_folder has every summary, one row each.
%   channel_lists.xlsx has the ones to read. They hold GMF numbers: keep them
%   private. "Free" covers only these receivers, one base station at a time. It says
%   nothing about other systems in the band or interference into 5G.
%   free_overlap_only counts only channels that overlap a receiver as blocked.
%
%   Errors: p2p:Part6Inputs, and those of p2_load_site_rev1 and
%   p2p_rev_receivers_rev1.
%
%   Built-ins: sparse products, splitapply, writetable, inpolygon; the work is in
%   the p6_ functions.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folders (:, 1) string {mustBeFolder, mustBeNonempty}
    links table
    opts.reliability (1, :) double {mustBeNonempty, mustBeFinite}
    opts.mitigation_dB (1, :) double {mustBeNonempty, mustBeFinite, mustBeNonnegative}
    opts.zone_type (1, :) string {mustBeMember(opts.zone_type, ["radial", "radial_unfilled"]), mustBeNonempty} = ["radial", "radial_unfilled"]
    opts.channels_mhz double {mustBeFinite, mustBeNonempty} = 25
    opts.step_mhz (1, 1) double {mustBePositive, mustBeFinite} = 25
    opts.band_mhz (1, 2) double {mustBeFinite} = [7125 7400]
    opts.limits (:, 3) double = [-Inf 7095 -40; 7095 7105 -30; 7105 7420 -13; 7420 7430 -30; 7430 Inf -40]
    opts.compare_dB double {mustBeScalarOrEmpty, mustBePositive} = 45
    opts.ranges_mhz (:, 2) double = [7125 7250; 7250 7400]
    opts.tf_finished_only (1, 1) logical = false
    opts.tf_plot (1, 1) logical = true
    opts.ua_test (1, 1) string {mustBeMember(opts.ua_test, ["center", "boundary"])} = "center"
    opts.out_folder (1, 1) string = ""
    opts.census struct = struct([])
    opts.run_options struct = struct([])
end
if ~all(isfield(opts, ["reliability", "mitigation_dB"]))
    error("p2p:Part6Inputs", "Set reliability and mitigation_dB.");
end
rev_folders = strip(rev_folders, "right", filesep);
if opts.out_folder == ""
    opts.out_folder = rev_folders(1) + "_part6";
end
if any(startsWith(full_path(opts.out_folder) + filesep, arrayfun(@full_path, rev_folders) + filesep))
    error("p2p:Part6Inputs", "out_folder can't be inside a Rev folder: every subfolder there is read as a site.");
end
plans = channel_plans(opts.channels_mhz, opts.step_mhz, opts.band_mhz);
o = opts.run_options;
if isempty(o)
    o = p6_run_options_rev1(rev_folders);
end
K = p4_link_table_rev1(links, opts.band_mhz);
c = opts.census;
if isempty(c)
    c = p4_load_census_rev1();
end
if opts.ua_test == "boundary"
    c = p7_boundaries_rev1(c, false);
end

% Receivers and their offsets
S = p2p_rev_receivers_rev1(rev_folders, "path loss", tf_finished_only=opts.tf_finished_only);
unfinished = S.Properties.UserData.unfinished;
if isempty(S)
    error("p2p:Part6Inputs", "No receiver has finished part 1.");
end
R = receiver_table(S, K, opts.band_mhz);
n = height(R);
limit_tag = "";
if ~isequal(opts.limits, [-Inf 7095 -40; 7095 7105 -30; 7105 7420 -13; 7420 7430 -30; 7430 Inf -40])
    limit_tag = "_" + short_hash(opts.limits);
end
down = {[], opts.compare_dB};                                 % the limits case, then the comparison
case_name = ["limits", "down_" + compose("%g", opts.compare_dB) + "dB"];
[x, s] = ndgrid(1:numel(case_name), 1:numel(plans));          % every case for each channel size
X = numel(x);
off = cell(1, X);
for k = 1:X
    off{k} = p6_channel_offsets_rev1(app, R, plans(s(k)).edges, opts.limits, o, down_dB=down{x(k)}, band_mhz=opts.band_mhz);
end
case_name = case_name(x(:));
plans = plans(s(:));                                          % one for each entry of off
count = arrayfun(@(p) size(p.edges, 1), plans);
before = cumsum([0; count(:)]);                               % columns ahead of each in the lists below

% Zones: the whole band, then every case and channel, from one read of each receiver
rels = opts.reliability;
mitis = opts.mitigation_dB;
shift = [zeros(n, 1), cell2mat(cellfun(@(q) q.offset_dB, off, UniformOutput=false))];   % n by 1 + every channel
W = size(shift, 2);
Y = numel(opts.zone_type);
poly = cell(n, W, numel(rels), numel(mitis), Y);
kept = zeros(n, W, numel(rels), numel(mitis));
reach = kept;
need_db = zeros(n, 1);                                        % the run's largest required path loss
t0 = tic;
for k = 1:n                                                   % one receiver's files at a time
    L = p2_load_site_rev1(app, fullfile(S.rev_folder(k), S.label(k)), S.label(k), S.sim(k), S.csd{k});
    if size(L.rx_pts, 1) ~= 1
        error("p2p:Part6Inputs", "%s has %d receive points; part 6 takes one.", S.label(k), size(L.rx_pts, 1));
    end
    [ok, col] = ismembertol(rels, L.reliability, 1e-9, DataScale=1);
    if ~all(ok)
        error("p2p:Part6Inputs", "%s has no path loss at %g%% reliability.", S.label(k), rels(find(~ok, 1)));
    end
    m = p2_margin_rev1(L.azi, L.rx_pts, L.bs, L.pathloss, L.prop_mode);
    need_db(k) = max(L.azi(:, 2));
    for i = 1:numel(rels)
        z = p2_radial_zones_rev1(L.rx_pts(1, 1:2), L.bs, m.margin_db(:, col(i)), reshape(shift(k, :).' + mitis, 1, []), L.grid_km);
        for y = 1:Y
            shape = z.polygon;
            if opts.zone_type(y) == "radial_unfilled"
                shape = z.polygon_unfilled;
            end
            poly(k, :, i, :, y) = reshape(shape, 1, W, 1, []);
        end
        kept(k, :, i, :) = reshape(z.n_kept, 1, W, 1, []);
        reach(k, :, i, :) = reshape(z.reach_km, 1, W, 1, []);
    end
    if mod(k, 200) == 0
        show(app, sprintf("Part 6: %d of %d receivers, %.0f s", k, n, toc(t0)));
    end
end

% Tables
hears = [K.b_in_band, K.a_in_band];                           % at A, at B
simulated = full(sparse(R.link_row, 1 + (R.receiver_end == "B"), 1, height(K), 2)) > 0;
missing = nnz(hears & ~simulated);
% EQ: free-space loss at 1 km (dB) = 32.45 + 20*log10(FreqMHz)
fspl_1km = 32.45 + 20*log10(R.FreqMHz);
out = cell(numel(rels), numel(mitis), X, Y);
for set = 1:numel(out)                                        % a few sets of tables
    [i, j, x, y] = ind2sub([numel(rels), numel(mitis), X, Y], set);
    w = 1 + before(x) + (1:count(x));
    edges = plans(x).edges;
    miss_db = need_db - off{x}.offset_dB - mitis(j);
    % EQ: distance (km) where free-space loss alone reaches the required path loss after the offset and
    % mitigation
    near_km = 10.^((miss_db - fspl_1km)/20);                  % where free-space loss alone clears the threshold
    q = one_set(R, K, c, edges, opts, off{x}, poly(:, [1, w], i, j, y), kept(:, [1, w], i, j), reach(:, [1, w], i, j), near_km);
    q.name = case_name(x);
    q.zone_type = opts.zone_type(y);
    q.channel_mhz = plans(x).width;
    q.edges_mhz = edges;
    q.reliability = rels(i);
    q.mitigation_dB = mitis(j);
    q.folder = fullfile(opts.out_folder, plans(x).tag + "_" + q.name + limit_tag + "_" + q.zone_type + "_" + compose("%g", rels(i)) + "pct_" + compose("%g", mitis(j)) + "dB");
    head = table(plans(x).width, size(edges, 1), q.name, q.zone_type, strjoin(compose("%g-%g", edges), "; "), strjoin(compose("%g to %g MHz: %g dBm/MHz", opts.limits), "; "), ...
        rels(i), mitis(j), n, unfinished, nnz(hears), missing, VariableNames= ...
        ["channel_mhz", "channels", "limit_case", "zone_type", "channels_mhz", "limits", "reliability", "mitigation_dB", "receivers", "receivers_unfinished", "in_band_receivers", "in_band_receivers_without_zone"]);
    q.summary = [head, q.summary];
    q.zones.source_folder = S.rev_folder(q.zones.receiver);
    q.zones.receiver = [];
    write_set(q);
    if opts.tf_plot
        try
            p6_figures_rev1(q.folder, q, c.pea, edges);
        catch err
            warning("p2p:Part6Figures", "The part 6 figures failed; the tables are complete. %s", err.message);
        end
    end
    s = q.summary;
    show(app, sprintf("Part 6, %g MHz channels, %s, %s, %g%%, %g dB: %d of %d PEAs have a free channel (%.1f million people), %d have none.", ...
        q.channel_mhz, q.name, q.zone_type, rels(i), mitis(j), s.peas_with_a_free_channel, height(q.pea_free_spectrum), ...
        s.people_with_a_free_channel/1e6, s.peas_with_no_free_channel));
    out{set} = q;
end
if missing > 0 || unfinished > 0
    show(app, sprintf("Part 6: %d receivers that hear the band have no zone here, so the free counts are upper limits.", missing));
end
out = vertcat(out{:});
writetable(vertcat(out.summary), fullfile(opts.out_folder, "comparison.csv"), QuoteStrings="all");
end

% ------------------------------------------------------------------------
function plans = channel_plans(ch, step, band)
% One element for each channel size: edges, width (NaN when they differ), and the
% folder name part. Edges given by hand get a hash, so runs don't replace each other
if size(ch, 2) == 2 && all(ch >= band(1), "all")              % no channel size is this large
    if any(ch(:, 2) <= ch(:, 1)) || any(ch > band(2), "all")
        error("p2p:Part6Inputs", "Each channel needs a low edge below its high edge, both inside %g-%g MHz.", band(1), band(2));
    end
    w = unique(diff(ch, 1, 2));
    tag = "custom_" + short_hash(ch);
    if ~isscalar(w)
        w = NaN;
    end
    plans = struct(edges=ch, width=w, tag=tag);
    return
end
if ~isvector(ch) || any(ch <= 0 | ch > diff(band)) || numel(unique(ch)) ~= numel(ch)
    error("p2p:Part6Inputs", "channels_mhz must be different channel sizes, each over 0 and up to %g MHz, or rows of low and high edges inside %g-%g MHz.", ...
        diff(band), band(1), band(2));
end
plans = repmat(struct(edges=[], width=[], tag=""), numel(ch), 1);
for k = 1:numel(ch)                                           % a few sizes
    lo = (band(1):min(step, ch(k)):band(2) - ch(k) + 1e-9).';
    plans(k) = struct(edges=lo + [0 ch(k)], width=ch(k), tag=compose("%g", ch(k)) + "MHz");
    if ch(k) > step && step ~= 25
        plans(k).tag = plans(k).tag + "_step" + compose("%g", step);
    end
end
end

function h = short_hash(v)
% First 6 hex digits of the SHA-256 of the values, for a folder name
md = java.security.MessageDigest.getInstance("SHA-256");
md.update(typecast(double(v(:)), "uint8"));
h = lower(string(reshape(dec2hex(typecast(md.digest(), "uint8"), 2).', 1, [])));
h = extractBefore(h, 7);
end

function R = receiver_table(S, K, band)
% The cell_sim_data values that part 6 uses, and each receiver's link
names = ["rx_if_bw_mhz", "fdr_dB", "bs_eirp_reductions", "FreqMHz"];
n = height(S);
v = NaN(n, numel(names));
txt = strings(n, 1);
for k = 1:n                                                   % folders can have different columns
    h = string(S.csd{k}(1, :));
    [ok, i] = ismember([names, "gmf_freq_all_mhz"], h);
    if ~all(ok)
        error("p2p:Part6Inputs", "%s has no %s in cell_sim_data.", S.label(k), strjoin([names(~ok(1:end - 1)), "gmf_freq_all_mhz"], ", "));
    end
    v(k, :) = cell2mat(S.csd{k}(2, i(1:end - 1)));
    txt(k) = string(S.csd{k}{2, i(end)});
end
R = array2table(v, VariableNames=names);
parts = arrayfun(@(s) str2double(split(strip(s))).', txt, UniformOutput=false);
F = max(cellfun(@numel, parts));
R.freq_all = cell2mat(cellfun(@(f) [f, NaN(1, F - numel(f))], parts, UniformOutput=false));
R.data_label1 = S.label;
R.latitude = S.latitude;
R.longitude = S.longitude;
R.study_link_id = extractBefore(S.label, strlength(S.label) - 1);
R.receiver_end = extractAfter(S.label, strlength(S.label) - 1);
[found, R.link_row] = ismember(R.study_link_id, K.study_link_id);
if ~all(found) || ~all(ismember(R.receiver_end, ["A", "B"]))
    error("p2p:Part6Inputs", "%d receiver(s) have no row in the links table.", nnz(~found | ~ismember(R.receiver_end, ["A", "B"])));
end
at_a = R.receiver_end == "A";
R.gmf_number_heard = K.gmf_b(R.link_row);
R.gmf_number_heard(~at_a) = K.gmf_a(R.link_row(~at_a));
R.gmf_number_other = K.gmf_a(R.link_row);
R.gmf_number_other(~at_a) = K.gmf_b(R.link_row(~at_a));
R.hears_in_band = any(R.freq_all >= band(1) & R.freq_all <= band(2), 2);
end

function q = one_set(R, K, c, edges, opts, off, poly, kept, reach, near_km)
% Every table for one limit case, reliability, and mitigation. Column 1 of
% poly, kept, and reach is the whole band; the rest are the channels.
n = height(R);
C = size(edges, 1);
% ASSUMPTION: a receiver blocks a channel when a grid point exceeds, or when the channel overlaps
% its passband
blocks = [true(n, 1), kept(:, 2:end) > 0 | off.overlaps];     % the whole band always has its 1 km circle, as in part 2
circle = blocks & kept == 0;
[r, ch] = find(blocks);                                       % one row for each zone
r = r(:);                                                     % find gives rows when there's one receiver
ch = ch(:);
zones = reshape(poly(blocks), [], 1);
Z = numel(zones);
tz = s5_tract_zone_rev1(zones, c.tracts(:, 2), c.tracts(:, 3));
pop = c.tracts(:, 4);
in_ch = sparse(1:Z, ch, 1, Z, C + 1);                         % zones by channels
band_ch = in_ch .* R.hears_in_band(r);
people = zeros(n, C + 1);
people(blocks) = full(pop.' * double(tz)).';

% Areas by zones
pea_hit = p4_zone_overlap_rev1(zones, c.pea(:, 3)) > 0;
u = p4_urban_areas_rev1(zones, c, tz, opts.ua_test);
pea = area_table(c.pea, 4);
over = false(Z, 1);
over(ch > 1) = off.overlaps(sub2ind([n C], r(ch > 1), ch(ch > 1) - 1));
% ASSUMPTION: a zone that reaches under 30 km rests on few points, so it has low confidence
low = reach(blocks) < 30;
low = low(:);
q.pea_channels = area_channels(pea, pea_hit, r, ch, over, low, R, K, edges);
q.urban_area_channels = area_channels(u.areas, u.hit, r, ch, over, low, R, K, edges);
use = ch > 1;
q.zones = table(R.data_label1(r(use)), ch(use) - 1, zones(use), reshape(circle(sub2ind(size(circle), r(use), ch(use))), [], 1), r(use), ...
    VariableNames=["zone_id", "channel", "polygon", "circle_1km", "receiver"]);
q.pea_channels.Properties.VariableNames(1:3) = ["pea_number", "pea_name", "population"];
q.urban_area_channels.Properties.VariableNames(1:3) = ["ua_number", "ua_name", "population"];

% Receivers by channels
status = repmat("clear", n, C);
status(near_km > 0.1) = "close-in check";
status(blocks(:, 2:end)) = "blocks";
[j, k] = meshgrid(1:C, 1:n);
j = reshape(j.', [], 1);
k = reshape(k.', [], 1);
pick = @(M) reshape(M.', [], 1);
q.receiver_channels = [R(k, ["data_label1", "study_link_id", "receiver_end", "gmf_number_heard", "gmf_number_other", "hears_in_band"]), ...
    table(j, edges(j, 1), edges(j, 2), pick(off.fdr_dB), pick(off.offset_dB), pick(off.overlaps), pick(status), pick(kept(:, 2:end)), ...
    pick(max(reach(:, 2:end), circle(:, 2:end))), pick(circle(:, 2:end)), pick(people(:, 2:end)), pick(blocks(:, 2:end) & reach(:, 2:end) < 30), ...
    VariableNames=["channel", "low_mhz", "high_mhz", "fdr_dB", "offset_dB", "overlaps_receiver", "status", "points_kept", ...
    "reach_km", "circle_1km", "people_in_zone", "low_confidence"])];

% Free spectrum in each PEA
A = height(pea);
free = reshape(q.pea_channels.free, C, A).';
free_overlap = reshape(q.pea_channels.free_overlap_only, C, A).';
range = [min(edges(:, 1)), max(edges(:, 2)); opts.ranges_mhz];
[mhz, widest] = p6_free_spectrum_rev1(free, edges, range);
[mhz_o, widest_o] = p6_free_spectrum_rev1(free_overlap, edges, range(1, :));
close_in = zeros(A, 1);
near = any(status == "close-in check", 2);
for a = 1:A                                                   % one boundary each
    b = c.pea{a, 3};
    close_in(a) = nnz(inpolygon(R.longitude(near), R.latitude(near), b(:, 2), b(:, 1)));
end
part = array2table(mhz(:, 2:end), VariableNames="free_mhz_" + compose("%g", opts.ranges_mhz(:, 1)) + "_" + compose("%g", opts.ranges_mhz(:, 2)));
q.pea_free_spectrum = [table(pea.number, pea.name, pea.population, sum(free, 2), mhz(:, 1), VariableNames= ...
    ["pea_number", "pea_name", "population", "free_channels", "free_mhz"]), part, ...
    table(widest, mhz_o, widest_o, close_in, VariableNames=["widest_free_mhz", "free_mhz_overlap_only", "widest_free_mhz_overlap_only", "close_in_receivers"])];
q.pea_free_spectrum = sortrows(q.pea_free_spectrum, ["population", "pea_number"], ["descend", "ascend"]);

% Channels, with the whole band first
covered = double(tz) * in_ch > 0;
covered_band = double(tz) * band_ch > 0;
met = double(pea_hit) * in_ch > 0;
met_band = double(pea_hit) * band_ch > 0;
total = sum(pop);
mid = NaN(C + 1, 1);
for k = 1:C + 1
    y = reach(kept(:, k) > 0, k);
    if ~isempty(y)
        mid(k) = median(y);
    end
end
q.channel_summary = table((0:C).', [range(1, 1); edges(:, 1)], [range(1, 2); edges(:, 2)], sum(blocks, 1).', sum(circle, 1).', mid, ...
    100*(1 - full(pop.' * covered).'/total), full(sum(~met, 1)).', full(pea.population.' * ~met).', ...
    100*(1 - full(pop.' * covered_band).'/total), full(sum(~met_band, 1)).', VariableNames=["channel", "low_mhz", "high_mhz", ...
    "receivers_blocking", "circles_1km", "median_reach_km", "percent_people_outside", "peas_free", "pea_population_free", ...
    "percent_people_outside_in_band_only", "peas_free_in_band_only"]);

% Totals
T = q.pea_free_spectrum;
some = T.free_channels > 0;
wide = T.widest_free_mhz >= 100;
some_o = T.free_mhz_overlap_only > 0;
sure = reshape(q.pea_channels.free | q.pea_channels.low_confidence_only, C, A).';   % if low-confidence zones didn't count
some_c = any(sure, 2);
rows = q.receiver_channels;
q.summary = table(nnz(some), sum(T.population(some)), nnz(wide), sum(T.population(wide)), nnz(~some), sum(T.population(~some)), ...
    sum(T.free_mhz .* T.population)/sum(T.population), nnz(some_o), sum(T.population(some_o)), nnz(some_c), sum(pea.population(some_c)), nnz(rows.status == "blocks"), nnz(rows.low_confidence), VariableNames= ...
    ["peas_with_a_free_channel", "people_with_a_free_channel", "peas_with_100_mhz_free", "people_with_100_mhz_free", ...
    "peas_with_no_free_channel", "people_with_no_free_channel", "mean_free_mhz_by_population", ...
    "peas_with_a_free_channel_overlap_only", "people_with_a_free_channel_overlap_only", ...
    "peas_with_a_free_channel_without_low_confidence_zones", "people_with_a_free_channel_without_low_confidence_zones", ...
    "blocking_rows", "low_confidence_rows"]);
end

function T = area_channels(A, hit, r, ch, over, low, R, K, edges)
% One row per area and channel: free or not, and the links that block it
C = size(edges, 1);
m = height(A);
[a, z] = find(hit);
a = a(:);
z = z(:);
use = ch(z) > 1;                                              % not the whole band
a = a(use);
z = z(use);
row = (a - 1)*C + ch(z) - 1;                                  % channels run fastest
u = unique([row, R.link_row(r(z))], "rows");
receivers = accumarray(row, 1, [m*C, 1]);
overlap = accumarray(row, double(over(z)), [m*C, 1]) > 0;
sure = accumarray(row, double(~low(z)), [m*C, 1]) > 0;
links = accumarray(u(:, 1), 1, [m*C, 1]);
group = K.group(R.link_row(r(z)));                            % links that share a GMF number move together
in_group = accumarray(K.group, 1);
to_clear = group_links(row, group, in_group, m*C);
at = over(z);
to_clear_overlap = group_links(row(at), group(at), in_group, m*C);
ends = [K.gmf_a, K.gmf_b];
ends(ends == "") = "no GMF number";
gmf = p4_join_by_rev1(ends(u(:, 2), 1) + "; " + ends(u(:, 2), 2), u(:, 1), m*C);
i = repelem((1:m).', C);
j = repmat((1:C).', m, 1);
T = table(A.number(i), A.name(i), A.population(i), j, edges(j, 1), edges(j, 2), receivers == 0, ~overlap, receivers > 0 & ~sure, receivers, links, to_clear, to_clear_overlap, gmf, ...
    VariableNames=["number", "name", "population", "channel", "low_mhz", "high_mhz", "free", "free_overlap_only", ...
    "low_confidence_only", "receivers_blocking", "links_blocking", "links_to_clear", "links_to_clear_overlap", "gmf_numbers"]);
end

function n = group_links(row, group, in_group, rows)
% Links in the groups that each row needs, each group once
v = unique([row(:), group(:)], "rows");
n = accumarray(v(:, 1), reshape(in_group(v(:, 2)), [], 1), [rows, 1]);
end

function T = area_table(cells, pop_col)
% Name, number, and population of each area
T = table(string(cells(:, 1)), cell2mat(cells(:, 2)), cell2mat(cells(:, pop_col)), VariableNames=["name", "number", "population"]);
end

function write_set(q)
% CSV files and the workbook, replacing an earlier run's
if ~isfolder(q.folder)
    mkdir(q.folder);
end
for f = ["receiver_channels", "pea_channels", "urban_area_channels", "pea_free_spectrum", "channel_summary", "summary"]
    writetable(q.(f), fullfile(q.folder, f + ".csv"), QuoteStrings="all");
end
book = fullfile(q.folder, "channel_lists.xlsx");
if isfile(book)
    delete(book);
end
top = rows2vars(q.summary);
top.Properties.VariableNames = ["item", "value"];
blocked = q.pea_channels(~q.pea_channels.free, :);
long = strlength(blocked.gmf_numbers) > 32767;                % Excel's limit for a cell
blocked.gmf_numbers(long) = "Too long for Excel: see the CSV file";
sheets = {"Summary", top; "Free MHz by PEA", q.pea_free_spectrum; "Channels", q.channel_summary; ...
    "Blocked PEA channels", blocked; "Receivers", q.receiver_channels};
for k = 1:size(sheets, 1)
    writetable(sheets{k, 2}, book, Sheet=sheets{k, 1});
end
end

function p = full_path(p)
% Absolute path from MATLAB's current folder
f = java.io.File(char(p));
if ~f.isAbsolute()
    f = java.io.File(char(fullfile(pwd, p)));
end
p = string(f.getCanonicalPath());
end

function show(app, msg)
% Show a message in the app, or in the Command Window
if isempty(app) || isnumeric(app)
    disp(msg);
else
    disp_TextArea_PastText(app, msg);
end
end
