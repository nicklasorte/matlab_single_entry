function result = run_2695mhz_ras_rev1(varargin)
%RUN_2695MHZ_RAS_REV1 Single entry zones around radio astronomy sites from an Excel workbook.
%   Download this one file, set the values under "Settings" below, and press
%   Run (or call run_2695mhz_ras_rev1 with name-value pairs that override
%   them). It asks one question for each simulated tower: does this tower
%   alone exceed the protection level at the telescope? It:
%     1. Checks MATLAB, the toolboxes, and the settings.
%     2. Downloads matlab_single_entry into the code folder and moves it to
%        pipeline_ref ("main" is the newest), then reports whether newer
%        code exists.
%     3. Downloads the other public repos at the commits the pipeline lists
%        and reports any that have newer commits.
%     4. Reads the input workbook and builds the Rev folder
%        (init_ras_rev_folder_rev1), or reuses a Rev folder built from the
%        same workbook, settings, and pipeline commit.
%     5. Writes a run record, then runs the grid, ITM path loss, and zones
%        (ras_run_parts_rev1).
%     6. Writes the results to results_folder (default <rev_folder>_results):
%        results_summary.csv    zone size and population per site, level,
%                               EIRP case, mitigation, and time percentage
%        places.csv             allowed power at each place in the workbook
%        <site>_allowed_power.csv   allowed power at every grid point
%        kml/                   convex zones for Google Earth
%        maps/                  allowed power maps, when tf_plot is true
%        and, when a reference summary came with a handoff folder, compares
%        the results with it.
%     7. Optional, when tf_step5 is true: population by census urban
%        area and Partial Economic Area for every zone case.
%
%   To get a blank workbook, call run_2695mhz_ras_rev1("template", "inputs.xlsx").
%
%   To recreate someone else's run, set handoff_folder to the folder they
%   sent: their workbook, run_settings.csv (the exact code commit and
%   settings), and reference_summary.csv (their results). Nothing else needs
%   setting except rev_folder. To make a handoff after your own run, set
%   make_handoff to an empty folder.
%
%   Requirements: MATLAB R2025b or later with the Mapping and Statistics
%   and Machine Learning toolboxes (Parallel Computing too when workers >
%   0), and internet access to github.com. Path loss uses matlab_itm, which
%   downloads USGS 3DEP terrain on first use: several GB for a 400 km radius.
%
%   The outputs are study results: keep the Rev and results folders private.
%
%   Output: result, a struct with the folders, the summary table, the
%   reference comparison, and the commits used.
%
%   Errors: rasRun:Settings, rasRun:Matlab, rasRun:Toolbox,
%   rasRun:Pipeline, rasRun:Handoff, rasRun:RevFolderInputs, and the
%   pipeline's own errors (ras:*, p2p:*).
%
%   DRAFT//PRE-DECISIONAL.

% ---- Settings --------------------------------------------------------------
s.workbook       = "";        % the input workbook (.xlsx); "" opens a file picker
s.handoff_folder = "";        % a handoff folder (workbook + run_settings.csv); its settings win
s.rev_folder     = "";        % an empty folder named Rev<number>, for example C:\ras\Rev1
s.locations      = "all";     % "all" (every site with run = yes), or site IDs, for example ["SITE1" "SITE2"]
s.workers        = 4;         % parallel workers for path loss; 0 for none
s.pipeline_ref   = "main";    % pipeline commit; "main" is the newest
s.code_folder    = "";        % code repos; "" puts them in ras_code next to rev_folder
s.terrain_folder = "";        % matlab_itm terrain tiles; "" uses matlab_itm's own folder
s.results_folder = "";        % "" puts the results in <rev_folder>_results
s.tf_plot        = false;     % true saves allowed power maps for sites with one antenna
s.tf_kml         = true;      % false skips the KML files
s.make_handoff   = "";        % an empty folder: write a handoff of this run there
s.tf_step5       = false;     % true adds population by urban area and Partial Economic Area
% ----------------------------------------------------------------------------

s.template      = "";         % a new .xlsx name: write a blank workbook there and stop
s.pipeline_url  = "https://github.com/nicklasorte/matlab_single_entry.git";
s.stop_after    = "";         % "", "code", or "rev_folder" (tests)
s = apply_overrides(s, varargin);
result = struct(status="started", rev_folder="", results_folder="", summary=table(), places=table(), ...
    match=missing, differences=table(), step5=table(), pipeline_commit="", notes=strings(0, 1));

% 1. Handoff, settings, and the computer
if s.template ~= ""
    result = write_template(s, result);
    return
end
ref_file = "";
if s.handoff_folder ~= ""
    [s, ref_file, handoff_sha] = read_handoff(s);
end
if s.workbook == "" && usejava("desktop") && ~isdeployed
    [f, p] = uigetfile("*.xlsx", "Choose the input workbook");
    if isequal(f, 0)
        error("rasRun:Settings", "No workbook chosen.");
    end
    s.workbook = string(fullfile(p, f));
end
s = check_settings(s);
if s.handoff_folder ~= "" && handoff_sha ~= file_sha256(s.workbook)
    error("rasRun:Handoff", "The workbook in %s isn't the one run_settings.csv was made from (SHA-256 differs).", s.handoff_folder);
end
check_matlab(s);

% 2 and 3. Pipeline code, libraries, and paths
[info, result] = get_code(s, result);
if s.stop_after == "code"
    result.status = "stopped after code";
    return
end
if s.terrain_folder ~= ""
    setenv("MATLAB_ITM_TERRAIN_DIR", s.terrain_folder);
end

% 4. Workbook and Rev folder
wb_sha = file_sha256(s.workbook);
inputs = struct(workbook_sha256=wb_sha, locations=s.locations, pipeline_commit=result.pipeline_commit);
build_or_reuse_rev_folder(s, inputs);
result.rev_folder = s.rev_folder;
if s.stop_after == "rev_folder"
    result.status = "stopped after the Rev folder";
    return
end

% 5. Run record, then parts 0 to 2
record_file = write_run_record(s, info, result.pipeline_commit, wb_sha);
fprintf("Run record: %s\n", record_file);
parallel_flag = double(s.workers > 0);
if parallel_flag == 1 && s.terrain_folder ~= ""
    pool = gcp;
    wait(parfevalOnAll(pool, @setenv, 0, "MATLAB_ITM_TERRAIN_DIR", s.terrain_folder));
end
ras_run_parts_rev1(1, s.rev_folder, parallel_flag, max(s.workers, 1));

% 6. Results, reference check, handoff
result.results_folder = s.results_folder;
if ~isfolder(s.results_folder)
    mkdir(s.results_folder);
end
result.summary = ras_results_summary_rev1(s.rev_folder);
writetable(result.summary, fullfile(s.results_folder, "results_summary.csv"));
ras_allowed_power_rev1(s.rev_folder, s.results_folder);
if s.tf_kml
    ras_zone_kml_rev1(s.rev_folder, fullfile(s.results_folder, "kml"));
end
if s.tf_plot
    write_maps(s);
end
result.places = ras_places_rev1(s.rev_folder);
if ~isempty(result.places)
    writetable(result.places, fullfile(s.results_folder, "places.csv"));
end
if any(result.summary.reached_radius_limit)
    fprintf("%d of %d zones reach the search radius and may go farther; see reached_radius_limit.\n", ...
        nnz(result.summary.reached_radius_limit), height(result.summary));
end
if ref_file ~= ""
    [result.match, result.differences] = compare_with_reference(result.summary, read_reference(ref_file));
    if result.match
        fprintf("Results match the reference summary (%d rows).\n", height(result.summary));
    else
        fprintf("Results differ from the reference summary in %d rows:\n", height(result.differences));
        disp(result.differences)
    end
end
% 7. Step 5 (optional)
if s.tf_step5
    result.step5 = run_step5(s);
end
if s.make_handoff ~= ""
    write_handoff(s, result.pipeline_commit, wb_sha, result.summary);
    fprintf("Handoff written to %s\n", s.make_handoff);
end
result.status = "done";
fprintf("Done: %d sites, results in %s\n", numel(unique(result.summary.data_label1)), s.results_folder);
end

% ========================================================================
function [info, result] = get_code(s, result)
% The pipeline at pipeline_ref and its libraries, on the path
[repo, notes] = get_pipeline_code(s);
% Drop every function MATLAB already holds in memory: a rerun in the same
% session otherwise keeps running the old pipeline code
rehash
clear functions %#ok<CLFUNC> the pipeline code may have just moved to a new commit
result.notes = [result.notes; notes];
result.pipeline_commit = extractBefore(head_commit(repo), 8);
addpath(fullfile(repo, "ras"));
[info, ~] = setup_ras_rev1(code_folder=s.code_folder);
result.notes = [result.notes; library_notes(info)];
end

function result = write_template(s, result)
% A blank input workbook; the code goes next to it unless code_folder is set
file = full_path(s.template);
if s.code_folder == ""
    s.code_folder = fullfile(fileparts(file), "ras_code");
end
s.code_folder = full_path(s.code_folder);
[~, result] = get_code(s, result);
make_ras_template_rev1(file);
fprintf("Blank workbook: %s\n", file);
result.status = "template written";
end

function s = apply_overrides(s, args)
if mod(numel(args), 2) ~= 0
    error("rasRun:Settings", "Overrides come as name-value pairs.");
end
for k = 1:2:numel(args)
    name = string(args{k});
    if ~isfield(s, name)
        error("rasRun:Settings", "Unknown setting: %s.", name);
    end
    v = args{k + 1};
    if ischar(v)
        v = string(v);
    end
    s.(name) = v;
end
end

function s = check_settings(s)
if s.workbook == "" || ~isfile(s.workbook)
    error("rasRun:Settings", "Set workbook to the input workbook (.xlsx): %s", s.workbook);
end
if s.rev_folder == ""
    error("rasRun:Settings", "Set rev_folder to an empty folder named Rev<number>.");
end
s.rev_folder = full_path(s.rev_folder);
[~, name, ext] = fileparts(s.rev_folder);
if ~matches(name + ext, regexpPattern("Rev(0|[1-9]\d*)"))          % Rev01 and Rev1 would share file names
    error("rasRun:Settings", "rev_folder must be named Rev<number>, for example Rev1: %s", s.rev_folder);
end
if s.code_folder == ""
    s.code_folder = fullfile(fileparts(s.rev_folder), "ras_code");
end
s.code_folder = full_path(s.code_folder);
if s.results_folder == ""
    s.results_folder = s.rev_folder + "_results";
end
s.results_folder = full_path(s.results_folder);
% The parts treat every subfolder of the Rev folder as a site
for f = ["code_folder", "terrain_folder", "results_folder", "make_handoff"]
    if s.(f) ~= "" && startsWith(full_path(s.(f)) + filesep, s.rev_folder + filesep)
        error("rasRun:Settings", "%s can't be inside rev_folder: every subfolder of a Rev folder is treated as a site.", f);
    end
end
if ~isscalar(s.workers) || s.workers < 0 || s.workers ~= round(s.workers)
    error("rasRun:Settings", "workers must be 0 or a whole number.");
end
s.locations = string(s.locations);
if s.pipeline_ref == ""
    error("rasRun:Settings", "pipeline_ref can't be empty; use ""main"" for the newest code.");
end
end

function check_matlab(s)
if isMATLABReleaseOlderThan("R2025b")
    error("rasRun:Matlab", "This pipeline needs MATLAB R2025b or later; this is %s.", version("-release"));
end
need = ["Mapping Toolbox", "MAP_Toolbox"; "Statistics and Machine Learning Toolbox", "Statistics_Toolbox"];
if s.workers > 0
    need = [need; "Parallel Computing Toolbox", "Distrib_Computing_Toolbox"];
end
installed = string({ver().Name});
missing = need(~ismember(need(:, 1), installed) | ~arrayfun(@(k) license("test", need(k, 2)), (1:size(need, 1)).'), 1);
if ~isempty(missing)
    error("rasRun:Toolbox", "Missing or unlicensed: %s.", strjoin(missing, ", "));
end
end

% ------------------------------------------------------------------------
function [repo, notes] = get_pipeline_code(s)
% matlab_single_entry at pipeline_ref, in <code_folder>/matlab_single_entry,
% with its submodules. Built-ins: gitclone, gitrepo, fetch, merge,
% createBranch, switchBranch (no git through system()).
notes = strings(0, 1);
repo = fullfile(s.code_folder, "matlab_single_entry");
ref = s.pipeline_ref;
if ~isfolder(s.code_folder)
    mkdir(s.code_folder);
end
if ~isfolder(fullfile(repo, ".git"))
    fprintf("Downloading the pipeline code into %s\n", repo);
    try
        gitclone(s.pipeline_url, repo, RecurseSubmodules=true);
    catch err
        error("rasRun:Pipeline", "Couldn't download %s: %s", s.pipeline_url, err.message);
    end
end
r = gitrepo(repo);
r = fetch_or_reclone(r, s.pipeline_url, repo);
if ~isempty(r.ModifiedFiles)
    error("rasRun:Pipeline", "%s has changes of its own; move or delete that folder and run again.", repo);
end
newest = remote_main(r);
if ref == "main"
    if string(r.CurrentBranch.Name) ~= "main"      % a fresh clone is already on main
        switchBranch(r, "main");
    end
    merge(r, "origin/main");
elseif ~startsWith(r.LastCommit.ID, ref)
    pin = "pin_" + ref;
    try
        switchBranch(r, pin);
    catch
        try
            createBranch(r, pin, StartPoint=ref);
        catch err
            error("rasRun:Pipeline", "Pipeline commit %s wasn't found in %s: %s", ref, s.pipeline_url, err.message);
        end
        switchBranch(r, pin);
    end
end
r = gitrepo(repo);
if ref ~= "main" && ~startsWith(r.LastCommit.ID, ref)
    error("rasRun:Pipeline", "The pipeline code is at %s, not %s.", extractBefore(r.LastCommit.ID, 8), ref);
end
update_submodules(repo);
commit = string(r.LastCommit.ID);
fprintf("Pipeline code: %s\n", extractBefore(commit, 8));
if newest ~= "" && newest ~= commit
    notes(end + 1) = sprintf("Newer pipeline code exists: main is at %s, this run uses %s.", ...
        extractBefore(newest, 8), extractBefore(commit, 8));
    fprintf("%s\n", notes(end));
end
% A newer copy of this runner in the pipeline repo
here = string(mfilename("fullpath")) + ".m";
there = fullfile(repo, "run_2695mhz_ras_rev1.m");
if isfile(there) && isfile(here) && ~strcmp(fileread(here), fileread(there))
    notes(end + 1) = "This runner differs from the copy in the pipeline repo (" + there + "); consider using that copy.";
    fprintf("%s\n", notes(end));
end
end

function c = remote_main(r)
% origin/main's commit after a fetch, "" if unknown. log returns the
% commits newest first, with the commit IDs as row names.
c = "";
try
    t = log(r, Revisions="origin/main");
    if height(t) > 0
        c = string(t.Properties.RowNames{1});
    end
catch
end
end

function update_submodules(repo)
% Submodules (ext/matlab_itm, ext/FDR_itu_337) must be present
need = [fullfile(repo, "ext", "matlab_itm", "itm_pathloss_rev1.m"), fullfile(repo, "ext", "FDR_itu_337", "src", "fdr_sm337_vec_rev1.m")];
if all(isfile(need))
    return
end
% gitrepo has no submodule update in R2025b; gitclone fetches them
error("rasRun:Pipeline", "%s is incomplete (its submodules are missing), usually from a download that stopped. Delete that folder and run again.", repo);
end

function r = fetch_or_reclone(r, url, repo)
% Fetch, or, where fetch fails in an existing copy (some network drives),
% move the copy aside and download it again
try
    fetch(r);
    return
catch fetch_err
end
stale = repo + "_stale_" + string(datetime("now", Format="yyyyMMdd_HHmmss"));
fprintf("Fetch failed in %s (%s); moving it to %s and downloading again\n", repo, fetch_err.message, stale);
clear r
movefile(repo, stale);
r = gitclone(url, repo, RecurseSubmodules=true);
end

function notes = library_notes(info)
notes = strings(0, 1);
for k = 1:height(info)              % a few repos
    try
        r = gitrepo(info.folder(k));
        fetch(r);
        newest = remote_main(r);
        if newest ~= "" && ~startsWith(newest, info.commit(k))
            notes(end + 1, 1) = sprintf("%s: the pipeline uses %s; main is at %s (the pipeline's list decides).", ...
                info.name(k), info.commit(k), extractBefore(newest, 8)); %#ok<AGROW>
            fprintf("%s\n", notes(end));
        end
    catch
        notes(end + 1, 1) = info.name(k) + ": couldn't check for newer commits."; %#ok<AGROW>
    end
end
end

% ------------------------------------------------------------------------
function build_or_reuse_rev_folder(s, inputs)
record = fullfile(s.rev_folder, "run_inputs.mat");
started = fullfile(s.rev_folder, "building.txt");      % there only while the folder is being built
if isfolder(s.rev_folder) && isfile(record)
    old = load(record, "run_inputs").run_inputs;
    if ~isequaln(old, inputs)
        error("rasRun:RevFolderInputs", "%s was built from a different workbook, different settings, or another pipeline commit; use a new Rev folder.", s.rev_folder);
    end
    fprintf("Reusing %s (same workbook, settings, and pipeline commit)\n", s.rev_folder);
    return
end
if isfile(started)
    fprintf("Rebuilding %s: the last build stopped part way\n", s.rev_folder);
elseif isfolder(s.rev_folder)
    d = dir(s.rev_folder);
    if any(~startsWith(string({d.name}), "."))
        error("rasRun:Settings", "%s isn't empty and wasn't made by this runner; use an empty folder.", s.rev_folder);
    end
else
    mkdir(s.rev_folder);
end
fprintf("Building %s from %s\n", s.rev_folder, s.workbook);
writelines("The runner deletes this file when the Rev folder is complete.", started);
init_ras_rev_folder_rev1(1, s.workbook, s.rev_folder, locations=s.locations);
run_inputs = inputs;
save(record, "run_inputs");
delete(started)
end

function file = write_run_record(s, info, pipeline_commit, wb_sha)
names = ["matlab_release"; "computer"; "matlab_single_entry"; info.name; "workbook_file"; "workbook_sha256"; ...
    "rev_folder"; "locations"; "workers"; "time"];
[~, wb_name, wb_ext] = fileparts(s.workbook);
values = [string(version("-release")); string(computer); pipeline_commit; info.commit; wb_name + wb_ext; wb_sha; ...
    s.rev_folder; strjoin(s.locations, " "); string(s.workers); ...
    string(datetime("now", Format="yyyy-MM-dd HH:mm:ss"))];
file = fullfile(s.rev_folder, "run_record_" + string(datetime("now", Format="yyyyMMdd_HHmmss")) + ".csv");
writetable(table(names, values, VariableNames=["item", "value"]), file, QuoteStrings="all");   % commits like 31d9312 stay text
end

function R = read_reference(file)
% IDs as text: a site called 007 would otherwise come back as 7
o = detectImportOptions(file, TextType="string");
o = setvartype(o, intersect(["data_label1", "location_name", "level_name", "eirp_case"], string(o.VariableNames)), "string");
R = readtable(file, o);
end

function write_maps(s)
% One allowed power map per one-antenna site, level, and time percentage
[labels, ~, ~, ~, in] = ras_rev_info_rev1(s.rev_folder);
folder = fullfile(s.results_folder, "maps");
if ~isfolder(folder)
    mkdir(folder);
end
for label = setdiff(labels, in.Points.data_label1).'
    for level = in.Levels.level_name.'
        for r = in.Run.reliability
            ras_site_map_rev1(s.rev_folder, label, level, r, fullfile(folder, compose("%s_%s_%gpct.png", label, level, r)));
        end
    end
end
end

function [match, diffs] = compare_with_reference(T, R)
% Every reference row must have a result row with the same values; counts
% and populations exactly, distances and margins to 1e-9 relative
key = ["data_label1", "level_name", "eirp_case", "eirp_density_dbm_mhz", "mitigation_dB", "reliability"];
key = key(ismember(key, string(R.Properties.VariableNames)));       % a reference from before the EIRP cases
vals = ["n_kept", "max_knn_km", "max_margin_db", "pop_convex"];
J = outerjoin(R(:, [key, vals]), T(:, [key, vals]), Keys=key, MergeKeys=true, ...
    LeftVariables=[key, vals], RightVariables=vals);
ref = J{:, vals + "_left"};
got = J{:, vals + "_right"};
same = (ref == got) | (isnan(ref) & isnan(got)) | abs(ref - got) <= 1e-9*max(abs(ref), abs(got));
bad = ~all(same, 2);
diffs = J(bad, :);
match = ~any(bad);
end

function T = run_step5(s)
% Step 5 for every zone case and time percentage, one folder each. Convex
% zones only: part 2's radial outline is too small where radials are thinned
[~, ~, sim, cases, in] = ras_rev_info_rev1(s.rev_folder);
[c, rel] = ndgrid(1:height(cases), 1:numel(in.Run.reliability));
n = numel(c);
rows = cell(n, 1);
for k = 1:n                          % a few combinations
    q = cases(c(k), ["level_name", "eirp_case", "eirp_density_dbm_mhz", "mitigation_dB"]);
    r = in.Run.reliability(rel(k));
    folder = fullfile(s.results_folder, "step5", ras_case_name_rev1(q) + compose("_%gpct_convex", r));
    zones = s5_read_rev_zones_rev1(s.rev_folder, sim, "convex", r, cases.offset_dB(c(k)));
    out = s5_population_rev1([], zones, folder);
    rows{k} = [q, table(r, folder, VariableNames=["reliability", "folder"]), out.summary];
end
T = vertcat(rows{:});
writetable(T, fullfile(s.results_folder, "step5_summary.csv"));
end

function [s, ref_file, wb_sha] = read_handoff(s)
h = full_path(s.handoff_folder);
settings_file = fullfile(h, "run_settings.csv");
if ~isfile(settings_file)
    error("rasRun:Handoff", "%s has no run_settings.csv.", h);
end
x = dir(fullfile(h, "*.xlsx"));
x = x(~startsWith(string({x.name}), "~$"));
if numel(x) ~= 1
    error("rasRun:Handoff", "%s must hold exactly one .xlsx workbook (found %d).", h, numel(x));
end
s.workbook = string(fullfile(h, x.name));
c = readcell(settings_file, Delimiter=",", TextType="string");   % readcell undoes the doubled quotes;
if size(c, 2) ~= 2 || ~isequal(string(c(1, :)), ["name", "value"])  % detectImportOptions misreads mixed rows
    error("rasRun:Handoff", "run_settings.csv must have the columns name and value.");
end
t = table(string(c(2:end, 1)), string(c(2:end, 2)), VariableNames=["name", "value"]);
wb_sha = "";
for k = 1:height(t)                  % a few dozen rows
    name = t.name(k);
    v = decode_value(t.value(k));
    if name == "workbook_sha256"
        wb_sha = string(v);
    elseif ismember(name, ["pipeline_ref", "locations"])
        s.(name) = string(v);
    end
end
ref_file = fullfile(h, "reference_summary.csv");
if ~isfile(ref_file)
    ref_file = "";
end
end

function write_handoff(s, pipeline_commit, wb_sha, summary)
h = full_path(s.make_handoff);
if ~isfolder(h)
    mkdir(h);
end
copyfile(s.workbook, h);
names = ["pipeline_ref"; "workbook_sha256"; "locations"];
values = [encode_value(pipeline_commit); encode_value(wb_sha); encode_value(s.locations)];
writetable(table(names, values, VariableNames=["name", "value"]), fullfile(h, "run_settings.csv"), QuoteStrings="all");
writetable(summary, fullfile(h, "reference_summary.csv"));
end

function t = encode_value(v)
% Numbers as "num:" + mat2str at 17 digits (exact, keeps shape and Inf,
% which JSON can't); everything else as "json:" + jsonencode
if isnumeric(v)
    t = "num:" + string(mat2str(double(v), 17));
else
    t = "json:" + string(jsonencode(v));
end
end

function v = decode_value(t)
% The inverse of encode_value, without eval: rows split on ";", values on
% spaces, str2double reads Inf and NaN
t = string(t);
if startsWith(t, "num:")
    body = strip(erase(extractAfter(t, "num:"), ["[", "]"]));
    if body == ""
        v = [];
        return
    end
    rows = strip(split(body, ";"));
    cells = arrayfun(@(r) str2double(split(r)).', rows, UniformOutput=false);
    v = vertcat(cells{:});
    if any(isnan(v(:)) & ~contains(lower(body), "nan"))
        error("rasRun:Handoff", "Can't read the number %s in run_settings.csv.", t);
    end
elseif startsWith(t, "json:")
    v = jsondecode(char(extractAfter(t, "json:")));
else
    error("rasRun:Handoff", "Unknown value %s in run_settings.csv.", t);
end
end

% ------------------------------------------------------------------------
function p = full_path(p)
p = string(p);
if ~startsWith(p, filesep) && ~(ispc && ~isempty(regexp(p, "^[A-Za-z]:", "once")))
    p = fullfile(pwd, p);
end
p = strip(p, "right", filesep);
end

function h = file_sha256(file)
fid = fopen(file, "r");
if fid < 0
    error("rasRun:Settings", "Can't read %s.", file);
end
c = onCleanup(@() fclose(fid));
md = java.security.MessageDigest.getInstance("SHA-256");
md.update(fread(fid, Inf, "*uint8"));
h = lower(string(reshape(dec2hex(typecast(md.digest(), "uint8"), 2).', 1, [])));
end

function c = head_commit(folder)
% The checked-out commit, read from .git files ("" if unknown)
c = "";
g = fullfile(folder, ".git");
if ~isfile(fullfile(g, "HEAD"))
    return
end
head = strtrim(string(fileread(fullfile(g, "HEAD"))));
if ~startsWith(head, "ref:")
    c = head;
    return
end
ref = strtrim(extractAfter(head, "ref:"));
if isfile(fullfile(g, ref))
    c = strtrim(string(fileread(fullfile(g, ref))));
elseif isfile(fullfile(g, "packed-refs"))
    tok = regexp(fileread(fullfile(g, "packed-refs")), "(?m)^([0-9a-f]{40}) " + regexptranslate("escape", ref) + "\s*$", "tokens", "once");
    if ~isempty(tok)
        c = string(tok{1});
    end
end
end
