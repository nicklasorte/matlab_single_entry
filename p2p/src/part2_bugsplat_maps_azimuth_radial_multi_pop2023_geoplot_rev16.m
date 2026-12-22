function part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(app, rev_folder, cell_sim_data, tf_recalculate, tf_server_status, opts)
%PART2_BUGSPLAT_MAPS_AZIMUTH_RADIAL_MULTI_POP2023_GEOPLOT_REV16 Zones and population for every location.
%   part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(app,
%       rev_folder, cell_sim_data, tf_recalculate, tf_server_status)
%   turns part 0's required path loss and part 1's path loss into
%   coordination zones for every mitigation value and reliability of each
%   location in cell_sim_data, and counts the census population inside
%   each zone (PLAN_part2.md). Rev16 keeps rev15's method and rebuilds the
%   framework the way part 1 rev17 was rebuilt:
%
%   Method (rev15's, through the tested helpers)
%     p2_margin_rev1        margin = required path loss at the nearest
%                           azimuth (wrapped) minus path loss, largest over
%                           receive points, per reliability
%     p2_zones_rev1         kept points (margin - mitigation >= 0, exact),
%                           max knn distance, convex and radial zones, the
%                           small-zone fallback, the 90% buffer check
%     p2_boundary_check_rev1  whether any kept point lies past 90% of
%                           part 0's reach on its azimuth, or within one
%                           grid step of it (insufficient boundary;
%                           point-based, 2026-12-21; a zone cut by the
%                           grid's US + 50 km clip passes)
%     p2_zone_checks_rev1   self-intersection, contains every receive point
%     p2_zone_population_rev1  tracts whose center is in the zone (edges in)
%
%   Inputs per location (absolute paths, no cd)
%     The row's reliability, mitigation_dB, and tf_clutter
%     (location_sim_inputs_rev2), and the row must equal part 0's part0_row.
%     Part 0: _base_protection_pts, _sim_array_list_bs, _azi_required_pathloss,
%     and _probe_idx when part 0 added a probe ring (rows of
%     sim_array_list_bs past the reach; red team RT-07).
%     Part 1: its marker and inputs record must exist; every
%     ITM_pathloss_<k>, ITM_prop_mode_<k>, and (tf_clutter 1)
%     P2108_clutter_loss_<k> file must carry the record's part1_digest.
%     With tf_clutter 1, clutter_loss is added to pathloss column by column.
%
%   Outputs per location, in <rev_folder>/<label>/
%     cell_bound_ITM_<sim>_<label>.mat   cell_bound_miti, mitigation by 10
%         by reliability, rev15's columns (1 mitigation, 2 max knn km, 3
%         convex zone, 4 max margin dB, 5 reliability as text such as
%         '50%', 6 radial zone, 7-8 convex geo IDs and population, 9-10
%         radial geo IDs and population); a row with no kept point stays
%         empty. Also part2_digest.
%     <label>_ITM_<sim>_zones.mat        zones, a table, one row per
%         mitigation and reliability (see PLAN_part2.md), with the
%         boundary check's boundary_status ("none", "pass", or
%         "insufficient"), boundary_worst_ratio, boundary_bins (its
%         per-azimuth table), and boundary_probes_kept (probe ring points
%         past the reach that exceed); and part2_digest
%     <label>_ITM_<sim>_contour_pop_status.mat  marker (comp_list,
%         part2_digest), saved last
%     Zones_<label>_ITM_<sim>.png        with tf_plot 1
%   Run level, in rev_folder: cell_ITM_<sim>_contour_pop_status.mat, 1 for
%   each location whose marker is on disk, saved only while holding
%   TF_checkout_ITM_<sim>_contour_pop_status.mat (exclusive create, the
%   lock part 1 rev17 takes); part2_summary_ITM_<sim>.csv (with
%   boundary_insufficient per location).
%
%   Restarts and several servers
%     - A location is skipped when tf_recalculate is 0 and its marker, its
%       cell_bound, and its zones file all load and carry the current
%       digest (part 1's digest, part 0's azimuth table and points, the
%       mitigation values, the reliabilities, tf_clutter, the SHA-256 of
%       this file and the helpers, and the SHA-256 of the census file).
%       A file that won't load is deleted and the location recomputed.
%     - On a recompute the location's marker, cell_bound, zones, and error
%       files are deleted first, and a location that fails for any reason
%       loses them too, so no stale result survives a failure.
%     - Outputs are saved, then part 1's marker, inputs record, and file
%       digests are checked again; only then is the marker saved. If part
%       1 changed anything meanwhile, the outputs are deleted and the
%       location stops with p2p:Part2Inputs (RT-14, P2-01).
%     - Locations run in an order unique to each process
%       (process_rand_stream_rev1). Writes are atomic (java.nio
%       ATOMIC_MOVE); loads and saves retry at most 10 times.
%     - A location that stops writes <label>_ITM_<sim>_part2_error.mat;
%       the others still run, and the call ends with p2p:Part2Failed.
%
%   Inputs
%     app               app handle, or 1 for none
%     rev_folder        Rev folder path, ending in Rev<number>
%     cell_sim_data     header row plus one row per location
%     tf_recalculate    1 recomputes every location
%     tf_server_status  passed to server_status_rev3
%   Name-value options
%     tf_plot           1 saves a zone map per location (default 0)
%     census_file       the census .mat (default: Cascade_new_full_census_2023_UA.mat
%                       on the path, from census_2020_dataset tiger2023)
%     lock_wait_s       longest wait for the status checkout file (120 s)
%     before_mark_fn    test hook, called after the outputs are saved and
%                       before the final check
%
%   Errors: p2p:Part2Inputs (per location, recorded), p2p:Part2Failed (end
%   of call), p2p:Part2Load (a file that won't load or save after 10 tries,
%   or the checkout file not released in lock_wait_s).
%
%   Built-ins: java.security.MessageDigest, java.nio Files.move and
%   createFile, jsonencode, isequaln, writetable, geoplot, geobasemap,
%   exportgraphics. Considered checkout_cell_status_rev1 and
%   finish_cell_status_rev1 (rev15): they wait forever on a stale lock and
%   mark every folder complete, so not used.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string
    cell_sim_data cell
    tf_recalculate (1, 1) double {mustBeMember(tf_recalculate, [0 1])}
    tf_server_status (1, 1) double
    opts.tf_plot (1, 1) double {mustBeMember(opts.tf_plot, [0 1])} = 0
    opts.census_file (1, 1) string = ""
    opts.lock_wait_s (1, 1) double {mustBePositive} = 120
    opts.before_mark_fn = []
end

rev_folder = strip(rev_folder, "right", filesep);
[~, rev_name] = fileparts(rev_folder);
sim_number = str2double(extractAfter(rev_name, "Rev"));
if ~isfolder(rev_folder) || ~startsWith(rev_name, "Rev") || ~(isfinite(sim_number) && sim_number == round(sim_number))
    error("p2p:Part2Inputs", "rev_folder must be an existing folder named Rev<number>: %s", rev_folder);
end
p2p_trace_rev1(app, "Part 2 start: " + rev_name);
server_status_rev3(app, tf_server_status)
if size(cell_sim_data, 1) < 2
    error("p2p:Part2Inputs", "cell_sim_data needs a header row and at least one location row.");
end
header = string(cell_sim_data(1, :));
label_col = find(matches(header, "data_label1"));
if numel(label_col) ~= 1
    error("p2p:Part2Inputs", "cell_sim_data needs exactly one data_label1 column.");
end
labels = string(cell_sim_data(2:end, label_col));
[u, ~, j] = unique(labels);
dup = u(accumarray(j, 1) > 1);
if ~isempty(dup)
    error("p2p:Part2Inputs", "cell_sim_data lists these locations more than once: %s", strjoin(dup, ", "));
end

% Census, once per call
census_file = opts.census_file;
if census_file == ""
    census_file = string(which("Cascade_new_full_census_2023_UA.mat"));
end
if census_file == "" || ~isfile(census_file)
    error("p2p:Part2Inputs", "Can't find the census file (Cascade_new_full_census_2023_UA.mat from census_2020_dataset tiger2023).");
end
census = load_bounded(census_file, "new_full_census_2020");
p2p_trace_rev1(app, "census read: " + size(census, 1) + " tracts");
census_sha = file_sha256(census_file);
code_sha = code_sha256();

order = randperm(process_rand_stream_rev1(), numel(labels));
p2p_trace_rev1(app, numel(labels) + " locations");
status = repmat("failed", numel(labels), 1);
n_zones = zeros(numel(labels), 1);
buffer_any = false(numel(labels), 1);
checks_any = false(numel(labels), 1);
boundary_any = false(numel(labels), 1);
message = strings(numel(labels), 1);
failed = strings(0, 1);
for k = order
    label = labels(k);
    folder = fullfile(rev_folder, label);
    p2p_trace_rev1(app, "location " + label);
    try
        [status(k), n_zones(k), buffer_any(k), checks_any(k), boundary_any(k)] = run_location(app, folder, label, sim_number, ...
            cell_sim_data([1, k + 1], :), census, census_sha, code_sha, tf_recalculate, opts);
    catch err
        failed(end + 1, 1) = label + " (" + err.identifier + ")"; %#ok<AGROW>
        p2p_trace_rev1(app, label + " failed: " + err.identifier);
        message(k) = string(err.message);
        tag = label + "_ITM_" + sim_number;
        % A location that fails keeps no result: its old outputs can't be
        % trusted once its inputs fail a check (stale outputs, P2-01)
        delete_if(fullfile(folder, tag + "_contour_pop_status.mat"));
        delete_if(fullfile(folder, "cell_bound_ITM_" + sim_number + "_" + label + ".mat"));
        delete_if(fullfile(folder, tag + "_zones.mat"));
        if isfolder(folder)
            part2_error = struct(identifier=err.identifier, message=err.message);
            save_atomic(fullfile(folder, tag + "_part2_error.mat"), struct(part2_error=part2_error));
        end
        disp_progress(app, "Part2: " + label + " failed: " + err.message);
    end
    server_status_rev3(app, tf_server_status)
end

% Run summary (this server's view) and the status file from the markers
p2p_trace_rev1(app, numel(labels) + " locations tried, " + numel(failed) + " failed");
summary = table(labels, status, n_zones, buffer_any, checks_any, boundary_any, message, VariableNames= ...
    ["data_label1", "status", "n_zones", "buffer_exceeded", "check_failed", "boundary_insufficient", "message"]);
write_summary(fullfile(rev_folder, "part2_summary_ITM_" + sim_number + ".csv"), summary);
save_status(rev_folder, sim_number, labels, opts.lock_wait_s);
server_status_rev3(app, tf_server_status)
if ~isempty(failed)
    error("p2p:Part2Failed", "Part 2 failed for %d location(s): %s", numel(failed), strjoin(failed, "; "));
end
end

% ------------------------------------------------------------------------
function [status, n_zones, buffer_any, checks_any, boundary_any] = run_location(app, folder, label, sim_number, csd_rows, ...
    census, census_sha, code_sha, tf_recalc, opts)
if ~isfolder(folder)
    error("p2p:Part2Inputs", "%s has a cell_sim_data row but no folder.", label);
end
tag = label + "_ITM_" + sim_number;
marker = fullfile(folder, tag + "_contour_pop_status.mat");
p2p_trace_rev1(app, label + ": checking part 1 files");
cb_file = fullfile(folder, "cell_bound_ITM_" + sim_number + "_" + label + ".mat");
zones_file = fullfile(folder, tag + "_zones.mat");
error_file = fullfile(folder, tag + "_part2_error.mat");
p1_marker = fullfile(folder, tag + "_dll_status.mat");
p1_record_file = fullfile(folder, tag + "_part1_inputs.mat");
row = csd_rows(2, :);

% 1. Part 1 must be finished; the row must be part 0's
if ~isfile(p1_marker) || ~isfile(p1_record_file)
    error("p2p:Part2Inputs", "%s: part 1's marker or inputs record is missing; run part 1.", label);
end
p1_record = load_bounded(p1_record_file, "part1_inputs");
sim_inputs_file = fullfile(folder, label + "_sim_inputs.mat");
if ~isfile(sim_inputs_file)
    error("p2p:Part2Inputs", "%s: part 0's _sim_inputs.mat is missing; run part 0.", label);
end
if ~isequaln(load_bounded(sim_inputs_file, "part0_row"), row)
    error("p2p:Part2Inputs", "%s: the cell_sim_data row changed after part 0; run parts 0 and 1 again.", label);
end
row_inputs = location_sim_inputs_rev2(app, row, csd_rows(1, :).', struct());
for n = ["reliability", "mitigation_dB", "tf_clutter", "grid_spacing"]
    if ~isfield(row_inputs, n) || isempty(row_inputs.(n))
        error("p2p:Part2Inputs", "%s: the row has no %s.", label, n);
    end
end
rels = double(row_inputs.reliability(:).');
mitis = double(row_inputs.mitigation_dB(:).');
grid_km = double(row_inputs.grid_spacing);
tf_clutter = double(row_inputs.tf_clutter);
if ~isscalar(tf_clutter) || ~ismember(tf_clutter, [0 1])
    error("p2p:Part2Inputs", "%s: tf_clutter must be 0 or 1.", label);
end

% 2. Part 0's points and table, part 1's files
rx_pts = double(load_bounded(fullfile(folder, label + "_base_protection_pts.mat"), "base_protection_pts"));
bs = double(load_bounded(fullfile(folder, label + "_sim_array_list_bs.mat"), "sim_array_list_bs"));
azi = double(load_bounded(fullfile(folder, label + "_azi_required_pathloss.mat"), "azi_required_pathloss"));
rx_pts = rx_pts(:, 1:min(3, end));
bs = bs(:, 1:3);
% Part 0's probe ring past the reach (red team RT-07): probe rows get path
% loss like the grid, go to the boundary check, and stay out of the zones
% and population. Rev folders built before it have no probe file.
probe = false(size(bs, 1), 1);
probe_file = fullfile(folder, label + "_probe_idx.mat");
if isfile(probe_file)
    probe = logical(reshape(load_bounded(probe_file, "probe_idx"), [], 1));
    if numel(probe) ~= size(bs, 1)
        error("p2p:Part2Inputs", "%s: probe_idx has %d rows for %d sim points.", label, numel(probe), size(bs, 1));
    end
end
on_grid = ~probe;
P = size(rx_pts, 1);
N = size(bs, 1);
K = numel(rels);
p1_files = part1_files(folder, label, sim_number, P, tf_clutter);
p2p_trace_rev1(app, label + ": reading path loss for " + P + " receive points");
pathloss = NaN(N, P, K);
prop_mode = NaN(N, P);
for k = 1:P                      % P receive points, each its own files
    pl = load_digest(p1_files(k, 1), "pathloss", p1_record.digest, label);
    pm = load_digest(p1_files(k, 2), "prop_mode", p1_record.digest, label);
    if ~isequal(size(pl), [N K]) || size(pm, 1) ~= N
        error("p2p:Part2Inputs", "%s: receive point %d's path loss is %s, expected %d by %d.", label, k, mat2str(size(pl)), N, K);
    end
    if tf_clutter == 1
        cl = load_digest(p1_files(k, 3), "clutter_loss", p1_record.digest, label);
        if ~isequal(size(cl), [N K])
            error("p2p:Part2Inputs", "%s: receive point %d's clutter is %s, expected %d by %d.", label, k, mat2str(size(cl)), N, K);
        end
        pl = pl + cl;            % P.2108 clutter, column by column (Nick, 2026-12-19)
    end
    pathloss(:, k, :) = reshape(pl, N, 1, K);
    prop_mode(:, k) = pm(:, 1);
end

% 3. Digest; skip if every output carries it
settings = struct(part1_digest=string(p1_record.digest), mitigation_dB=mitis, reliability=rels, ...
    tf_clutter=tf_clutter, method="part2_rev16", code_sha=code_sha, census_sha=census_sha);
digest = sha256_hex(jsonencode(settings), azi, rx_pts, bs);
p2p_trace_rev1(app, label + ": path loss read");
if tf_recalc == 0 && carries(marker, digest) && carries(cb_file, digest) && carries(zones_file, digest)
    delete_if(error_file);
    z = load_bounded(zones_file, "zones");
    p2p_trace_rev1(app, label + ": already done, skipped");
    status = "skipped";
    n_zones = height(z);
    buffer_any = any(z.buffer_exceeded_convex | z.buffer_exceeded_radial);
    checks_any = any(z.n_kept > 0 & ~(z.convex_simple & z.convex_contains_rx & z.radial_simple & z.radial_contains_rx));
    boundary_any = any(z.boundary_status == "insufficient");
    return
end
delete_if(marker);
delete_if(cb_file);
delete_if(zones_file);
delete_if(error_file);

% 4. Zones for every mitigation and reliability
t0 = tic;
r = p2_margin_rev1(azi, rx_pts, bs, pathloss, prop_mode);
p2p_trace_rev1(app, label + ": margins done, " + numel(rels)*numel(mitis) + " zone sets");
M = numel(mitis);
cell_bound_miti = cell(M, 10, K);
rows = cell(M*K, 1);
for ri = 1:K                     % K reliabilities by M mitigations, each a zone set
    for mi = 1:M
        z = p2_zones_rev1(bs(on_grid, :), rx_pts, r.margin_db(on_grid, ri), r.margin_pp_db(on_grid, :, ri), mitis(mi), azi);
        cc = p2_zone_checks_rev1(z.convex, rx_pts);
        cr = p2_zone_checks_rev1(z.radial, rx_pts);
        bc = p2_boundary_check_rev1(bs, rx_pts, r.margin_db(:, ri), mitis(mi), azi, grid_km, probe=probe);
        [pop_c, geo_c] = p2_zone_population_rev1(z.convex, census(:, 2), census(:, 3), census(:, 4), census(:, 1));
        [pop_r, geo_r] = p2_zone_population_rev1(z.radial, census(:, 2), census(:, 3), census(:, 4), census(:, 1));
        if z.n_kept > 0          % rev15: a row with nothing kept stays empty (P2-12)
            cell_bound_miti(mi, :, ri) = {mitis(mi), z.max_knn_km, z.convex, z.max_margin_db, ...
                sprintf('%g%%', rels(ri)), z.radial, geoids_or_nan(geo_c), pop_c, geoids_or_nan(geo_r), pop_r};
        end
        rows{(ri - 1)*M + mi} = {mitis(mi), rels(ri), z.n_kept, nan_if_empty(z.max_knn_km), nan_if_empty(z.max_margin_db), ...
            {z.convex}, {z.radial}, z.convex_from_radial, z.buffer_exceeded_convex, z.buffer_exceeded_radial, ...
            cc.simple, cc.contains_rx, cr.simple, cr.contains_rx, pop_c, pop_r, {geo_c}, {geo_r}, ...
            bc.status, bc.worst_ratio, {bc.bins}, bc.probes_kept};
    end
end
zones = cell2table(vertcat(rows{:}), VariableNames=["mitigation_dB", "reliability", "n_kept", "max_knn_km", ...
    "max_margin_db", "convex", "radial", "convex_from_radial", "buffer_exceeded_convex", "buffer_exceeded_radial", ...
    "convex_simple", "convex_contains_rx", "radial_simple", "radial_contains_rx", "pop_convex", "pop_radial", ...
    "geoids_convex", "geoids_radial", "boundary_status", "boundary_worst_ratio", "boundary_bins", "boundary_probes_kept"]);
zones.boundary_status = string(zones.boundary_status);
buffer_any = any(zones.buffer_exceeded_convex | zones.buffer_exceeded_radial);
checks_any = any(zones.n_kept > 0 & ~(zones.convex_simple & zones.convex_contains_rx & zones.radial_simple & zones.radial_contains_rx));
boundary_any = any(zones.boundary_status == "insufficient");
if boundary_any
    disp_progress(app, "Part2: " + label + " warning: the zone reaches the edge of the searched area or past it " + ...
        "(insufficient boundary, worst ratio " + sprintf("%.2f", max(zones.boundary_worst_ratio)) + ", " + ...
        max(zones.boundary_probes_kept) + " probes kept)."); 
end
if buffer_any
    disp_progress(app, "Part2: " + label + " warning: a zone reaches past 90% of the simulated reach (insufficient buffer).");
end
if checks_any
    disp_progress(app, "Part2: " + label + " warning: a zone failed a check (crosses itself or misses a receive point).");
end

% 5. Save, check part 1 again, then the marker
p2p_trace_rev1(app, label + ": zones and population done, saving");
save_atomic(cb_file, struct(cell_bound_miti={cell_bound_miti}, part2_digest=digest));
save_atomic(zones_file, struct(zones=zones, part2_digest=digest));
if opts.tf_plot == 1
    plot_zones(folder, label, sim_number, zones, rx_pts, rels(1));
end
if ~isempty(opts.before_mark_fn)
    feval(opts.before_mark_fn);
end
ok = isfile(p1_marker) && isfile(p1_record_file) && isequal(load_bounded(p1_record_file, "part1_inputs"), p1_record);
if ok
    for f = reshape(p1_files(:, 1:2 + (tf_clutter == 1)), 1, [])
        ok = ok && isfile(f) && string(load_bounded(f, "part1_digest")) == string(p1_record.digest);
    end
end
if ~ok
    delete_if(cb_file);
    delete_if(zones_file);
    error("p2p:Part2Inputs", "%s: part 1 changed this location while part 2 ran it; run part 2 again after part 1.", label);
end
p2p_trace_rev1(app, label + ": part 1 files checked again, marking done");
comp_list = NaN(1);
save_atomic(marker, struct(comp_list=comp_list, part2_digest=digest));
delete_if(error_file);
status = "done";
n_zones = height(zones);
disp_progress(app, sprintf("Part2: %s done: %d sim points, %d receive points, %d zone sets, %.1f s", ...
    label, N, P, M*K, toc(t0)));
end

% ------------------------------------------------------------------------
function files = part1_files(folder, label, sim_number, P, tf_clutter)
% P by 3: path loss, mode, clutter file of each receive point
files = fullfile(folder, ["ITM_pathloss", "ITM_prop_mode", "P2108_clutter_loss"] + "_" + (1:P).' + ...
    "_" + sim_number + "_" + label + ".mat");
need = files(:, 1:2 + (tf_clutter == 1));
missing = need(~isfile(need));
if ~isempty(missing)
    [~, n] = fileparts(missing(1));
    error("p2p:Part2Inputs", "%s: part 1's file %s is missing; run part 1.", label, n);
end
end

function v = load_digest(file, var, digest, label)
S = load_struct(file, [var, "part1_digest"]);
if ~isfield(S, "part1_digest") || string(S.part1_digest) ~= string(digest)
    [~, n] = fileparts(file);
    error("p2p:Part2Inputs", "%s: %s isn't from part 1's current run (digest differs); run part 1 again.", label, n);
end
v = S.(var);
end

function v = nan_if_empty(v)
if isempty(v)
    v = NaN;
end
end

function g = geoids_or_nan(geoids)
% rev15 stored NaN(1,1) when no tract was inside
if isempty(geoids)
    g = NaN(1, 1);
else
    g = geoids;
end
end

function tf = carries(file, digest)
% The file loads and holds part2_digest == digest; a file that won't load
% is deleted (Nick's rule: corrupt files are deleted and recomputed)
tf = false;
if ~isfile(file)
    return
end
try
    S = load(file, "part2_digest");
    tf = isfield(S, "part2_digest") && string(S.part2_digest) == digest;
catch
    delete_if(file);
end
end

function plot_zones(folder, label, sim_number, zones, rx_pts, rel)
% One map: convex and radial zones of every mitigation at the first
% reliability, behind tf_plot (servers skip it)
f = figure(Visible="off");
cleanup = onCleanup(@() close(f));
gx = geoaxes(f);
hold(gx, "on")
for k = find(zones.reliability == rel & zones.n_kept > 0).'
    c = zones.convex{k};
    rd = zones.radial{k};
    geoplot(gx, c(:, 1), c(:, 2), "-", LineWidth=1.5, DisplayName=sprintf("Convex, %g dB", zones.mitigation_dB(k)));
    geoplot(gx, rd(:, 1), rd(:, 2), "--", LineWidth=1.5, DisplayName=sprintf("Radial, %g dB", zones.mitigation_dB(k)));
end
geoscatter(gx, rx_pts(:, 1), rx_pts(:, 2), 40, "k", "filled", DisplayName="Receive point");
legend(gx, Location="northeastoutside")
title(gx, sprintf("%s zones, %g%% reliability", label, rel), Interpreter="none")
try
    geobasemap(gx, "streets-light")
catch
    geobasemap(gx, "grayland")          % no internet: an offline basemap
end
exportgraphics(f, fullfile(folder, "Zones_" + label + "_ITM_" + sim_number + ".png"), Resolution=150);
clear cleanup
end

function write_summary(file, summary)
tmp = file + ".part_" + string(java.util.UUID.randomUUID()) + ".csv";
writetable(summary, tmp);
move_atomic(tmp, file);
end

function save_status(rev_folder, sim_number, labels, wait_s)
% The status file from the markers on disk, saved only while holding the
% checkout file (exclusive create), the lock part 1 rev17 takes (P2-04)
checkout = fullfile(rev_folder, "TF_checkout_ITM_" + sim_number + "_contour_pop_status.mat");
target = java.io.File(char(checkout)).toPath();
t0 = tic;
while true                       % bounded by wait_s
    try
        java.nio.file.Files.createFile(target, javaArray("java.nio.file.attribute.FileAttribute", 0));
        break
    catch
        if toc(t0) > wait_s
            error("p2p:Part2Load", "The checkout file %s wasn't released in %g s.", checkout, wait_s);
        end
        pause(0.2)
    end
end
release = onCleanup(@() delete_if(checkout));
done = isfile(fullfile(rev_folder, labels, labels + "_ITM_" + sim_number + "_contour_pop_status.mat"));
cell_status = [cellstr(labels), num2cell(double(done(:)))];
save_atomic(fullfile(rev_folder, "cell_ITM_" + sim_number + "_contour_pop_status.mat"), struct(cell_status={cell_status}));
clear release
end

% ------------------------------------------------------------------------
function h = code_sha256()
% SHA-256 of this file and the helpers, so a code change recomputes zones
names = ["p2_nearest_azimuth_rev1", "p2_margin_rev1", "p2_zones_rev1", "p2_zone_checks_rev1", "p2_zone_population_rev1", ...
    "p2_boundary_check_rev1"];
files = [string(mfilename("fullpath")) + ".m", arrayfun(@(n) string(which(n)), names)];
if any(files == "")
    error("p2p:Part2Inputs", "A part 2 helper isn't on the path.");
end
md = java.security.MessageDigest.getInstance("SHA-256");
for f = files                    % seven files
    md.update(read_bytes(f));
end
h = hex(md.digest());
end

function h = file_sha256(file)
md = java.security.MessageDigest.getInstance("SHA-256");
md.update(read_bytes(file));
h = hex(md.digest());
end

function b = read_bytes(file)
fid = fopen(file, "r");
if fid < 0
    error("p2p:Part2Load", "Can't read %s.", file);
end
c = onCleanup(@() fclose(fid));
b = fread(fid, Inf, "*uint8");
end

function h = sha256_hex(json, varargin)
md = java.security.MessageDigest.getInstance("SHA-256");
md.update(unicode2native(char(json), "UTF-8"));
bytes = cellfun(@(v) typecast([size(v), reshape(double(v), 1, [])], "uint8"), varargin, UniformOutput=false);
md.update([uint8([]), bytes{:}]);
h = hex(md.digest());
end

function h = hex(d)
h = lower(string(reshape(dec2hex(typecast(d, "uint8"), 2).', 1, [])));
end

function v = load_bounded(file, var)
v = load_struct(file, var).(var);
end

function S = load_struct(file, vars)
names = cellstr(vars);
for attempt = 1:10
    try
        S = load(file, names{:});
        if ~isfield(S, names{1})
            error("p2p:Part2Load", "%s has no %s.", file, names{1});
        end
        return
    catch err
        if attempt == 10 || err.identifier == "p2p:Part2Load"
            error("p2p:Part2Load", "Can't load %s from %s: %s", names{1}, file, err.message);
        end
        pause(0.5)
    end
end
end

function save_atomic(file, S)
[folder, name] = fileparts(file);
for attempt = 1:10
    tmp = fullfile(folder, name + ".part_" + string(java.util.UUID.randomUUID()) + ".mat");
    try
        save(tmp, "-struct", "S");
        move_atomic(tmp, file);
        return
    catch err
        delete_if(tmp);
        if attempt == 10
            error("p2p:Part2Load", "Can't save %s: %s", file, err.message);
        end
        pause(0.5)
    end
end
end

function move_atomic(src, dst)
java.nio.file.Files.move(java.io.File(char(src)).toPath(), java.io.File(char(dst)).toPath(), ...
    [java.nio.file.StandardCopyOption.REPLACE_EXISTING, java.nio.file.StandardCopyOption.ATOMIC_MOVE]);
end

function delete_if(file)
if isfile(file)
    delete(file);
end
end
