function part1_calc_pathloss_clutter2108_dist_max64_rev18(app, rev_folder, parallel_flag, workers, cell_sim_data, tf_itm_dll, tf_recalc_pathloss, tf_server_status)
%PART1_CALC_PATHLOSS_CLUTTER2108_DIST_MAX64_REV18 Path loss for every location, single entry or aggregate.
%   Rev18 (2026-12-28) is rev17 plus two options for the aggregate.
%   With neither used, every path loss, mode, and clutter value equals
%   rev17's. Two things differ in the files:
%     - The settings of the path loss cache, and so the digest, also hold a
%       SHA-256 hash of the text of this file, pathloss_chunk_cache_rev1,
%       and the ITM engine's folder. With clutter, the digest also holds
%       the hash of the P.2108 folder. The digest already holds
%       the matlab_single_entry commit, but an edit that isn't
%       committed didn't change it, and old path loss stayed. Now any
%       edit to those files, even to a comment, computes every location again
%       on the next call, with a message. So does the first call after rev17
%       or an earlier rev18. Terrain tiles aren't hashed. Line ends don't count, because git can change
%       them. The old cache folders stay until tf_recalc_pathloss = 1. A
%       compiled app can't read its source: there, the words "compiled app"
%       take the hash's place, and the commit it was built from stands for
%       the code.
%     - _part1_inputs.mat also holds settings: FreqMHz, reliability,
%       confidence, Tpol, and tf_clutter. The aggregate's Part 2 compares
%       them with the site's row.
%     tf_clutter 3: P.2108 clutter on urban and suburban towers only, the
%       rule in part1_calc_pathloss_clutter2108_dist_max64_rev14
%       (general_terrestrial_pathloss). Column 9 of sim_array_list_bs is the
%       area code: 1 urban, 2 suburban, 3 rural (0 dB). Any other code stops
%       the location; rev14 gave those towers clutter. A single-entry grid
%       has no column 9. Its one height gives the area type, with the
%       aggregate's heights: 20 m is urban, 25 m suburban, and 35 m rural.
%       Any other height stops the location.
%     tx_source (an optional cell_sim_data column) 'base_stations',
%       'ue_grid', or 'ue_per_sector': each transmitter keeps its own height,
%       column 3 of sim_array_list_bs, and tx_height_m isn't used. Missing,
%       blank, or 'grid': every height must equal tx_height_m, as in rev17.
%   Everything below is rev17's description.
%
%PART1_CALC_PATHLOSS_CLUTTER2108_DIST_MAX64_REV17 Path loss for every location, with inputs from cell_sim_data.
%   part1_calc_pathloss_clutter2108_dist_max64_rev17(app, rev_folder,
%       parallel_flag, workers, cell_sim_data, tf_itm_dll,
%       tf_recalc_pathloss, tf_server_status)
%   computes the ITM path loss from every sim point part 0 laid down
%   (<label>_sim_array_list_bs.mat) to each receive point, for every
%   location in cell_sim_data, and saves it for part 2. It does nothing
%   else (no zone or edge logic). Rev17 (PLAN_part1_rev17.md) keeps rev16's
%   files and interface and changes:
%
%   Inputs: every one from the location's cell_sim_data row
%     location_sim_inputs_rev2 reads reliability, confidence, FreqMHz, Tpol,
%     tf_clutter, and tx_height_m; the receive points are the row's
%     base_protection_pts. The whole row must equal part0_row, the row part
%     0 saved in <label>_sim_inputs.mat, and part 0's marker
%     (<label>_file_<sim>_grid_points_status.mat) must be no older than
%     that file; otherwise the location stops with p2p:Part1Inputs (run
%     part 0 again). part 0's <label>_base_protection_pts.mat, which part 2
%     reads, must equal the row, and column 3 of every sim point must equal
%     tx_height_m. numel(reliability) must equal the Rev folder's.
%
%   Path loss: pathloss_chunk_cache_rev1, one cache per location folder
%     (cache_dir = <rev_folder>/<label>), one folder per receive point
%     (cache_name rx_<k>). All paths are split into 24 to 64 chunks
%     (rev14's rule), chunks with missing paths are worked in random order
%     (parfor with parallel_flag), and each chunk is saved once, as its own
%     file, by the worker that computes it; nothing is rewritten. Corrupt
%     chunk files are deleted and recomputed. Keys (transmitter latitude, longitude,
%     height) and losses are stored as doubles (full precision). The folder
%     is named by a SHA-256 hash of the ITM settings (sig: FreqMHz, reliability,
%     confidence, Tpol, engine, itm_p2p_mechanism_rev1's settings, and the
%     matlab_single_entry commit, from p2p_pinned_commit_rev1). Its
%     compute function is itm_p2p_mechanism_rev1 (tf_itm_dll 0) or the
%     SEADLib mechanism (tf_itm_dll 1, serial, in the location folder).
%
%   Paths under 1 km (ITM's lower limit) get free-space loss on the slant
%     range, the same in every reliability column, with mode 0 (line of
%     sight); they never reach ITM, so ITM's distance warning doesn't fire.
%     The rule is in the cache settings.
%
%   Checks on every result, from the cache or not: finite; not 9999 dB
%     or more (the error level: SEADLib's 999, 1000, and Inf are set to it by
%     seadlib_error_level_rev1; 2026-12-23); mode not 999 or 333 (both
%     engines, red team RT-09); not more than 6 dB below free space on the slant range.
%
%   Clutter (tf_clutter 1 or 3, as above; 0 is none, other values stop the
%   location. FreqMHz must be 500 to 67,000 MHz, P.2108's range):
%     ITU-R P.2108 sec. 3.2 from itu_p2108 (pinned in
%     p2p/config/dependencies_p2p_rev1.csv; its commit is in the digest), one vectorized p2108_terrestrial_rev1 call,
%     distances as a column and reliability as a row; 0 dB under 0.25 km.
%     Part 2 adds it to the path loss.
%
%   Outputs, in <rev_folder>/<label>/ (rev16's names, variables, shapes)
%     ITM_pathloss_<pt>_<sim>_<label>.mat        pathloss      N by K
%     ITM_prop_mode_<pt>_<sim>_<label>.mat       prop_mode     N by 1
%     P2108_clutter_loss_<pt>_<sim>_<label>.mat  clutter_loss  N by K
%       Each of the three also holds part1_digest, the location's digest,
%       so a stale file is never taken for a finished one.
%     <label>_ITM_<sim>_part1_inputs.mat          digest and engine
%     <label>_ITM_<sim>_dll_status.mat            completion marker
%     pathloss_<hash>_rx_<pt>/chunk_<keyhash>.mat the path loss cache
%   Files for receive points above the current count are deleted. In
%   <rev_folder>: cell_ITM_<sim>_dll_status.mat, 1 for each completed
%   location and 0 for the rest.
%
%   Restarts and several servers
%     - A finished location is skipped when tf_recalc_pathloss = 0 and its
%       SHA-256 digest (sig, the sim points, the receive points,
%       tf_clutter) is unchanged; otherwise it is recomputed (only changed
%       paths are computed, through the cache) and part 2's cache files
%       (<label>_array_full_pl_data_ITM_*km.mat,
%       <label>_full_prop_mode_data_ITM_*km.mat) are deleted, with part
%       2's marker for the location (<label>_ITM_<sim>_contour_pop_status.mat)
%       and part 2 rev16's cell_bound_ITM_<sim>_<label>.mat and zones file;
%       its entry in <rev_folder>/cell_ITM_<sim>_contour_pop_status.mat is
%       set to 0 under part 2's checkout file (RT-07).
%       tf_recalc_pathloss = 1 also deletes the location's path loss cache
%       and ignores finished per-point files.
%     - Locations (folder_idx), receive points, and chunks run in an order
%       unique to each process (process_rand_stream_rev1; RT-03).
%     - A receive point whose three final files are ready for the digest
%       (final_point_ready_rev1, the persistent exist check: a file that
%       won't load is deleted) is skipped, and the same check stops its
%       chunks once another server finishes it (rev14's tf_stop_subchunk).
%     - A location that stops writes <label>_ITM_<sim>_error.mat and gets
%       no marker; the others still run, and the call ends with
%       p2p:Part1Failed.
%     - No cd except around the SEADLib call. Writes are atomic (java.nio
%       ATOMIC_MOVE); loads and saves retry at most 10 times. Two servers on
%       one location: each skips a chunk file that already exists, and a
%       chunk file is never replaced, so nothing is lost or overwritten.
%
%   Progress: two waitbars (p2p_waitbar_rev1). "Multi-Folder Pathloss" stays
%   open for the whole call and counts folders; "Single-Folder ITM" counts
%   the chunks of the folder being computed.
%
%   Inputs
%     app                 app handle, or 1 for none
%     rev_folder          Rev folder path, ending in Rev<number>
%     parallel_flag       1: the chunks run with parfor on a pool of `workers`
%     workers             pool size when parallel_flag is 1
%     cell_sim_data       header row plus one row per location
%     tf_itm_dll          0 matlab_itm, 1 SEADLib
%     tf_recalc_pathloss  1 recomputes every location from scratch
%     tf_server_status    passed to server_status_rev2
%
%   Errors: p2p:ItmEngine (bad tf_itm_dll, or a failed result check),
%   p2p:Part1Inputs (per location, recorded), p2p:Part1Failed (end of
%   call), p2p:Part1Load (a file that won't load after 10 tries).
%
%   Built-ins: distance, wgs84Ellipsoid, RandStream, randperm, java.nio
%   Files.move, java.security.MessageDigest, typecast, jsonencode,
%   isequaln, readtable, onCleanup. Cache: pathloss_chunk_cache_rev1. Considered checkout_cell_status_rev1 and
%   finish_cell_status_rev1: they spin forever on a stale lock and mark
%   failed folders complete (red team RT-06, RT-07), so not used.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string
    parallel_flag (1, 1) double {mustBeMember(parallel_flag, [0 1])}
    workers (1, 1) double {mustBePositive, mustBeInteger}
    cell_sim_data cell
    tf_itm_dll (1, 1) double
    tf_recalc_pathloss (1, 1) double {mustBeMember(tf_recalc_pathloss, [0 1])}
    tf_server_status (1, 1) double
end

if ~ismember(tf_itm_dll, [0 1])
    error("p2p:ItmEngine", "tf_itm_dll must be 0 (matlab_itm) or 1 (SEADLib), not %g.", tf_itm_dll);
end
rev_folder = strip(rev_folder, "right", filesep);
[~, rev_name] = fileparts(rev_folder);
sim_number = str2double(extractAfter(rev_name, "Rev"));
if ~isfolder(rev_folder) || ~startsWith(rev_name, "Rev") || ~(isfinite(sim_number) && sim_number == round(sim_number))
    error("p2p:Part1Inputs", "rev_folder must be an existing folder named Rev<number>: %s", rev_folder);
end
p2p_trace_rev1(app, "Part 1 start: " + rev_name + ", tf_itm_dll " + tf_itm_dll);
server_status_rev3(app, tf_server_status)

if size(cell_sim_data, 1) < 2
    error("p2p:Part1Inputs", "cell_sim_data needs a header row and at least one location row.");   % RT-15
end
header = string(cell_sim_data(1, :));
label_col = find(matches(header, "data_label1"));
if numel(label_col) ~= 1
    error("p2p:Part1Inputs", "cell_sim_data needs exactly one data_label1 column.");
end
labels = string(cell_sim_data(2:end, label_col));
[u, ~, j] = unique(labels);
dup = u(accumarray(j, 1) > 1);
if ~isempty(dup)
    error("p2p:Part1Inputs", "cell_sim_data lists these locations more than once: %s", strjoin(dup, ", "));   % RT-12
end
rev_inputs = rev_folder_inputs(rev_folder);
p2p_trace_rev1(app, "Rev folder inputs read");
mse_commit = pinned_commit("matlab_single_entry");
p2108_commit = pinned_commit("itu_p2108");
own_file = string(mfilename("fullpath")) + ".m";
engine_file = "itm_p2p_mechanism_rev1";
if tf_itm_dll ~= 0
    engine_file = "ITMP2P_mechanism_rev4_embed_height";
end
code_sha = code_sha256([own_file; which("pathloss_chunk_cache_rev1"); source_files(engine_file)]);
p2108_sha = code_sha256(source_files("p2108_terrestrial_rev1"));
p2p_trace_rev1(app, "pipeline " + mse_commit + ", itu_p2108 " + p2108_commit + ", part 1 " + code_sha);
if ~isfield(rev_inputs, "reliability")
    error("p2p:Part1Inputs", "%s has no reliability.mat; part 2 needs it.", rev_folder);
end

% Folders the run ignores
d = dir(rev_folder);
sub = string({d([d.isdir]).name});
extra = setdiff(sub(~startsWith(sub, ".")), labels);
if ~isempty(extra)
    disp_progress(app, "Part1: folders not in cell_sim_data, ignored: " + strjoin(extra, ", "));
end

if parallel_flag == 1
    pool = gcp("nocreate");
    if isempty(pool)
        parpool(p2p_worker_count_rev1(workers));   % at least 2 GB per worker, no more than the cores
    end
end

p2p_trace_rev1(app, numel(labels) + " locations, parallel_flag " + parallel_flag);
% RANDOM: the order of the locations only. It does not change a result
order = randperm(process_rand_stream_rev1(), numel(labels));   % folder_idx order, unique per process (RT-03)
failed = strings(0, 1);
before = tf_recalc_pathloss == 0 & isfile(fullfile(rev_folder, labels, labels + "_ITM_" + sim_number + "_dll_status.mat"));
bar = p2p_waitbar_rev1("start", "Multi-Folder Pathloss", numel(labels), nnz(before));   % one bar for all of part 1 (2026-12-22)
close_bar = onCleanup(@() p2p_waitbar_rev1("close", bar));                 % also on an error or Ctrl+C
for k = order
    label = labels(k);
    folder = fullfile(rev_folder, label);
    p2p_trace_rev1(app, "location " + label);
    try
        run_location(app, folder, label, sim_number, cell_sim_data([1, k + 1], :), rev_inputs, ...
            tf_itm_dll, tf_recalc_pathloss, parallel_flag, mse_commit, p2108_commit + " " + p2108_sha, code_sha);
    catch err
        failed(end + 1, 1) = label + " (" + err.identifier + ")"; %#ok<AGROW>
        p2p_trace_rev1(app, label + " failed: " + err.identifier);
        % No error file beside a location another server (or an earlier
        % run) finished: its marker is on disk (RT-09)
        if isfolder(folder) && ~isfile(fullfile(folder, label + "_ITM_" + sim_number + "_dll_status.mat"))
            part1_error = struct(identifier=err.identifier, message=err.message);
            save_atomic(fullfile(folder, label + "_ITM_" + sim_number + "_error.mat"), "part1_error", part1_error);
        end
        disp_progress(app, "Part1: " + label + " failed: " + err.message);
    end
    if ~before(k)
        p2p_waitbar_rev1("tick", bar, numel(failed));   % finished by any server, or failed: ticked off
    end
    server_status_rev3(app, tf_server_status)
end
clear close_bar

% Compatibility status file: 1 for each location whose marker is on disk.
% Built from the markers, not this server's own list, so a server that
% finishes last can't mark a location another server finished as 0
% (RT-08). No active code reads it (part 1 rev14 to rev16 did).
p2p_trace_rev1(app, numel(labels) + " locations tried, " + numel(failed) + " failed");
done = isfile(fullfile(rev_folder, labels, labels + "_ITM_" + sim_number + "_dll_status.mat"));
cell_status = [cellstr(labels), num2cell(double(done(:)))];
save_atomic(fullfile(rev_folder, "cell_ITM_" + sim_number + "_dll_status.mat"), "cell_status", cell_status);
server_status_rev3(app, tf_server_status)
if ~isempty(failed)
    error("p2p:Part1Failed", "Part 1 failed for %d location(s): %s", numel(failed), strjoin(failed, "; "));
end
end

% ------------------------------------------------------------------------
function run_location(app, folder, label, sim_number, csd_rows, rev_inputs, tf_itm_dll, tf_recalc, parallel_flag, mse_commit, p2108_commit, code_sha)
% Path loss for one location: check the inputs, compute what is missing, save, then mark it done
if ~isfolder(folder)
    error("p2p:Part1Inputs", "%s has a cell_sim_data row but no folder.", label);
end
tag = label + "_ITM_" + sim_number;
p2p_trace_rev1(app, label + ": checking part 0 files");
marker = fullfile(folder, tag + "_dll_status.mat");
inputs_file = fullfile(folder, tag + "_part1_inputs.mat");
error_file = fullfile(folder, tag + "_error.mat");
% array_mitigation is for the aggregate's Part 3. A changed list never stops
% this part or computes a location again. The aggregate's Part 0 leaves it
% out of part0_row, and single entry's saves the whole row
extra_col = string(csd_rows(1, :)) == "array_mitigation";
csd_rows(:, extra_col) = [];
header = string(csd_rows(1, :));
row = csd_rows(2, :);

% 1. Inputs, all from the row, which must be the row part 0 used
tf_own_heights = own_heights(label, header, row);
if tf_own_heights
    % location_sim_inputs_rev2 wants every single-entry input. These set the
    % grid, which base stations don't have, and nothing here reads them.
    for n = ["tx_height_m", "grid_spacing", "sim_scale_factor", "max_itm_dist_km"]
        if ~isfield(rev_inputs, n)
            rev_inputs.(n) = 1;
        end
    end
end
row_inputs = location_sim_inputs_rev2(app, row, csd_rows(1, :).', rev_inputs);
sim_inputs_file = fullfile(folder, label + "_sim_inputs.mat");
part0_marker = fullfile(folder, label + "_file_" + sim_number + "_grid_points_status.mat");
if ~isfile(sim_inputs_file) || ~isfile(part0_marker)
    error("p2p:Part1Inputs", "%s: part 0's _sim_inputs.mat or completion marker is missing; run part 0.", label);
end
part0_row = load_bounded(sim_inputs_file, "part0_row");
if numel(part0_row) == numel(extra_col)
    part0_row(extra_col) = [];
end
if ~isequaln(part0_row, row)
    error("p2p:Part1Inputs", "%s: the cell_sim_data row changed after part 0; run part 0 again.", label);
end
if dir(part0_marker).datenum < dir(sim_inputs_file).datenum
    error("p2p:Part1Inputs", "%s: part 0's marker is older than _sim_inputs.mat (part 0 didn't finish); run part 0 again.", label);
end
% The six inputs part 1 uses, kept with rmfield (no field-by-field loop)
used_names = ["reliability", "confidence", "FreqMHz", "Tpol", "tf_clutter", "tx_height_m"];
missing = setdiff(used_names, string(fieldnames(row_inputs)));
if ~isempty(missing)
    error("p2p:Part1Inputs", "%s: no value for %s.", label, strjoin(missing, ", "));
end
used = rmfield(row_inputs, setdiff(string(fieldnames(row_inputs)), used_names));
used.reliability = used.reliability(:).';
if any(used.reliability <= 0 | used.reliability >= 100) || any(used.confidence <= 0 | used.confidence >= 100)
    error("p2p:Part1Inputs", "%s: reliability and confidence must be inside (0, 100).", label);
end
if ~isscalar(used.FreqMHz) || used.FreqMHz < 20 || used.FreqMHz > 20000
    error("p2p:Part1Inputs", "%s: FreqMHz must be one value from 20 to 20,000 MHz.", label);
end
if ~isscalar(used.tf_clutter) || ~ismember(used.tf_clutter, [0 1 3])
    error("p2p:Part1Inputs", "%s: tf_clutter must be 0 (no clutter), 1 (P.2108 sec. 3.2 on every tower), or 3 (urban and suburban only), not %s.", ...
        label, mat2str(used.tf_clutter));
end
if used.tf_clutter ~= 0 && used.FreqMHz < 500
    error("p2p:Part1Inputs", "%s: with clutter, FreqMHz must be 500 MHz or more, the start of P.2108's range, not %g.", label, used.FreqMHz);
end
if ~isscalar(used.Tpol) || ~ismember(used.Tpol, [0 1])
    error("p2p:Part1Inputs", "%s: Tpol must be 0 or 1.", label);
end
if numel(used.reliability) ~= numel(rev_inputs.reliability)
    error("p2p:Part1Inputs", "%s: %d reliability values, but the Rev folder has %d; part 2 sizes by the Rev folder's.", ...
        label, numel(used.reliability), numel(rev_inputs.reliability));
end

% 2. Points: receive points from the row (part 2's file must agree), sim points from part 0
pp_col = find(matches(header, "base_protection_pts"));
if ~isscalar(pp_col)
    error("p2p:Part1Inputs", "%s: cell_sim_data needs one base_protection_pts column.", label);
end
rx_pts = double(row{pp_col});
if isempty(rx_pts) || size(rx_pts, 2) < 3 || any(~isfinite(rx_pts(:, 1:3)), "all")
    error("p2p:Part1Inputs", "%s: base_protection_pts needs rows of [lat lon height].", label);
end
rx_pts = rx_pts(:, 1:3);
bs_file = fullfile(folder, label + "_sim_array_list_bs.mat");
rx_file = fullfile(folder, label + "_base_protection_pts.mat");
if ~isfile(bs_file) || ~isfile(rx_file)
    error("p2p:Part1Inputs", "%s: missing _sim_array_list_bs.mat or _base_protection_pts.mat; run part 0.", label);
end
rx_saved = double(load_bounded(rx_file, "base_protection_pts"));
if ~isequaln(rx_saved(:, 1:min(3, end)), rx_pts)
    error("p2p:Part1Inputs", "%s: _base_protection_pts.mat (part 2 reads it) differs from the row; run part 0 again.", label);
end
bs = load_bounded(bs_file, "sim_array_list_bs");
if size(bs, 2) < 3                     % no rows is allowed: area inside 1 km (2026-12-21)
    error("p2p:Part1Inputs", "%s: sim_array_list_bs needs rows of [lat lon height].", label);
end
area_code = tower_area_code(label, bs, used, tf_own_heights);
bs = double(bs(:, 1:3));
if any(~isfinite(bs), "all")
    error("p2p:Part1Inputs", "%s: sim_array_list_bs has a latitude, longitude, or height that isn't finite.", label);
end
p2p_trace_rev1(app, label + ": " + size(bs, 1) + " sim points read");
if ~tf_own_heights && any(abs(bs(:, 3) - used.tx_height_m) > 1e-9)
    error("p2p:Part1Inputs", "%s: sim point heights differ from the row's tx_height_m (%g m); run part 0 again.", label, used.tx_height_m);
end
num_bs = size(bs, 1);

% 3. Digest of everything that sets the saved results; skip if unchanged
sig = cache_sig(used, tf_itm_dll, mse_commit, code_sha);
clutter_tag = "";
if used.tf_clutter ~= 0
    clutter_tag = "itu_p2108@" + p2108_commit;     % the clutter code's commit, only when clutter is on
end
digest_parts = {bs, rx_pts, used.tf_clutter};
if used.tf_clutter == 3
    digest_parts{end + 1} = area_code;             % a changed area code changes the clutter
end
% CACHE: the digest covers the settings, the code, the grid points, and the receive points. A
% location with finished files for the same digest is skipped. tf_recalculate 1 computes it again
digest = sha256_hex(jsonencode(sig) + clutter_tag, digest_parts{:});
record = struct(digest=digest, engine=engine_name(tf_itm_dll), settings=rmfield(used, "tx_height_m"));
final = @(k) fullfile(folder, ["ITM_pathloss", "ITM_prop_mode", "P2108_clutter_loss"] + ...
    "_" + k + "_" + sim_number + "_" + label + ".mat");
num_rx = size(rx_pts, 1);
old = load_record(inputs_file);
if tf_recalc == 0 && isfile(marker) && isstruct(old) && all(isfield(old, ["digest", "engine"])) ...
        && isequal({old.digest, old.engine}, {record.digest, record.engine}) ...
        && all(arrayfun(@(k) final_point_ready_rev1(final(k), digest), 1:num_rx))   % RT-10: every point's files too
    p2p_trace_rev1(app, label + ": already done, skipped");
    if ~isequal(old, record)                       % a record with no settings
        save_atomic(inputs_file, "part1_inputs", record);
    end
    delete_if(error_file);                                                        % RT-09
    return
end
if tf_recalc == 0 && isfile(marker) && isstruct(old) && isfield(old, "digest") && ~isequal(old.digest, record.digest)
    disp_progress(app, "Part1: " + label + ": the inputs, or the code of Part 1, changed since its path loss was made, so it is computed again");
end
delete_if(marker);
p2p_trace_rev1(app, label + ": computing path loss");
delete_if(error_file);
delete_pattern(folder, label + "_array_full_pl_data_ITM_*km.mat");   % part 2's cache
delete_pattern(folder, label + "_full_prop_mode_data_ITM_*km.mat");
reset_part2_status(folder, label, sim_number);                        % RT-07
if tf_recalc == 1
    delete_cache(folder);                                                % from scratch
end

% 4 to 6. Each receive point, in an order unique to this process (rev15's
% array_rand_point_idx), through the location's cache. A point whose three
% final files are ready for this digest (final_point_ready_rev1, the
% persistent exist check) is skipped; the same check is the cache's
% stop_fn, so chunks stop once another server finishes the point (rev14's
% tf_stop_subchunk). tf_recalc = 1 ignores finished files (rev15).
t0 = tic;
fn = @(t, r) compute_paths(app, folder, t, r, used, tf_itm_dll);
n_cached = 0;
n_skipped = 0;
% RANDOM: the order of the receive points only. It does not change a result
for point_idx = randperm(process_rand_stream_rev1(), num_rx)
    files = final(point_idx);
    if tf_recalc == 0 && final_point_ready_rev1(files, digest)
        n_skipped = n_skipped + 1;
        continue
    end
    stop_fn = [];
    if tf_recalc == 0
        stop_fn = @() final_point_ready_rev1(files, digest);
    end
    rx = rx_pts(point_idx, :);
    p2p_trace_rev1(app, label + ": receive point " + point_idx + " of " + num_rx);
    if num_bs == 0                       % no sim points: empty files, no path loss to compute
        K = numel(used.reliability);
        save_atomic(files(1), "pathloss", zeros(0, K), digest);
        save_atomic(files(2), "prop_mode", zeros(0, 1), digest);
        save_atomic(files(3), "clutter_loss", zeros(0, K), digest);
        continue
    end
    bar_label = label;                   % the single-folder ITM bar
    if num_rx > 1
        bar_label = label + ", receive point " + point_idx + " of " + num_rx;
    end
    [res, info] = pathloss_chunk_cache_rev1(app, bs, repmat(rx, num_bs, 1), sig, folder, compute_fn=fn, ...
        parallel=(parallel_flag == 1 && tf_itm_dll == 0), cache_name="rx_" + point_idx, stop_fn=stop_fn, progress_label=bar_label);
    if info.stopped
        n_skipped = n_skipped + 1;          % another server finished this point
        continue
    end
    n_cached = n_cached + info.n_cached;
    pathloss = res.loss_db;
    prop_mode = res.mode_code;
    check_loss(label, pathloss, prop_mode, bs, rx, used, num_bs);
    p2p_trace_rev1(app, label + ": path loss checked, saving");
    % OUTPUT: path loss (dB, without clutter), ITM mode, and clutter loss (dB), one file each for the
    % receive point. Part 2 adds the clutter
    clutter_loss = clutter(bs, rx, used, num_bs, area_code);
    save_atomic(files(1), "pathloss", pathloss, digest);
    save_atomic(files(2), "prop_mode", prop_mode, digest);
    save_atomic(files(3), "clutter_loss", clutter_loss, digest);
end
not_ready = find(~arrayfun(@(k) final_point_ready_rev1(final(k), digest), 1:num_rx));
if ~isempty(not_ready)
    error("p2p:Part1Load", "%s: receive point(s) %s have no finished files for these inputs.", label, mat2str(not_ready));
end
delete_extra_points(folder, label, sim_number, num_rx);
p2p_trace_rev1(app, label + ": every receive point saved");
save_atomic(inputs_file, "part1_inputs", record);
comp_list = NaN(1);
save_atomic(marker, "comp_list", comp_list);
delete_if(error_file);                 % last: a failure written meanwhile by another server doesn't survive (RT-09)
disp_progress(app, sprintf("Part1: %s done: %d sim points, %d receive points (%d already finished), %d paths from the cache, %s, %.1f s", ...
    label, num_bs, num_rx, n_skipped, n_cached, engine_name(tf_itm_dll), toc(t0)));
end

% ------------------------------------------------------------------------
function [loss_db, elev_deg, mode_code] = compute_paths(app, folder, tx, rx, used, tf_itm_dll)
% The cache's compute function: one row of rx per row of tx (one receive
% point repeated). Same engine calls as rev16; no takeoff angles.
if any(abs(rx - rx(1, :)) > 0, "all")
    error("p2p:ItmEngine", "compute_paths expects one receive point per call.");
end
% Paths under 1 km (ITM's lower limit) get free-space loss on the slant
% range and mode 0 (line of sight), and never reach ITM, so no warning
% (2026-12-19: "Just do fspl for paths under 1km. No warn.")
n = size(tx, 1);
K = numel(used.reliability);
d_km = distance(rx(1, 1), rx(1, 2), tx(:, 1), tx(:, 2), wgs84Ellipsoid("km"));
short = d_km < 1;
loss_db = NaN(n, K);
mode_code = zeros(n, 1);
% ASSUMPTION: paths under 1 km get free-space loss, with no terrain
loss_db(short, :) = repmat(fspl_db(d_km(short), tx(short, 3) - rx(1, 3), used.FreqMHz), 1, K);
if any(~short)
    if tf_itm_dll == 0
        % matlab_itm holds every profile of a call in memory (one point each
        % 30 m), so long paths go in blocks of at most 100,000 km in total.
        % Each path's loss doesn't depend on the others in its call.
        far = find(~short);
        block = ceil(cumsum(d_km(far)) / 1e5);
        L = NaN(numel(far), K);
        pm = NaN(numel(far), 1);
        for b = unique(block).'              % one block for most sites
            i = block == b;
            [L(i, :), one] = itm_p2p_mechanism_rev1(tx(far(i), :), rx(1, :), used.reliability, used.confidence, ...
                used.FreqMHz, used.Tpol, validity="warn");
            pm(i) = double(one(:, 1));
        end
    else
        [L, pm] = seadlib_chunk(app, folder, tx(~short, :), rx(1, :), used);
    end
    loss_db(~short, :) = L;
    mode_code(~short) = double(pm(:, 1));
end
[~, label] = fileparts(folder);
check_loss(label, loss_db, mode_code, tx, rx(1, :), used, n);      % before the cache saves it: a refused loss would come back on every run
elev_deg = NaN(n, 2);
end

function sig = cache_sig(used, tf_itm_dll, mse_commit, code_sha)
% Every setting that changes the loss; the cache names its file by its hash
sig = struct(FreqMHz=used.FreqMHz, reliability=used.reliability, confidence=used.confidence, ...
    Tpol=used.Tpol, engine=engine_name(tf_itm_dll), mechanism="itm_p2p_mechanism_rev1", ...
    epsilon=25, sigma=0.02, mdvar=13, climate_rule="endpoints", N_0="midpoint", ...
    terrain_source="auto", spacing="default", validity="warn", matlab_single_entry=mse_commit, ...
    short_paths="free space under 1 km", part1_code=code_sha);
end

function files = source_files(name)
% The .m files beside a function, and in the private folder there: where the
% function on the path keeps its helpers
file = string(which(name));
if file == ""
    files = strings(0, 1);                 % the engine isn't on the path. The call to it says so
    return
end
d = [dir(fullfile(fileparts(file), "*.m")); dir(fullfile(fileparts(file), "private", "*.m"))];
files = sort(string(fullfile({d.folder}, {d.name}))).';
end

function h = code_sha256(files)
% SHA-256 of the files' names and text, without the line ends that git can
% change. An edit to one of them can change a loss
if isdeployed
    h = "compiled app";                    % its source is encrypted; the commit in its build info stands for it
    return
end
[~, names] = fileparts(files);
text = arrayfun(@(f) string(erase(fileread(f), char(13))), files);
text = char(strjoin([names(:), text(:)].', newline));
h = sha256_hex(text, numel(text));         % sha256_hex needs one array or more
end

function h = sha256_hex(json, varargin)
% SHA-256 of the settings text and the numeric arrays (their bytes)
md = java.security.MessageDigest.getInstance("SHA-256");
md.update(unicode2native(char(json), "UTF-8"));
% Each array's size and values as bytes, in one update (the same digest as
% one update per array: SHA-256 is fed as a stream)
bytes = cellfun(@(v) typecast([size(v), reshape(double(v), 1, [])], "uint8"), varargin, UniformOutput=false);
md.update([uint8([]), bytes{:}]);
h = lower(string(reshape(dec2hex(typecast(md.digest(), "uint8"), 2).', 1, [])));
end

function c = pinned_commit(name)
% The commit of a dependency (p2p_pinned_commit_rev1): matlab_single_entry's
% own checked-out commit, the others from p2p/config/dependencies_p2p_rev1.csv
c = p2p_pinned_commit_rev1(name);
end

function [pl, pm] = seadlib_chunk(app, folder, bs, rx, used)
% ITMP2P_mechanism_rev4_embed_height reads its maps and writes ERROR_*.mat
% by relative path, so it runs in the location folder.
old = cd(folder);
restore = onCleanup(@() cd(old));
[pl, pm] = ITMP2P_mechanism_rev4_embed_height(app, bs, rx, used.reliability, used.confidence, ...
    used.FreqMHz, used.Tpol, 0);
clear restore
pl = seadlib_error_level_rev1(pl, double(pm));
bad = any(pl >= 9999, 2);
if any(bad)
    error("p2p:ItmEngine", "SEADLib failed on %d of %d paths (9999 dB).", nnz(bad), numel(bad));
end
end

function check_loss(label, pathloss, prop_mode, bs, rx, used, num_bs)
% Stop on a path loss that has the wrong size, is not finite, failed, or is too far below free space
K = numel(used.reliability);
if ~isequal(size(pathloss), [num_bs K]) || size(prop_mode, 1) ~= num_bs
    error("p2p:ItmEngine", "%s: path loss is %s, expected %d by %d.", label, mat2str(size(pathloss)), num_bs, K);
end
if any(~isfinite(pathloss(:)))
    error("p2p:ItmEngine", "%s: non-finite path loss.", label);
end
% Never accept the error level or an error mode, from either engine. A real
% loss can pass 1000 dB behind steep terrain (2026-12-23: 9999)
bad = any(pathloss >= 9999, 2) | ismember(prop_mode(:, 1), [999 333]);
if any(bad)
    error("p2p:ItmEngine", "%s: %d paths returned 9999 dB or more, or mode 999/333.", label, nnz(bad));
end
% Free-space loss on the slant range; ITM can be up to 6 dB below it (two-ray)
d_km = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
fspl = fspl_db(d_km, bs(:, 3) - rx(3), used.FreqMHz);
low = pathloss < fspl - 6;
if any(low(:))
    error("p2p:ItmEngine", "%s: %d path loss values are more than 6 dB below free space.", label, nnz(any(low, 2)));
end
end

function L = fspl_db(d_km, dh_m, FreqMHz)
% Free-space loss on the slant range (ground distance and height
% difference), at least 1 m: 20 log10(km) + 20 log10(MHz) + 32.45 dB
slant_km = max(hypot(d_km, dh_m/1000), 1e-3);
% EQ: free-space loss (dB) = 20*log10(slant_km) + 20*log10(FreqMHz) + 32.45
L = 20*log10(slant_km) + 20*log10(FreqMHz) + 32.45;
end

function tf = own_heights(label, header, row)
% true when tx_source is a list of transmitters with their own heights
col = find(matches(header, "tx_source"));
if numel(col) > 1
    error("p2p:Part1Inputs", "%s: cell_sim_data has %d tx_source columns.", label, numel(col));
end
v = "";
if isscalar(col) && ~isempty(row{col}) && all(~ismissing(string(row{col})))
    v = string(row{col});
end
own = ["base_stations", "ue_grid", "ue_per_sector"];
if ~isscalar(v) || ~ismember(v, ["", "grid", own])
    error("p2p:Part1Inputs", "%s: tx_source must be grid, %s, not ""%s"".", label, strjoin(own, ", "), strjoin(v, " "));
end
tf = ismember(v, own);
end

function code = tower_area_code(label, bs, used, tf_own_heights)
% For tf_clutter 3: column 9 of the tower list, checked. A single-entry grid
% has no column 9, and its one height gives the area type. Empty otherwise
code = [];
if used.tf_clutter ~= 3
    return
end
if ~tf_own_heights && size(bs, 2) < 9
    area = find([20 25 35] == used.tx_height_m);   % urban, suburban, rural
    if isempty(area)
        error("p2p:Part1Inputs", "%s: with tf_clutter 3, a grid needs a tx_height_m of 20 (urban), 25 (suburban), or 35 (rural), not %g.", label, used.tx_height_m);
    end
    code = repmat(area, size(bs, 1), 1);
    return
end
if size(bs, 2) < 9
    error("p2p:Part1Inputs", "%s: tf_clutter 3 needs the area code in column 9 of sim_array_list_bs.", label);
end
code = double(bs(:, 9));
bad = ~ismember(code, [1 2 3]);
if any(bad)
    error("p2p:Part1Inputs", "%s: %d towers have an area code that isn't 1 (urban), 2 (suburban), or 3 (rural).", label, nnz(bad));
end
end

function clutter_loss = clutter(bs, rx, used, num_bs, area_code)
% P.2108 clutter loss (dB), paths by reliabilities. 0 dB where the method does not apply
K = numel(used.reliability);
clutter_loss = zeros(num_bs, K);
if used.tf_clutter == 0             % 2026-12-19: P.2108 clutter for tf_clutter == 1
    return
end
d_km = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
in_range = d_km >= 0.25;      % P.2108 sec. 3.2 holds from 0.25 km; closer paths get 0 dB
if used.tf_clutter == 3
    in_range = in_range & area_code ~= 3;          % rural towers are above the clutter: 0 dB (rev14)
end
if any(in_range)                    % none when every tower is rural or close: p2108 takes no empty list
    % ASSUMPTION: the P.2108 location percentage is the reliability of the run (percent). The clutter is
    % added once, for the base station end
    clutter_loss(in_range, :) = p2108_terrestrial_rev1(used.FreqMHz/1000, d_km(in_range), used.reliability);   % column x row: N by K
end
end

% ------------------------------------------------------------------------
function s = rev_folder_inputs(rev_folder)
% The Rev folder's run values, the fallback for blank cells
s = struct();
for n = ["reliability", "confidence", "FreqMHz", "Tpol", "grid_spacing", "mitigation_dB", ...
        "tx_height_m", "bs_eirp_reductions", "sim_scale_factor", "tf_clutter", "max_itm_dist_km"]
    f = fullfile(rev_folder, n + ".mat");
    if isfile(f)
        s.(n) = load_bounded(f, n);
    end
end
end

function name = engine_name(tf_itm_dll)
% Name of the ITM code that tf_itm_dll selects
if tf_itm_dll == 1
    name = "SEADLib";
else
    name = "matlab_itm";
end
end

function r = load_record(file)
% The location's inputs record, or [] if it's missing or won't load. A
% record that won't load is corrupt: it's deleted and the location is
% recomputed instead of failing on every run (RT-11).
r = [];
if ~isfile(file)
    return
end
for attempt = 1:3
    try
        r = load(file, "part1_inputs").part1_inputs;
        return
    catch
        if attempt == 3
            delete_if(file);
            return
        end
        pause(0.2)
    end
end
end

function v = load_bounded(file, var)
% Load one variable, with up to 10 tries, because another server can hold the file
for attempt = 1:10
    try
        v = load(file, var).(var);
        return
    catch err
        if attempt == 10
            error("p2p:Part1Load", "Can't load %s from %s: %s", var, file, err.message);
        end
        pause(0.5)
    end
end
end

function save_atomic(file, var, value, digest)
% Write to a temporary file in the same folder, then rename into place.
% With digest, the file also holds part1_digest (final per-point files).
[folder, name] = fileparts(file);
S.(var) = value;
if nargin == 4
    S.part1_digest = digest;
end
for attempt = 1:10
    tmp = fullfile(folder, name + ".part_" + string(java.util.UUID.randomUUID()) + ".mat");
    try
        save(tmp, "-struct", "S");
        java.nio.file.Files.move(java.io.File(char(tmp)).toPath(), java.io.File(char(file)).toPath(), ...
            [java.nio.file.StandardCopyOption.REPLACE_EXISTING, java.nio.file.StandardCopyOption.ATOMIC_MOVE]);
        return
    catch err
        delete_if(tmp);
        if attempt == 10
            error("p2p:Part1Load", "Can't save %s: %s", file, err.message);
        end
        pause(0.5)
    end
end
end

function reset_part2_status(folder, label, sim_number)
% RT-07: part 1 is recomputing this location, so part 2's results for it
% are out of date. Delete part 2's marker (<label>_ITM_<sim>_contour_pop_status.mat)
% and set the location's entry in the Rev folder's status cell to 0, under
% part 2's checkout file (checkout_cell_status_rev1's protocol), with a
% bounded wait instead of an endless one.
delete_if(fullfile(folder, label + "_ITM_" + sim_number + "_contour_pop_status.mat"));
% Part 2 rev16's outputs too: the scrap step reads cell_bound without a
% marker, so an old one must not outlive the path loss it came from (P2-01)
delete_if(fullfile(folder, "cell_bound_ITM_" + sim_number + "_" + label + ".mat"));
delete_if(fullfile(folder, label + "_ITM_" + sim_number + "_zones.mat"));
rev_folder = fileparts(folder);
status_file = fullfile(rev_folder, "cell_ITM_" + sim_number + "_contour_pop_status.mat");
if ~isfile(status_file)
    return
end
checkout = fullfile(rev_folder, "TF_checkout_ITM_" + sim_number + "_contour_pop_status.mat");
% Take the checkout with an exclusive create (java.nio.file.Files.createFile
% fails if the file exists), so two part 1 servers can't both hold it;
% part 2's checkout_cell_status_rev1 still checks then saves (RT-14).
target = java.io.File(char(checkout)).toPath();
for attempt = 1:600                                % up to about 2 minutes
    try
        java.nio.file.Files.createFile(target, javaArray("java.nio.file.attribute.FileAttribute", 0));
        break
    catch
        if attempt == 600
            error("p2p:Part1Load", "Part 2's checkout file %s didn't clear in 2 minutes.", checkout);
        end
        pause(0.2)
    end
end
release = onCleanup(@() delete_if(checkout));
cell_status = load_bounded(status_file, "cell_status");
hit = strcmp(cell_status(:, 1), label);
if any(hit) && ~isequal(cell_status(hit, 2), num2cell(zeros(nnz(hit), 1)))
    cell_status(hit, 2) = {0};
    save_atomic(status_file, "cell_status", cell_status);
end
end

function delete_if(file)
% Delete the file when it exists
if isfile(file)
    delete(file);
end
end

function delete_pattern(folder, pattern)
% Delete the files in the folder that match the pattern
delete_files(dir(fullfile(folder, pattern)));
end

function delete_files(d)
% One delete call for the whole list
if ~isempty(d)
    f = fullfile({d.folder}, {d.name});
    delete(f{:});
end
end

function delete_cache(folder)
% The location's path loss cache (pathloss_<hash> folders)
d = dir(fullfile(folder, "pathloss_*"));
d = d([d.isdir]);
for k = 1:numel(d)           % a few folders; rmdir takes one at a time
    rmdir(fullfile(d(k).folder, d(k).name), "s");
end
end

function delete_extra_points(folder, label, sim_number, num_rx)
% Files of receive points above the current count, so part 2 can't read
% them: one dir call, the point number read from every name at once
d = dir(fullfile(folder, "*_" + sim_number + "_" + label + ".mat"));
tok = regexp(string({d.name}), "^(?:ITM_pathloss|ITM_prop_mode|P2108_clutter_loss)_(\d+)_" + ...
    sim_number + "_" + regexptranslate("escape", label) + "\.mat$", "tokens", "once");
pt = NaN(size(d));
hit = ~cellfun(@isempty, tok);
pt(hit) = str2double([tok{hit}]);
delete_files(d(pt > num_rx));
end
