function result = part0_sim_points_rev15(app, rev_folder, cell_sim_data, towers, opts)
%PART0_SIM_POINTS_REV15 Part 0 for every case in cell_sim_data, single entry or aggregate.
%   result = PART0_SIM_POINTS_REV15(app, rev_folder, cell_sim_data, towers)
%   runs Part 0 for each row of cell_sim_data (each site with run = yes)
%   and returns a table,
%   one row per case: data_label1, site_label, status ("computed",
%   "skipped", or "failed"), n_tx (transmitters in range), n_points
%   (antennas), dpa_threshold, and message.
%
%   tx_source, a cell_sim_data column, picks the mode
%     base_stations   part0_base_stations_rev3: towers in range, pointing,
%                     the transmitter list, and the fixed gains
%     grid            part0_grid_site_rev1: single entry, a grid of possible
%                     transmitters. Also the mode when there is no tx_source
%                     column or it's blank. It needs array_dist_pl with
%                     sizing_mode 0
%     ue_grid         the same function, with a grid of handsets around the
%                     site in place of towers (part0_ue_grid_rev1). The grid
%                     is made on every call, a few seconds for 51,000
%                     handsets, so that a finished site is skipped only when
%                     its points are the same. It needs the terrain tiles
%                     and the US boundary file
%     ue_per_sector   not supported yet: how far a handset is from its tower
%                     isn't decided
%   A mode that isn't supported stops the call before any site is touched.
%   Each mode writes the files of part0_site_files_rev1. A site is computed
%   again when its row, its column names, the code of its mode, or its other
%   inputs change. Towers: the table and the tower pattern count. New terrain
%   tiles count for handsets and for a row with a land_rule. For a grid with a
%   point_filter_fn that reads terrain, use tf_recalc 1.
%
%   Restarts and several servers
%     - Sites run in an order unique to this process
%       (process_rand_stream_rev1), so servers started together don't walk
%       them in step.
%     - A finished site whose saved row (tower file hash included) and
%       Part 0 revision match is skipped (part0_is_current_rev1). Its
%       marker is never deleted, so a server in Part 1 can keep working.
%     - A site that isn't current is computed under a claim file,
%       <label>_part0_claim.txt, made with an exclusive create. A server
%       that finds a claim does its other sites first. Then it waits for the
%       site to become current, up to claim_wait_s, and then stops for that site. A claim older than
%       claim_stale_s was left by a stopped run, and the server takes the
%       site over. Two servers that compute one site write the same values,
%       each file in one step, so neither breaks the other.
%     - A site that fails gets <label>_part0_error.mat (part0_error:
%       identifier and message) and no marker. The other sites still run,
%       and the call ends with agg:Part0Failed, which names each one. The
%       first site's own error is its cause.
%
%   Name-value options
%     claim_wait_s    longest wait for another server's site (default 1200).
%                     Keep it above claim_stale_s, or a stopped server on
%                     another computer fails the run instead of being taken over
%     claim_stale_s   age at which a claim counts as left over (default 900)
%     tf_recalc       (tf_recalculate in the runner) 1 recomputes every site (default 0). Use it only when
%                     no other server is working in the Rev folder
%     elevation_fn    for tests: passed to part0_ue_grid_rev1 and part0_land_filter_rev1
%   For grid only
%     array_dist_pl     the Rev folder's area-mode table (default [])
%     rev_inputs        struct with the Rev folder's run inputs, for blank
%                       cells (default none)
%     point_filter_fn   part0_grid_site_rev1's filter of the grid points
%     point_filter_sha  required with point_filter_fn: a text that changes when
%                       the filter changes, such as a hash of its code
%     tf_plot           1 saves the figures (default 0)
%     tf_server_status  passed to server_status_rev3 after each site
%                       (default 0)
%
%   towers is the table from read_base_stations_rev1. Only base_stations reads it, so it can be table().
%
%   Errors: agg:Part0NotSupported, agg:Part0 (bad inputs), agg:Part0Failed.
%
%   Library: part0_is_current_rev1, part0_base_stations_rev3,
%   part0_grid_site_rev1, part0_ue_grid_rev1, p2p_waitbar_rev1, and
%   process_rand_stream_rev1. Built-ins: randperm,
%   java.nio.file.Files.createFile. checkout_cell_status_rev1 considered:
%   it waits forever on a lock left by a stopped server, so not used.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string {mustBeFolder}
    cell_sim_data cell
    towers table = table()
    opts.claim_wait_s (1, 1) double {mustBeNonnegative} = 1200
    opts.claim_stale_s (1, 1) double {mustBePositive} = 900
    opts.tf_recalc (1, 1) double {mustBeMember(opts.tf_recalc, [0 1])} = 0
    opts.elevation_fn function_handle {mustBeScalarOrEmpty} = function_handle.empty
    opts.array_dist_pl double = []
    opts.rev_inputs (1, 1) struct = struct()
    opts.point_filter_fn function_handle {mustBeScalarOrEmpty} = function_handle.empty
    opts.point_filter_sha (1, 1) string = ""
    opts.tf_plot (1, 1) double {mustBeMember(opts.tf_plot, [0 1])} = 0
    opts.tf_server_status = 0
end
rev_folder = strip(rev_folder, "right", filesep);
[~, leaf] = fileparts(rev_folder);
if isempty(regexp(leaf, "^Rev(0|[1-9]\d*)$", "once"))
    error("agg:Part0", "rev_folder must end in Rev<number> with no leading zero, not ""%s"".", leaf);
end
[~, a] = fileattrib(rev_folder);
rev_folder = string(a.Name);                       % the full path: Java doesn't know "~"
if size(cell_sim_data, 1) < 2 || ~strcmp(cell_sim_data{1, 1}, 'data_label1')
    error("agg:Part0", "cell_sim_data needs a header row starting with data_label1 and at least one site.");
end
cell_sim_data = drop_mitigation_column_rev1(app, cell_sim_data);
header = string(cell_sim_data(1, :));
labels = string(cell_sim_data(2:end, 1));
n = numel(labels);
if numel(unique(lower(labels))) < n
    error("agg:Part0", "cell_sim_data lists a site more than once.");
end
column = @(name) cell_sim_data(2:end, header == name);
for label = labels.'
    part0_site_folder_rev1(rev_folder, label);      % every label and link, before any site is touched
end

% The mode, before any site is touched
mode = repmat("grid", n, 1);                       % no tx_source column: single entry's grid
if any(header == "tx_source")
    x = column("tx_source");
    blank = cellfun(@(v) isempty(v) || (isscalar(v) && any(ismissing(v))), x);   % [], NaN, and missing too, as in Part 1
    x(blank) = {'grid'};
    mode = strip(string(x));
    mode(mode == "") = "grid";
end
if any(mode == "ue_per_sector")
    error("agg:Part0NotSupported", "tx_source ue_per_sector isn't supported yet: how far a handset is from its tower isn't decided. Use base_stations or ue_grid.");
elseif ~all(ismember(mode, ["grid", "base_stations", "ue_grid"]))
    error("agg:Part0NotSupported", "tx_source %s isn't a mode of Part 0.", strjoin(setdiff(mode, ["grid", "base_stations", "ue_grid"]), ", "));
end
for k = find(mode ~= "grid").'                      % single entry's options do nothing in the other modes
    for name = ["sector_start_deg", "sector_width_deg", "limit_rule", "rx_loss_dB", "land_rule", "land_min_elev_m"]
        if ~isempty(cell_option_rev1(app, header, cell_sim_data(k + 1, :), name))
            error("agg:Part0NotSupported", "%s: %s is only for a single-entry grid, not tx_source %s.", labels(k), name, mode(k));
        end
    end
    named = cell_option_rev1(app, header, cell_sim_data(k + 1, :), "Antenna_Pattern_Str");       % [] when blank
    if isequal(named, "sector_sweep") || isequal(named, "tabulated")
        error("agg:Part0NotSupported", "%s: this antenna pattern is only for a single-entry grid, not tx_source %s.", labels(k), mode(k));
    end
end
if ~isempty(opts.point_filter_fn)                  % two filters could each drop points for a reason the other can't see
    for k = find(mode == "grid").'
        if ~isempty(cell_option_rev1(app, header, cell_sim_data(k + 1, :), "land_rule"))
            error("agg:Part0NotSupported", "%s: this run already has its own point filter, so land_rule must be blank. Use that filter's own setting for land.", labels(k));
        end
    end
end
if any(mode == "grid") && height(towers) > 0        % an aggregate row whose tx_source was left out, for example
    error("agg:Part0", "%s has no tx_source, or tx_source is grid, but this call has a tower table. The grid doesn't use towers.", ...
        strjoin(labels(mode == "grid"), ", "));
end
if ~isempty(opts.point_filter_fn) && opts.point_filter_sha == ""
    error("agg:Part0", "point_filter_fn needs point_filter_sha, a text that changes whenever the filter does.");
end
norm_aas = [];
tower_sha = "";
if any(mode ~= "grid")
    norm_aas = load(fullfile(rev_folder, "norm_aas_zero_elevation_data.mat"), "norm_aas_zero_elevation_data").norm_aas_zero_elevation_data;
end
if any(mode == "base_stations")
    % The table itself, not only its file: a corrected reader gives other towers from the same file
    tower_sha = string(stable_hash_rev1({table2struct(towers, ToScalar=true), norm_aas}));
end

site_label = labels;
if any(header == "site_label")
    site_label = string(column("site_label"));
end
result = table(labels, site_label, strings(n, 1), NaN(n, 1), NaN(n, 1), NaN(n, 1), strings(n, 1), ...
    VariableNames=["data_label1", "site_label", "status", "n_tx", "n_points", "dpa_threshold", "message"]);
bar = p2p_waitbar_rev1("start", "Part 0", n, 0);
close_bar = onCleanup(@() p2p_waitbar_rev1("close", bar));      % also on an error or Ctrl+C
first_error = MException.empty;
todo = randperm(process_rand_stream_rev1(), n);
seen = false(1, n);
while ~isempty(todo)
    k = todo(1);
    todo(1) = [];
    label = labels(k);
    row = cell_sim_data(k + 1, :);
    folder = fullfile(rev_folder, label);
    error_file = fullfile(folder, label + "_part0_error.mat");
    try
        if ~isfolder(folder)
            [ok, msg] = mkdir(folder);
            if ~ok && ~isfolder(folder)            % another server may have made it first
                error("agg:Part0", "Can't make %s: %s", folder, msg);
            end
        end
        % What sets this site's results besides its row
        job = struct(mode=mode(k), code_sha=part0_code_sha256_rev1(mode(k)), inputs_sha="", part0_rev="part0_base_stations_rev3");
        tx = towers;
        ue_grid = struct([]);
        if mode(k) == "grid"
            job.part0_rev = "part0_grid_site_rev1";
            job.inputs_sha = string(stable_hash_rev1({opts.array_dist_pl, opts.rev_inputs, char(opts.point_filter_sha)}));
            compute = @() part0_grid_site_rev1(app, rev_folder, cell_sim_data([1, k + 1], :), label, opts.array_dist_pl, opts.rev_inputs, ...
                part0_rev=char(job.part0_rev), code_sha=job.code_sha, inputs_sha=job.inputs_sha, ...
                tf_plot=opts.tf_plot, point_filter_fn=opts.point_filter_fn, elevation_fn=opts.elevation_fn);
        elseif mode(k) == "ue_grid"
            value = @(name) row{header == name};
            [tx, ue_grid] = part0_ue_grid_rev1(app, value("base_protection_pts"), value("ue_grid_km"), value("sim_radius_km"), ...
                value("ue_height_m"), elevation_fn=opts.elevation_fn);
            job.inputs_sha = string(ue_grid.sha256);
        else
            job.inputs_sha = tower_sha;
        end
        if mode(k) ~= "grid"
            compute = @() part0_base_stations_rev3(app, rev_folder, cell_sim_data, label, tx, norm_aas, ue_grid, inputs_sha=job.inputs_sha);
        end
        result.status(k) = run_site(app, rev_folder, label, row, header, compute, job, opts, seen(k));
        if result.status(k) == "busy"              % another server has it: do the other sites first, then wait
            seen(k) = true;
            todo(end + 1) = k; %#ok<AGROW> once for each site
            continue
        end
        if isfile(error_file)
            delete(error_file);
        end
        bs = load(fullfile(folder, label + "_sim_array_list_bs.mat"), "sim_array_list_bs").sim_array_list_bs;
        pts = load(fullfile(folder, label + "_base_protection_pts.mat"), "base_protection_pts").base_protection_pts;
        result.n_tx(k) = size(bs, 1);
        result.n_points(k) = size(pts, 1);
        result.dpa_threshold(k) = load(fullfile(folder, label + "_dpa_threshold.mat"), "dpa_threshold").dpa_threshold;
    catch e
        result.status(k) = "failed";
        result.message(k) = e.identifier + ": " + e.message;
        if isempty(first_error)
            first_error = e;
        end
        if isfolder(folder)
            try
                save_atomic_rev1(error_file, struct(part0_error=struct(identifier=e.identifier, message=e.message)));
            catch e2                               % the folder can't be written: the other sites still run
                result.message(k) = result.message(k) + " (Its error file can't be saved either: " + e2.message + ")";
            end
        end
    end
    p2p_waitbar_rev1("tick", bar, nnz(result.status == "failed"));
    server_status_rev3(app, opts.tf_server_status)
end
clear close_bar
failed = result.status == "failed";
if any(failed)
    all_failed = MException("agg:Part0Failed", "Part 0 failed for %d of %d case(s):\n%s", nnz(failed), n, ...
        strjoin("  " + result.data_label1(failed) + ": " + result.message(failed), newline));
    throw(addCause(all_failed, first_error));
end
end

% ------------------------------------------------------------------------
function status = run_site(app, rev_folder, label, row, header, compute, job, opts, tf_wait)
% One site: skip it when current, else compute it under a claim. "busy" when
% another server has it and tf_wait is false
is_current = @() part0_is_current_rev1(app, rev_folder, label, row, job.part0_rev, job.code_sha, job.inputs_sha, job.mode, header) ...
    && part0_land_is_current_rev1(app, rev_folder, label, header, row, opts.elevation_fn);
if opts.tf_recalc == 0 && is_current()
    status = "skipped";
    % A copy of a Rev folder can lose its file dates. Part 1 wants the
    % marker no older than _sim_inputs.mat, so write it again
    file = @(name) fullfile(rev_folder, label, label + "_" + name + ".mat");
    [~, leaf] = fileparts(rev_folder);
    marker = file("file_" + extractAfter(leaf, "Rev") + "_grid_points_status");
    if dir(marker).datenum < dir(file("sim_inputs")).datenum
        save_atomic_rev1(marker, struct(comp_list=NaN));
    end
    return
end
claim = fullfile(rev_folder, label, label + "_part0_claim.txt");
t0 = tic;
while ~claim_take_rev1(claim)
    % Another server has the site. It finishes, or its claim goes stale
    if opts.tf_recalc == 0 && is_current()
        status = "skipped";
        return
    end
    if claim_is_dead_rev1(claim) || claim_age_s(claim) >= opts.claim_stale_s
        delete_if(claim);                          % left by a stopped run: take the site over
        continue
    elseif ~tf_wait
        status = "busy";
        return
    elseif toc(t0) >= opts.claim_wait_s
        error("agg:Part0", "%s is claimed by another server and wasn't finished after %g s. If that run was stopped, delete %s and run again.", label, opts.claim_wait_s, claim);
    end
    pause(0.5);
end
release = onCleanup(@() delete_if(claim));
if opts.tf_recalc == 0 && is_current()
    status = "skipped";                            % finished between the first look and the claim
    return
end
compute();
status = "computed";
end

function age_s = claim_age_s(claim)
% Seconds since the claim was made. A claim that just went away counts as new
d = dir(claim);
age_s = 0;
if ~isempty(d)
    age_s = seconds(datetime("now") - datetime(d(1).datenum, ConvertFrom="datenum"));
end
end

function delete_if(file)
if isfile(file)
    delete(file);
end
end
