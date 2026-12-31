function out = part5_zone_visuals_rev1(app, rev_folder, cell_sim_data, opts)
%PART5_ZONE_VISUALS_REV1 Every zone stacked with its main beam to north, and the error checks.
%   out = PART5_ZONE_VISUALS_REV1(app, rev_folder, cell_sim_data)
%   Runs after parts 0 to 2 and the population impact. It only reads the Rev
%   folder. rev_folder can be a list when a run is split, for example when failed
%   receivers were run again in a new folder: each receiver is read from the folder that
%   finished it, and cell_sim_data lists them all. For one reliability and mitigation it:
%     1. Turns each receiver's zone so its main beam points north and
%        measures how far it reaches in front and behind (p5_site_shape_rev1).
%     2. Stacks the zones: the share of receivers whose threshold is exceeded
%        at each place. A place that wasn't simulated for a receiver is left
%        out of that receiver's count.
%     3. With a workbook, checks (first, so a wrong workbook stops the run
%        before the long loop) each receiver against its own link
%        (p5_link_check_rev1), then flags and orders the ones to review
%        (p5_flags_rev1).
%     4. Counts people by angle off the main beam when part 2's zones exist
%        for every receiver: a tract inside several zones goes to the receiver
%        with the largest margin there.
%     5. Writes tables and figures (p5_figures_rev1 and
%        p5_more_figures_rev1).
%   The pipeline's "step 5" (s5_population_rev1) is the population impact, a
%   different step.
%
%   Name-value options
%     out_folder        default <first rev_folder>_part5. Never inside a Rev
%                       folder, where every subfolder is read as a site
%     workbook          links workbook; "" skips the link check
%     sheet             its sheet ("Revised Table for FCC")
%     reliability       percent; [] is the first in each row
%     mitigation_dB     dB; [] is the first in each row
%     tf_finished_only  1: use only receivers that part 1 finished, and say so
%                       on the figures. 0 (default): stop if any isn't
%     census            tract array [geo ID, lat, lon, population]; [] finds
%                       Cascade_new_full_census_2023_UA.mat on the path
%     tf_figures        0 writes only the tables
%     link_check_fn     p5_link_check_rev1 (tests replace it)
%
%   Output struct (saved in part5_results.mat)
%     receivers   one row per receiver
%     stack       share, known (receivers simulated in each cell), and x, y (km)
%     stack_place the same, with each place counted once
%     groups      stacks for V4
%     by_step_km  receivers by 36: farthest exceeding point in 10-degree
%                 windows, clockwise from the main beam
%     people      people in 5-degree steps off the main beam, 0 to 180 ([]
%                 with no part 2 zones)
%     summary     one row of run totals
%   Files: part5_receivers.csv, part5_review.csv (flagged receivers in review
%   order, with a blank cause column), part5_summary.csv, part5_results.mat,
%   and the V*.png figures. They hold real locations: keep them private.
%
%   Errors: p2p:Part5Inputs.
%
%   Built-ins: uniquetol (places), prctile, knnsearch, accumarray, writetable.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (:, 1) string {mustBeFolder, mustBeNonempty}
    cell_sim_data cell
    opts.out_folder (1, 1) string = ""
    opts.workbook (1, 1) string = ""
    opts.sheet (1, 1) string = "Revised Table for FCC"
    opts.link_check_fn (1, 1) function_handle = @p5_link_check_rev1
    opts.reliability double {mustBeScalarOrEmpty} = []
    opts.mitigation_dB double {mustBeScalarOrEmpty} = []
    opts.tf_finished_only (1, 1) double {mustBeMember(opts.tf_finished_only, [0 1])} = 0
    opts.census (:, :) double = []
    opts.tf_figures (1, 1) double {mustBeMember(opts.tf_figures, [0 1])} = 1
end
rev_folder = strip(rev_folder, "right", filesep);
[~, rev_name] = fileparts(rev_folder);
sim = str2double(extractAfter(rev_name, "Rev"));
if ~all(startsWith(rev_name, "Rev") & isfinite(sim))
    error("p2p:Part5Inputs", "rev_folder must be named Rev<number>: %s", strjoin(rev_folder, ", "));
end
if opts.out_folder == ""
    opts.out_folder = rev_folder(1) + "_part5";
end
if any(startsWith(full_path(opts.out_folder) + filesep, arrayfun(@full_path, rev_folder) + filesep))
    error("p2p:Part5Inputs", "out_folder can't be inside the Rev folder: every subfolder there is read as a site.");
end

% Receivers
S = receiver_table(cell_sim_data);
n_run = height(S);
if ~isscalar(rev_folder)
    p2p_rev_receivers_rev1(rev_folder, "path loss", tf_finished_only=true);   % stops on different settings, or two finished copies
end
marker = isfile(rev_folder.' + filesep + S.data_label1 + filesep + S.data_label1 + "_ITM_" + sim.' + "_dll_status.mat");   % receivers by folders (fullfile doesn't expand)
[done, from] = max(marker, [], 2);
done = done > 0;
rev_folder = reshape(rev_folder(from(done)), [], 1);          % now one for each finished receiver
sim = reshape(sim(from(done)), [], 1);
if ~any(done) || (~all(done) && opts.tf_finished_only == 0)
    error("p2p:Part5Inputs", "Part 1 hasn't finished %d of %d receivers. Finish the run, or set tf_finished_only=1.", nnz(~done), n_run);
end
S = S(done, :);
n = height(S);
% ASSUMPTION: receivers within 0.001 deg (about 100 m) are one place
[~, ~, S.place] = uniquetol([S.latitude, S.longitude], 1e-3, ByRows=true, DataScale=1);   % about 100 m: one tower
place_weight = 1 ./ accumarray(S.place, 1);
place_weight = place_weight(S.place);

% Link check first: it stops a wrong workbook before the long loop
if opts.workbook ~= ""
    check_far_end(S, opts.workbook, opts.sheet);
    L = link_check(app, S, opts);
else
    L = table(S.data_label1, NaN(n, 1), repmat("not run", n, 1), NaN(n, 1), NaN(n, 1), NaN(n, 1), NaN(n, 1), NaN(n, 1), ...
        VariableNames=["data_label1", "link_km", "link_status", "link_excess_db", "link_excess_shifted_db", ...
        "ground_diff_m", "azimuth_diff_deg", "length_diff_km"]);
end

% Part 2's zones: all receivers or none, so a partial count isn't shown as the total
zones_file = fullfile(rev_folder, S.data_label1, S.data_label1 + "_ITM_" + sim + "_zones.mat");
tf_people = all(isfile(zones_file));
census = opts.census;
if tf_people && isempty(census)
    f = string(which("Cascade_new_full_census_2023_UA.mat"));
    if f == ""
        error("p2p:Part5Inputs", "Can't find the census file (census_2020_dataset tiger2023; run setup_p2p_rev1).");
    end
    census = double(load(f, "new_full_census_2020").new_full_census_2020);
end
best_margin = -Inf(size(census, 1), 1);
best_off = NaN(size(census, 1), 1);

% Groups for V4: a row mask each
group_names = ["In band (7400 MHz or below)", "Above the band", "Low ground (under the median)", ...
    "High ground (median or above)", "Small dishes (under the median)", "Large dishes (median or above)"];
in_band = S.fdr_freq_mhz <= 7400;
high = S.Ground_Elevation_m >= median(S.Ground_Elevation_m, "omitnan");
large = S.ant_diamter_m >= median(S.ant_diamter_m, "omitnan");
masks = [in_band, S.fdr_freq_mhz > 7400, ~high & isfinite(S.Ground_Elevation_m), high, ~large & isfinite(S.ant_diamter_m), large];

g = p5_site_shape_rev1();
weights = [ones(n, 1), place_weight, double(masks)];          % one column per stack
hits = zeros(numel(g.x), size(weights, 2));
known = hits;
by_step_km = NaN(n, 36);
M = NaN(n, 6);
boundary_status = strings(n, 1);
clip_cut = false(n, 1);
t0 = tic;
for k = 1:n                                                   % one set of files per receiver
    [rx, bs, azi, margin, grid_km] = read_site(rev_folder(k), S(k, :), sim(k), opts);
    m = p5_site_shape_rev1(rx, bs, margin, azi, S.gs_azimuth(k));
    by_step_km(k, :) = m.by_step_km;
    M(k, :) = [m.front_km, m.back_km, m.back_wide_km, m.area_km2, m.front_first_km, m.back_first_km];
    is_known = double(~isnan(m.state));
    hits = hits + (m.state == 1) .* weights(k, :);
    known = known + is_known .* weights(k, :);
    b = p2_boundary_check_rev1(bs, rx, margin, 0, azi, grid_km);
    boundary_status(k) = b.status;
    clip_cut(k) = cut_by_clip(rx, bs, margin, azi, b, grid_km);
    if tf_people
        [i, mg, off] = people_in_zone(zones_file(k), rx, bs, margin, S.gs_azimuth(k), census, S(k, :), opts);
        more = mg > best_margin(i);                           % a tie stays with the first receiver
        best_margin(i(more)) = mg(more);
        best_off(i(more)) = off(more);
    end
    if mod(k, 50) == 0 || k == n
        show(app, sprintf("Part 5: %d of %d receivers, %.0f s", k, n, toc(t0)));
    end
end
receivers = [S, array2table(M, VariableNames=["front_km", "back_km", "back_wide_km", "area_km2", "front_first_km", "back_first_km"]), ...
    table(boundary_status, clip_cut)];

% Flags and labels
receivers = p5_flags_rev1([receivers, L(:, 2:end)]);

% Stacks: a cell that under half of the receivers were simulated in is blank
% OUTPUT: share of the receivers whose threshold is exceeded in each cell, each turned to its own
% main beam
stack = @(c) struct(share=blank(hits(:, c) ./ known(:, c), known(:, c) < 0.5*sum(weights(:, c))), known=known(:, c), ...
    receivers=nnz(weights(:, c)), x=g.x, y=g.y);
out.receivers = receivers;
out.stack = stack(1);
out.stack_place = stack(2);
out.groups = arrayfun(@(c) stack(c + 2), 1:numel(group_names));
[out.groups.name] = deal("");
for c = 1:numel(group_names)
    out.groups(c).name = group_names(c);
end
out.by_step_km = by_step_km;
out.people = [];
if tf_people
    in = isfinite(best_off);
    fold = min(best_off(in), 360 - best_off(in));
    out.people = accumarray(min(floor(fold/5), 35) + 1, census(in, 4), [36 1]);
end
out.summary = summary_row(out, n_run);

% Files
if ~isfolder(opts.out_folder)
    mkdir(opts.out_folder);
end
old = fullfile(opts.out_folder, ["part5_receivers.csv", "part5_review.csv", "part5_summary.csv", "part5_results.mat", ...
    "V1_stack.png", "V2_front_back.png", "V3_distance_by_angle.png", "V4_groups.png", "V6_map.png", "V7_people_by_angle.png", ...
    "V8_typical_zone.png", "V9_contours.png", "V10_distance_curves.png", "V11_every_receiver.png", ...
    "V12_front_minus_back.png", "V13_shape_families.png", "V14_area_by_angle.png", "V15_area_drivers.png", ...
    "V16_needle_map.png", "V17_link_check.png"]);
old = old(isfile(old));
if ~isempty(old)                                              % so an earlier run's files never mix with this one's
    delete(old{:});
end
writetable(receivers, fullfile(opts.out_folder, "part5_receivers.csv"));
review = sortrows(receivers(~isnan(receivers.review_order), :), "review_order");
review.cause = strings(height(review), 1);
writetable(movevars(review, ["review_order", "cause", "flags", "labels"], Before=1), fullfile(opts.out_folder, "part5_review.csv"));
writetable(out.summary, fullfile(opts.out_folder, "part5_summary.csv"));
save(fullfile(opts.out_folder, "part5_results.mat"), "-struct", "out");
if opts.tf_figures == 1
    p5_figures_rev1(out, opts.out_folder);
    p5_more_figures_rev1(out, opts.out_folder);
end
show(app, sprintf("Part 5: %d receivers, %d flagged at %d places, results in %s", n, height(review), ...
    numel(unique(review.place)), opts.out_folder));
end

% ------------------------------------------------------------------------
function S = receiver_table(csd)
% The columns part 5 uses, one row per receiver
need = ["data_label1", "latitude", "longitude", "rx_height", "gs_azimuth", "Ground_Elevation_m", "ant_diamter_m", ...
    "fdr_freq_mhz", "far_lat", "far_lon", "FreqMHz", "fdr_dB"];
header = string(csd(1, :));
[found, col] = ismember([need, "reliability", "mitigation_dB", "grid_spacing", "tf_clutter"], header);
if ~all(found) || size(csd, 1) < 2
    error("p2p:Part5Inputs", "cell_sim_data needs a receiver row and the columns gs_azimuth, far_lat, far_lon, and the others in the P2P table.");
end
S = cell2table(csd(2:end, col(2:numel(need))), VariableNames=need(2:end));
S = [table(string(csd(2:end, col(1))), VariableNames=need(1)), S];
S.reliability = csd(2:end, col(13));
S.mitigation_dB = csd(2:end, col(14));
S.grid_spacing = cell2mat(csd(2:end, col(15)));
S.tf_clutter = cell2mat(csd(2:end, col(16)));
if numel(unique(S.data_label1)) ~= height(S)
    error("p2p:Part5Inputs", "cell_sim_data lists a receiver more than once.");
end
end

function [rel_k, miti] = pick(row, opts)
% The reliability's column in the path loss, and the mitigation (dB)
rels = double(row.reliability{1}(:));
mitis = double(row.mitigation_dB{1}(:));
rel_k = 1;
miti = mitis(1);
if ~isempty(opts.reliability)
    rel_k = find(rels == opts.reliability, 1);
end
if ~isempty(opts.mitigation_dB)
    miti = opts.mitigation_dB;
end
if isempty(rel_k)
    error("p2p:Part5Inputs", "A receiver wasn't run at %g%% reliability.", opts.reliability);
end
end

function [rx, bs, azi, margin, grid_km] = read_site(rev_folder, row, sim, opts)
% Part 0's points and table, part 1's path loss, and the margin after mitigation
label = row.data_label1;
f = fullfile(rev_folder, label);
get = @(name, var) double(load(fullfile(f, name + ".mat"), var).(var));
rx = get(label + "_base_protection_pts", "base_protection_pts");
if size(rx, 1) ~= 1
    error("p2p:Part5Inputs", "A receiver has %d receive points; part 5 needs one.", size(rx, 1));
end
bs = get(label + "_sim_array_list_bs", "sim_array_list_bs");
azi = get(label + "_azi_required_pathloss", "azi_required_pathloss");
digest = string(load(fullfile(f, label + "_ITM_" + sim + "_part1_inputs.mat"), "part1_inputs").part1_inputs.digest);
tail = "_1_" + sim + "_" + label + ".mat";
pl = load_part1(fullfile(f, "ITM_pathloss" + tail), "pathloss", digest);
if row.tf_clutter ~= 0
    pl = pl + load_part1(fullfile(f, "P2108_clutter_loss" + tail), "clutter_loss", digest);
end
[rel_k, miti] = pick(row, opts);
r = p2_margin_rev1(azi, rx, bs, reshape(pl(:, rel_k), [], 1), zeros(size(bs, 1), 1));   % the modes aren't used
margin = r.margin_db - miti;
grid_km = row.grid_spacing;
spacing = fullfile(f, label + "_site_spacing.mat");
if isfile(spacing)                                            % part 0's spacing for this site
    grid_km = double(load(spacing, "site_spacing").site_spacing.spacing_km);
end
end

function v = load_part1(file, var, digest)
% Load one Part 1 variable, and stop when it is not from the current run
s = load(file, var, "part1_digest");
if string(s.part1_digest) ~= digest
    error("p2p:Part5Inputs", "Path loss for a receiver isn't from part 1's last run; run part 1 again.");
end
v = double(s.(var));
end

function tf = cut_by_clip(rx, bs, margin, azi, b, grid_km)
% Does the zone stop where the points stop, before the reach? That happens at
% the coast, a border, or the clip. b: p2_boundary_check_rev1's 1-degree bins.
tf = false;
if isempty(b.bins)
    return
end
[d, az] = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
bin = mod(round(az), 360) + 1;
kept = accumarray(bin, d .* (margin >= 0), [360 1], @max, NaN);
searched = accumarray(bin, d, [360 1], @max, NaN);
reach = p2_nearest_reach_rev1(azi, (0:359).');
at_end = kept >= searched - 1.5*grid_km & searched < reach - 1.5*grid_km;
none = isnan(searched);                                       % no points at all: cut if a zone lies beside it
beside = (circshift(kept, 1) > 0 | circshift(kept, -1) > 0) & none;
beside = beside & reach > 58*grid_km;                         % inside 57 steps, thinning alone leaves degrees empty
tf = any(at_end | beside);
end

function [i, mg, off] = people_in_zone(file, rx, bs, margin, boresight, census, row, opts)
% Tracts in part 2's radial zone, their margin at the nearest sim point, and
% their angle off the main beam
z = load(file, "zones").zones;
[~, miti] = pick(row, opts);
rels = double(row.reliability{1}(:));
rel = rels(pick(row, opts));
zr = z.reliability == rel & z.mitigation_dB == miti;
if nnz(zr) ~= 1
    error("p2p:Part5Inputs", "Part 2 has no zone at %g%% reliability and %g dB mitigation.", rel, miti);
end
ids = double(z.geoids_radial{zr}(:));
[found, i] = ismember(ids(isfinite(ids)), census(:, 1));
if ~all(found)
    error("p2p:Part5Inputs", "%d tracts in a zone aren't in the census array.", nnz(~found));
end
mg = zeros(0, 1);
off = zeros(0, 1);
if isempty(i)
    return
end
ell = wgs84Ellipsoid("km");
[d, az] = distance(rx(1), rx(2), census(i, 2), census(i, 3), ell);
[db, ab] = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), ell);
k = knnsearch([db.*sind(ab), db.*cosd(ab)], [d.*sind(az), d.*cosd(az)]);
mg = margin(k);
off = mod(az - boresight, 360);
end

function L = link_check(app, S, opts)
% One call for each run frequency, back in S's order
L = cell(0, 1);
for f = unique(S.FreqMHz).'                                   % normally one
    L{end + 1, 1} = feval(opts.link_check_fn, app, opts.workbook, labels=S.data_label1(S.FreqMHz == f), ...
        sheet=opts.sheet, freq_mhz=f); %#ok<AGROW>
end
L = vertcat(L{:});
[~, row] = ismember(S.data_label1, L.data_label1);
L = L(row, :);
end

function p = full_path(p)
% Absolute path from MATLAB's current folder: Java resolves a relative path
% against its own start folder
f = java.io.File(char(p));
if ~f.isAbsolute()
    f = java.io.File(char(fullfile(pwd, p)));
end
p = string(f.getCanonicalPath());
end

function check_far_end(S, workbook, sheet)
% The far end in cell_sim_data must be the workbook's other end (red team ZV-04)
links = read_p2p_links_rev1([], workbook, sheet=sheet);
ids = string(links.("Study LINK ID"));
[~, row] = ismember([ids + "_A"; ids + "_B"], S.data_label1);
far = [links.B_LAT_WGS84, links.B_LON_WGS84; links.A_LAT_WGS84, links.A_LON_WGS84];
near = [links.A_LAT_WGS84, links.A_LON_WGS84; links.B_LAT_WGS84, links.B_LON_WGS84];
u = row > 0;
bad = any(abs([far(u, :), near(u, :)] - [S.far_lat(row(u)), S.far_lon(row(u)), S.latitude(row(u)), S.longitude(row(u))]) > 1e-9, 2);
if any(bad)
    error("p2p:Part5Inputs", "%d receivers don't match the workbook's coordinates for their link; was the Rev folder built from this workbook?", nnz(bad));
end
end

function v = blank(v, mask)
% Set the masked values to NaN
v(mask) = NaN;
end

function s = summary_row(out, n_run)
% One row of totals for part5_summary.csv
R = out.receivers;
ring = @(st, sgn) mean(st.share(abs(hypot(st.x, st.y) - 100) <= 5 & abs(atan2d(st.x, sgn*st.y)) <= 3), "omitnan");
flagged = ~isnan(R.review_order);
s = table(height(R), n_run, numel(unique(R.place)), ...
    median(R.front_km, "omitnan"), median(R.back_km, "omitnan"), nnz(R.back_km > R.front_km), ...
    nnz(isfinite(R.back_km) & isfinite(R.front_km)), corr(R.front_km, R.back_km, Type="Spearman", Rows="complete"), ...
    median(R.area_km2), ring(out.stack, 1), ring(out.stack, -1), ...
    max(abs(out.stack.share - out.stack_place.share), [], "omitnan"), ...
    nnz(R.link_status == "tested"), nnz(R.link_status == "failed"), nnz(contains(R.flags, "link blocked")), nnz(flagged), numel(unique(R.place(flagged))), ...
    VariableNames=["receivers", "receivers_in_run", "places", "front_median_km", "back_median_km", "farther_behind", ...
    "front_and_back_known", "spearman", "area_median_km2", "share_front_100km", "share_behind_100km", ...
    "largest_change_by_place", "links_tested", "links_failed", "links_blocked", "flagged", "flagged_places"]);
end

function show(app, msg)
% Show a message in the app, or in the Command Window
if isempty(app) || isnumeric(app)
    disp(msg);
else
    disp_TextArea_PastText(app, msg);
end
end
