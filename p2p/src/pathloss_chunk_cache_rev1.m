function [result, info] = pathloss_chunk_cache_rev1(app, tx, rx, sig, cache_dir, opts)
%PATHLOSS_CHUNK_CACHE_REV1 Path loss computed once per path, kept in write-once chunk files.
%   [result, info] = PATHLOSS_CHUNK_CACHE_REV1(app, tx, rx, sig, cache_dir)
%   returns the path loss from each row of tx ([lat_deg lon_deg height_m])
%   to the receive point rx (one point, repeated on every row). Paths
%   already in the cache are read; only the others are computed. The unique
%   paths are split into 24 to 64 chunks as part 1 rev14 does (ceil(n/1000)
%   clamped to 24 to 64, never more than n; floor(n/num_chunks) paths each,
%   the last chunk takes the rest); chunks with missing paths are worked in
%   random order (parfor with parallel), and each is saved once, as its own
%   file, by the worker that computes it. Nothing is rewritten, so the
%   data written over a run is about the size of the new results, and the
%   number of saves matches rev16's chunks (Nick, 2026-12-19).
%
%   Same interface as pathloss_cache_rev1 (matlab_retuning_linkbudget), with
%   this storage instead of one cache file rewritten after every chunk:
%     <cache_dir>/pathloss_<hash>[_<cache_name>]/chunk_<keyhash>.mat
%   where <hash> is the first 12 hex digits of SHA-256 over the settings
%   (jsonencode(sig)) and the receive point, and <keyhash> the same over the
%   chunk's path keys. Each chunk file holds:
%     key        n by 3 double, the transmitter [lat lon height], exact
%     loss_db    n by K double, one column per value of sig.reliability
%     mode_code  n by 1 uint16 (999 and 333 fit, so the caller's checks
%                still see them)
%     sig_json, rx
%   Full precision: keys and losses are stored as doubles, and results from
%   the cache are bit for bit the computed values. Takeoff angles aren't
%   kept.
%
%   result  struct: loss_db (N by K), mode_code (N by 1 double),
%           from_cache (N by 1 logical), one row per row of tx. NaN rows
%           when info.stopped is true.
%   info    n_rows, n_unique, n_cached, n_computed, n_files_written,
%           n_files_read, n_files_deleted (corrupt), cache_folder,
%           chunk_order (the chunks this call worked, in order), stopped
%
%   Name-value options:
%     compute_fn  [loss_db, elev_deg, mode_code] = fn(tx, rx); required.
%                 Modes must be whole numbers from 0 to 65,535 (RT-05).
%     parallel    true: chunks run with parfor on the current pool
%     cache_name  added to the folder name (for example rx_1)
%     stop_fn     handle checked before each chunk; once it returns true
%                 (another server finished this receive point), the
%                 remaining chunks are skipped and info.stopped is true
%                 (rev14's tf_stop_subchunk). Empty: never stop.
%     progress_label  not "": show a "Single-Folder ITM" waitbar with this
%                 label, ticked after each chunk (p2p_waitbar_rev1)
%
%   Putting the chunks together (PLAN_part1_rev17.md, milestone 2):
%     1. Load this call's chunk files by name (24 to 64 loads).
%     2. Only for paths still missing, scan the folder's other chunk files
%        (left by part 0 runs with other points).
%     3. Compute the chunks with missing paths, in an order unique to this
%        process (process_rand_stream_rev1, RT-03), each saved once.
%     4. Fill each path from the chunk files by key, and compute any path
%        still missing as one more file.
%
%   Several servers: chunks split all the unique paths, so every server
%   builds the same chunks and file names, even one that starts while
%   another is mid-run. Each worker skips a chunk whose file exists
%   (rev14's precheck). save_chunk_once_rev1 writes a temporary
%   .tmp_<uuid>_<name>.tmp, which chunk_*.mat can't match (RT-01), and
%   links it into place without replacing (RT-04), so a reader never sees
%   a half-written chunk and the first copy is kept. A file that goes away
%   between dir and load is absent.
%
%   Corrupt files: a chunk that won't load, or loads without its fields,
%   is deleted and its paths recomputed (Nick, 2026-12-19; RT-02), as
%   persistent_var_exist_with_corruption does. A chunk file whose settings
%   don't match its folder stops the run (p2p:ChunkCache).
%
%   Built-ins: unique (rows), ismember (rows), jsonencode,
%   java.security.MessageDigest, randperm (process_rand_stream_rev1),
%   parfor; saves through save_chunk_once_rev1.

arguments
    app
    tx (:, 3) double {mustBeFinite}
    rx (:, 3) double {mustBeFinite}
    sig (1, 1) struct
    cache_dir (1, 1) string
    opts.compute_fn (1, 1) function_handle
    opts.parallel (1, 1) logical = false
    opts.cache_name (1, 1) string = ""
    opts.stop_fn = []
    opts.progress_label (1, 1) string = ""
end
n_rows = size(tx, 1);
if size(rx, 1) ~= n_rows
    error("p2p:ChunkCache", "tx and rx must have the same number of rows.");
end
if ~isempty(opts.stop_fn) && ~isa(opts.stop_fn, "function_handle")
    error("p2p:ChunkCache", "stop_fn must be a function handle or empty.");
end
n_rel = 1;
if isfield(sig, "reliability")
    n_rel = numel(sig.reliability);
end
if n_rows == 0
    result = struct(loss_db=zeros(0, n_rel), mode_code=zeros(0, 1), from_cache=false(0, 1));
    info = struct(n_rows=0, n_unique=0, n_cached=0, n_computed=0, n_files_written=0, n_files_read=0, ...
        n_files_deleted=0, cache_folder="", chunk_order=zeros(1, 0), stopped=false);
    return
end
if any(rx ~= rx(1, :), "all")
    error("p2p:ChunkCache", "Every row of rx must be the same receive point (one cache per receive point).");
end
rx = rx(1, :);
sig_json = string(jsonencode(sig));
p2p_trace_rev1(app, "chunk cache: " + n_rows + " rows");
% CACHE: the folder name holds a hash of the settings (sig) and the receive point. Other settings
% make another folder. Delete the pathloss_ folders to compute every path again
folder = fullfile(cache_dir, "pathloss_" + extractBefore(sha256_hex(sig_json, rx), 13));
if opts.cache_name ~= ""
    folder = folder + "_" + opts.cache_name;
end
if ~isfolder(folder)
    mkdir(folder);
end

% Chunks over ALL the unique paths (rev14 splits the whole point set), so
% every server builds the same chunks and file names, whenever it starts
[ukeys, first, row_to_u] = unique(tx, "rows", "stable");
nu = numel(first);
chunk_idx = chunk_ranges(nu);
p2p_trace_rev1(app, numel(chunk_idx) + " chunks for " + nu + " unique paths");
files = cellfun(@(r) fullfile(folder, "chunk_" + extractBefore(sha256_hex("chunk", ukeys(r, :)), 13) + ".mat"), ...
    chunk_idx, UniformOutput=false);
u_loss = NaN(nu, n_rel);
u_mode = NaN(nu, 1);
have = false(nu, 1);
n_read = 0;
n_deleted = 0;

% 1. This partition's chunk files, by name (24 to 64 loads)
for k = 1:numel(files)
    [S, gone] = read_chunk(files{k}, sig_json, rx, n_rel);
    n_deleted = n_deleted + gone;
    if ~isempty(S)
        n_read = n_read + 1;
        [u_loss, u_mode, have] = fill_rows(u_loss, u_mode, have, ukeys, chunk_idx{k}, S);
    end
end
% 2. Other chunk files (left by part 0 runs with other points), only for
% paths still missing
if ~all(have)
    d = dir(fullfile(folder, "chunk_*.mat"));
    [~, mine] = fileparts(string(files));
    d = d(~ismember(erase(string({d.name}), ".mat"), mine));
    for k = 1:numel(d)
        [S, gone] = read_chunk(fullfile(d(k).folder, d(k).name), sig_json, rx, n_rel);
        n_deleted = n_deleted + gone;
        if isempty(S)
            continue
        end
        n_read = n_read + 1;
        [u_loss, u_mode, have] = fill_rows(u_loss, u_mode, have, ukeys, find(~have), S);
        if all(have)
            break
        end
    end
end
from_cache = have;
n_cached = nnz(have);
todo = find(~have);
p2p_trace_rev1(app, n_cached + " paths in the cache, " + numel(todo) + " to compute");
lb_log(app, sprintf("Chunk cache: %d rows, %d unique paths, %d in cache, %d to compute (%s)", ...
    n_rows, nu, n_cached, numel(todo), folder));

% 3. Compute the missing paths, chunk by chunk, in an order unique to this
% process (RT-03), each chunk saved once by whoever computes it. Each
% chunk computes only its paths that weren't on disk; a chunk with none
% writes no file. stop_fn (rev14's tf_stop_subchunk) is checked before
% every chunk: once it's true (another server finished this receive
% point), the remaining chunks are skipped.
n_written = 0;
order = zeros(1, 0);
stopped = false;
fn = opts.compute_fn;
stop_fn = opts.stop_fn;
if ~isempty(todo)
    % Missing rows grouped by chunk, all at once: chunks are contiguous, so
    % the missing rows in order split by their per-chunk counts
    chunk_of = repelem((1:numel(chunk_idx)).', cellfun(@numel, chunk_idx));
    counts = accumarray(chunk_of(~have), 1, [numel(chunk_idx) 1]);
    need = mat2cell(find(~have), counts);
    work = find(counts > 0);
    % RANDOM: the order of the chunks only. It does not change a result
    order = reshape(work(randperm(process_rand_stream_rev1(), numel(work))), 1, []);
    wrote = false(numel(order), 1);
    skip = false(numel(order), 1);
    p2p_trace_rev1(app, numel(order) + " chunks to compute, parallel " + opts.parallel);
    bar = [];
    if opts.progress_label ~= ""
        bar = p2p_waitbar_rev1("start", "Single-Folder ITM", numel(chunk_idx), numel(chunk_idx) - numel(order), ...
            "unit", "chunks", "detail", opts.progress_label, "slot", 2);
    end
    close_bar = onCleanup(@() p2p_waitbar_rev1("close", bar));
    if opts.parallel
        q = parallel.pool.DataQueue;                       % workers report each chunk to the client
        afterEach(q, @(~) p2p_waitbar_rev1("tick", bar, 0));
        parfor c = 1:numel(order)
            k = order(c);
            [wrote(c), skip(c)] = compute_chunk(fn, stop_fn, files{k}, ukeys(need{k}, :), rx, n_rel, sig_json); %#ok<PFBNS> small cells
            send(q, c);
        end
    else
        for c = 1:numel(order)
            k = order(c);
            [wrote(c), skip(c)] = compute_chunk(fn, stop_fn, files{k}, ukeys(need{k}, :), rx, n_rel, sig_json);
            p2p_waitbar_rev1("tick", bar, 0);
        end
    end
    clear close_bar
    n_written = nnz(wrote);
    p2p_trace_rev1(app, n_written + " chunks written");
    stopped = any(skip);
    if ~stopped
        % Assemble from the chunk files, this server's or another's, by key
        % (another server's file may hold a different subset of a chunk)
        for k = order
            [S, gone] = read_chunk(files{k}, sig_json, rx, n_rel);
            n_deleted = n_deleted + gone;
            if ~isempty(S)
                [u_loss, u_mode, have] = fill_rows(u_loss, u_mode, have, ukeys, need{k}, S);
            end
        end
        % Paths still missing (a short or corrupt chunk from another
        % server): compute them now, saved as one more file
        miss = find(~have);
        if ~isempty(miss)
            lb_log(app, sprintf("Chunk cache: %d paths missing after assembly; computing them", numel(miss)));
            file = fullfile(folder, "chunk_" + extractBefore(sha256_hex("chunk", ukeys(miss, :)), 13) + ".mat");
            n_written = n_written + compute_chunk(fn, [], file, ukeys(miss, :), rx, n_rel, sig_json);
            [S, gone] = read_chunk(file, sig_json, rx, n_rel);
            n_deleted = n_deleted + gone;
            if isempty(S)
                error("p2p:ChunkCache", "Can't read back %s.", file);
            end
            [u_loss, u_mode, have] = fill_rows(u_loss, u_mode, have, ukeys, miss, S);
            if ~all(have)
                error("p2p:ChunkCache", "%d paths are still missing from %s.", nnz(~have), file);
            end
        end
    end
end
result = struct(loss_db=u_loss(row_to_u, :), mode_code=u_mode(row_to_u), from_cache=from_cache(row_to_u));
info = struct(n_rows=n_rows, n_unique=nu, n_cached=n_cached, n_computed=numel(todo), ...
    n_files_written=n_written, n_files_read=n_read, n_files_deleted=n_deleted, cache_folder=folder, ...
    chunk_order=order, stopped=stopped);
end

% -------------------------------------------------------------------------
function [u_loss, u_mode, have] = fill_rows(u_loss, u_mode, have, ukeys, rows, S)
% Fill the given unique-path rows from one chunk file, matched by key
rows = rows(:);
[ok, at] = ismember(ukeys(rows, :), S.key, "rows");
u_loss(rows(ok), :) = S.loss_db(at(ok), :);
u_mode(rows(ok)) = double(S.mode_code(at(ok)));
have(rows(ok)) = true;
end

function [wrote, stopped] = compute_chunk(fn, stop_fn, file, keys, rx, n_rel, sig_json)
% rev14's precheck: skip a chunk whose file exists, or every chunk once
% stop_fn says the point is finished; otherwise compute, check, save once
wrote = false;
stopped = false;
if isfile(file)
    return
end
if ~isempty(stop_fn) && feval(stop_fn)
    stopped = true;
    return
end
n = size(keys, 1);
[L, ~, M] = feval(fn, keys, repmat(rx, n, 1));
if n_rel == 1 && numel(L) == n
    L = L(:);
end
if ~isequal(size(L), [n n_rel]) || numel(M) ~= n
    error("p2p:ChunkCache", "The loss function returned %s loss and %d modes for %d paths and %d reliabilities.", ...
        mat2str(size(L)), numel(M), n, n_rel);
end
M = double(M(:));
if any(~isfinite(M) | M < 0 | M > 65535 | M ~= round(M))     % RT-05: uint16 would change these silently
    error("p2p:ChunkCache", "The loss function returned modes that aren't whole numbers from 0 to 65,535.");
end
S = struct(key=keys, loss_db=double(L), mode_code=uint16(M), sig_json=sig_json, rx=rx);
wrote = save_chunk_once_rev1(file, S, true);
end

function chunk_idx = chunk_ranges(n)
% rev14's chunks: ceil(n/1000) clamped to 24 to 64 (never more than n);
% floor(n/num_chunks) rows each, the last chunk takes the rest
num_chunks = min([max([ceil(n/1000) 24]) 64 n]);
chunk_size = floor(n/num_chunks);
sizes = [repmat(chunk_size, num_chunks - 1, 1); n - (num_chunks - 1)*chunk_size];
chunk_idx = mat2cell((1:n).', sizes);                  % one call, no per-chunk loop
covered = vertcat(chunk_idx{:});
if numel(covered) ~= n || any(diff(covered) ~= 1)
    error("p2p:ChunkCache", "Chunk indices don't cover 1 to %d once.", n);   % rev14 paused here
end
end

function [S, deleted] = read_chunk(file, sig_json, rx, n_rel)
% persistent_var_exist_with_corruption for chunk files, with a bound:
% a missing file (never written, or gone between dir and load) is absent;
% a file that won't load, or loads without its fields, is corrupt and is
% deleted (Nick, 2026-12-19) so its paths are recomputed. A chunk only
% appears once fully written (save_chunk_once_rev1 links a finished
% temporary file), so a corrupt file is a disk fault, not a write in
% progress. Settings that don't match the folder stop the run.
S = [];
deleted = false;
for attempt = 1:3
    if ~isfile(file)
        return
    end
    lastwarn("");
    try
        T = load(file);
    catch err
        if ~isfile(file)
            return
        end
        if is_corrupt_message(err.message) || attempt == 3
            deleted = delete_quietly(file);
            return
        end
        pause(0.2)
        continue
    end
    if is_corrupt_message(lastwarn()) || ~all(isfield(T, ["key" "loss_db" "mode_code" "sig_json" "rx"]))
        deleted = delete_quietly(file);
        return
    end
    if T.sig_json ~= sig_json || ~isequal(T.rx, rx) || size(T.loss_db, 2) ~= n_rel
        [~, name, ext] = fileparts(file);
        error("p2p:ChunkCache", "%s was made with other settings than its folder.", name + ext);
    end
    S = T;
    return
end
end

function tf = is_corrupt_message(msg)
% True when a load error or warning says that the file is damaged
tf = contains(string(msg), ["corrupt" "Cannot read file" "Unable to read" "Unexpected end-of-file" ...
    "not a binary MAT-file"], IgnoreCase=true);
end

function deleted = delete_quietly(file)
% Delete the file, and return true when it is gone
deleted = false;
try
    delete(file);
    deleted = ~isfile(file);
catch
end
end

function h = sha256_hex(text, values)
% SHA-256 of the text and then of the numbers, as hex
md = java.security.MessageDigest.getInstance("SHA-256");
md.update(unicode2native(char(text), "UTF-8"));
md.update(typecast(double(values(:)).', "uint8"));
h = lower(string(reshape(dec2hex(typecast(md.digest(), "uint8"), 2).', 1, [])));
end

function lb_log(app, msg)
% Show a message when an app is running
if ~isempty(app) && isobject(app) && exist("disp_progress", "file") == 2
    disp_progress(app, char(msg));
end
end
