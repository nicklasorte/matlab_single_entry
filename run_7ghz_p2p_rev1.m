function result = run_7ghz_p2p_rev1(varargin)
%RUN_7GHZ_P2P_REV1 Run the 7 GHz P2P coordination-zone analysis from a links workbook.
%   Download this one file, set the values under "Settings" below, and press
%   Run (or call run_7ghz_p2p_rev1 with name-value pairs that override them).
%   It:
%     1. Checks MATLAB, the toolboxes, and the settings.
%     2. Downloads matlab_single_entry (this pipeline) into the code folder
%        and moves it to pipeline_ref ("main" is the newest), then reports
%        whether newer code exists.
%     3. Downloads the other public repos at the commits the pipeline lists
%        (p2p/setup_p2p_rev1) and reports any that have newer commits.
%     4. Reads the links workbook and builds cell_sim_data and the Rev
%        folder (init_p2p_rev_folder_rev1), or reuses a Rev folder built
%        from the same workbook, settings, and pipeline commit.
%     5. Writes a run record, then runs parts 0, 1, and 2
%        (wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20).
%     6. Writes results_summary.csv (zone size and population per site,
%        mitigation, and reliability) and, when a reference summary came
%        with a handoff folder, compares the results with it.
%     7. Optional, when step5_zone_type, step5_reliability, and
%        step5_mitigation_dB are set: step 5 (s5_population_rev1) for every
%        combination of them, which writes the population, urban area, and
%        PEA tables to step5_folder (default <rev_folder>_step5, next to the
%        Rev folder, since every subfolder of a Rev folder is read as a site).
%     8. Optional, when kml_reliability and kml_mitigation_dB are set: three
%        KML files for each combination, convex hull, concave (part 2's
%        radial zone), and concave without the fill near the receiver, with one polygon per site location named by its GMF serial
%        (p2p_zone_kml_rev1), in kml_folder (default <rev_folder>_kml).
%     9. Optional, when part4_zone_type, part4_reliability, and
%        part4_mitigation_dB are set: part 4 (part4_clearing_lists_rev1), the
%        links to move to clear each urban area and PEA, most people first, and
%        the PEAs with no zone, in part4_folder (default
%        <rev_folder>_part4). With zone_maps, also a map of each receiver named there
%        over the PEAs and urban areas it overlaps (p4_zone_map_rev1).
%    10. Optional, when tf_part5 is true: part 5 (part5_zone_visuals_rev1),
%        which stacks every zone with its main beam to north, compares front
%        and back distances, and lists receivers to check, in part5_folder
%        (default <rev_folder>_part5).
%
%    11. Optional, when part6_reliability and part6_mitigation_dB are set: part 6
%        (part6_channel_zones_rev1), which 5G channels each receiver blocks and
%        the free channels in each PEA, in part6_folder (default
%        <rev_folder>_part6). It uses the saved path loss.
%
%    12. Optional, when part7_zone_type, part7_reliability, and
%        part7_mitigation_dB are set: part 7 (part7_encumbrance_workbook_rev1),
%        an Excel workbook of the links over each census tract, urban area, and
%        PEA, in part7_folder (default <rev_folder>_part7).
%
%   To recreate someone else's run, set handoff_folder to the folder they
%   sent: their links workbook, run_settings.csv (the exact code commit and
%   every setting), and reference_summary.csv (their results). Nothing else
%   needs setting except rev_folder. It turns on step 5, the KML files, part 4,
%   and part 5 if their run had them.
%
%   To run the same settings on a different or updated links list, set
%   handoff_folder and also set workbook to the new list. The settings, tables,
%   and code commit come from the handoff, every location in the new list runs
%   (or those in locations), and nothing is compared with the old results.
%
%   To make a handoff after your own run, set make_handoff to an empty
%   folder. It holds the workbook and any F/B or channel table the run used:
%   share it only with people who may have them.
%
%   Requirements: MATLAB R2025b or later with the Mapping and Statistics
%   and Machine Learning toolboxes (Parallel Computing too when workers >
%   0), and internet access to github.com. With
%   tf_itm_dll = false, path loss uses matlab_itm, which downloads USGS
%   3DEP terrain on first use: for many sites this can take hours and tens
%   of GB of disk.
%
%   The outputs are study results: keep the Rev folder private.
%
%   Output: result, a struct with the Rev folder, the summary table, the
%   reference comparison, and the commits used.
%
%   Errors: p2pRun:Settings, p2pRun:Matlab, p2pRun:Toolbox,
%   p2pRun:Pipeline, p2pRun:Handoff, p2pRun:RevFolderInputs, and the
%   pipeline's own errors (p2p:*).
%
%   DRAFT//PRE-DECISIONAL.

% ---- Settings --------------------------------------------------------------
s.workbook       = "";        % the links workbook (.xlsx); "" opens a file picker
s.handoff_folder = "";        % a handoff folder (workbook + run_settings.csv); its settings win
s.rev_folder     = "";        % an empty folder named Rev<number>, for example C:\p2p\Rev1
s.locations      = "all";     % "all", or data_label1 values, for example ["LINK1_A" "LINK1_B"]
s.workers        = 4;         % parallel workers for path loss; 0 for none
s.tf_itm_dll     = false;     % true: SEADLib ITM DLL with USGS terrain in seadlib_dir (Windows only)
s.seadlib_dir    = "C:\USGS";
s.pipeline_ref   = "main";    % pipeline commit; "main" is the newest
s.code_folder    = "";        % code repos; "" puts them in p2p_code next to rev_folder
s.terrain_folder = "";        % matlab_itm terrain tiles; "" uses matlab_itm's own folder
s.tf_plot        = false;     % true saves a zone map per site
s.tf_plot_part0  = false;     % true saves part 0's figures per site (about 4 s a site)
s.make_handoff   = "";        % an empty folder: write a handoff of this run there
% Step 5 (optional; leave all three empty to skip it)
s.step5_zone_type     = strings(1, 0);  % "convex", "radial", "radial_unfilled" (without the fill near the receiver), or several
s.step5_reliability   = [];             % percent, for example 50
s.step5_mitigation_dB = [];             % dB, for example [0 10]
s.step5_folder        = "";             % "" puts the tables in <rev_folder>_step5
% Zone KML files (optional): convex hull and concave, one polygon per site location
s.kml_reliability     = [];             % percent, for example 50
s.kml_mitigation_dB   = [];             % dB, for example 0
s.kml_folder          = "";             % "" puts the files in <rev_folder>_kml
% Part 4 (optional; leave all three empty to skip it): links to move to clear each area
s.part4_zone_type     = strings(1, 0);  % "radial", "radial_unfilled", "convex", or several
s.part4_reliability   = [];             % percent, for example 50
s.part4_mitigation_dB = [];             % dB, for example 0
s.part4_folder        = "";             % "" puts the lists in <rev_folder>_part4
s.part4_ua_test       = "boundary";     % as part7_ua_test. A PEA always counts by its boundary
s.zone_maps           = [];             % receivers to map over the PEAs and urban areas they overlap, for example "most" (the zone over the most urban areas) or ["EXAMPLE1_A" "EXAMPLE2_B"]. It needs part 4
% Part 5 (optional): stacked zones, front and back distances, and error checks
s.tf_part5            = false;
s.part5_folder        = "";             % "" puts the results in <rev_folder>_part5
% Part 6 (optional; leave reliability and mitigation empty to skip it): blocked and free 5G channels
s.part6_reliability   = [];             % percent, for example 50
s.part6_mitigation_dB = [];             % dB, for example 0
s.part6_zone_type     = ["radial" "radial_unfilled"];   % with and without the fill near the receiver, or one of them
s.part6_channels_mhz  = 25;             % 5G channel size, or several, for example [25 50 100]; or rows of low and high edges
s.part6_step_mhz      = 25;             % license block: channels wider than this start at every block
s.part6_limits        = [];             % rows of low MHz, high MHz, dBm/MHz outside a channel; [] is -13 in the band and the run's limits outside it
s.part6_compare_dB    = 45;             % a second case, this many dB down outside a channel, inside the band; [] for none
s.part6_range_mhz     = [7125 7225];    % count the PEAs, and their share of the population, with all of this range free; rows for several, [] for none
s.part6_folder        = "";             % "" puts the results in <rev_folder>_part6
s.part6_ua_test       = "boundary";     % as part7_ua_test. Use the same one for parts 4, 6, and 7
% Part 7 (optional; leave all three empty to skip it): workbook of the links over each tract, urban area, and PEA
s.part7_zone_type     = strings(1, 0);  % "radial", "radial_unfilled", "convex", or several
s.part7_reliability   = [];             % percent, for example 50
s.part7_mitigation_dB = [];             % dB, for example 0
s.part7_folder        = "";             % "" puts the workbook in <rev_folder>_part7
s.part7_ua_test       = "boundary";     % an urban area counts when a zone overlaps its "boundary", or holds the "center" of one of its tracts
s.part7_tract_test    = "boundary";     % a tract counts when a zone overlaps its "boundary" or holds its center, or only when it holds its "center" (faster)
% ----------------------------------------------------------------------------

s.pipeline_url  = "https://github.com/nicklasorte/matlab_single_entry.git";
s.cell_sim_data = struct();   % options for init_p2p_rev_folder_rev1 (set by a handoff)
s.stop_after    = "";         % "", "code", or "rev_folder" (tests)
s.step5_reference = "";       % reference_step5.csv from a handoff (set by read_handoff)
s = apply_overrides(s, varargin);
result = struct(status="started", rev_folder="", summary=table(), match=missing, differences=table(), ...
    step5=table(), step5_match=missing, kml=table(), part4=table(), part5=table(), part6=table(), part6_range=table(), open_areas=table(), part7=table(), pipeline_commit="", notes=strings(0, 1));

% 1. Handoff, settings, and the computer
ref_file = "";
handoff_sha = "";
if s.handoff_folder ~= ""
    [s, ref_file, handoff_sha] = read_handoff(s);
end
if s.workbook == "" && usejava("desktop") && ~isdeployed
    [f, p] = uigetfile("*.xlsx", "Choose the links workbook");
    if isequal(f, 0)
        error("p2pRun:Settings", "No workbook chosen.");
    end
    s.workbook = string(fullfile(p, f));
end
s = check_settings(s);
if handoff_sha ~= "" && handoff_sha ~= file_sha256(s.workbook)
    error("p2pRun:Handoff", "The workbook in %s isn't the one run_settings.csv was made from (SHA-256 differs).", s.handoff_folder);
end
check_matlab(s);

% 2. Pipeline code
[repo, notes] = get_pipeline_code(s);
% Drop every function MATLAB already holds in memory: a rerun in the same
% session otherwise keeps running the old pipeline code, because MATLAB
% doesn't always see changed files on a network drive (a Z: drive,
% 2026-12-21). Built-ins: rehash, clear.
rehash
clear functions %#ok<CLFUNC> the pipeline code may have just moved to a new commit
result.notes = [result.notes; notes];
result.pipeline_commit = extractBefore(head_commit(repo), 8);
if s.stop_after == "code"
    result.status = "stopped after code";
    return
end

% 3. Libraries and paths
addpath(fullfile(repo, "p2p"));
[info, ~] = setup_p2p_rev1(code_folder=s.code_folder);
result.notes = [result.notes; library_notes(info)];
if s.terrain_folder ~= ""
    setenv("MATLAB_ITM_TERRAIN_DIR", s.terrain_folder);
end

% 4. Workbook and Rev folder
wb_sha = file_sha256(s.workbook);
% The pipeline commit is part of the key: the Rev folder's cell_sim_data
% comes from that commit's defaults (red team RT-03, 2026-12-21: a folder
% built with the old 100 MHz carrier was reused under the 7125-7400 MHz code).
inputs = struct(workbook_sha256=wb_sha, locations=s.locations, cell_sim_data=s.cell_sim_data, ...
    tf_itm_dll=double(s.tf_itm_dll), pipeline_commit=result.pipeline_commit);
for name = table_options().option.'   % the contents, not only the path (red team RT-06, CP-08)
    if isfield(s.cell_sim_data, name) && s.cell_sim_data.(name) ~= ""
        if ~isfile(s.cell_sim_data.(name))
            error("p2pRun:Settings", "%s %s not found.", name, s.cell_sim_data.(name));
        end
        inputs.(name + "_sha256") = file_sha256(s.cell_sim_data.(name));
    end
end
build_or_reuse_rev_folder(s, inputs);
result.rev_folder = s.rev_folder;
if s.stop_after == "rev_folder"
    result.status = "stopped after the Rev folder";
    return
end

% 5. Run record, then parts 0 to 2
record_file = write_run_record(s, info, result.pipeline_commit, wb_sha, inputs);
fprintf("Run record: %s\n", record_file);
if s.tf_itm_dll && s.seadlib_dir ~= ""
    setenv("SEADLIB_DIR", s.seadlib_dir);
end
parallel_flag = double(s.workers > 0);
if parallel_flag == 1 && s.terrain_folder ~= ""
    pool = gcp;
    wait(parfevalOnAll(pool, @setenv, 0, "MATLAB_ITM_TERRAIN_DIR", s.terrain_folder));
end
wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20(1, s.rev_folder, parallel_flag, max(s.workers, 1), 0, 0, 0, ...
    double(s.tf_itm_dll), tf_plot=double(s.tf_plot), tf_plot_part0=double(s.tf_plot_part0));

% 6. Summary, reference check, handoff
result.summary = results_summary(s.rev_folder);
writetable(result.summary, fullfile(s.rev_folder, "results_summary.csv"));
if ref_file ~= ""
    [result.match, result.differences] = compare_with_reference(result.summary, readtable(ref_file, TextType="string"));
    if result.match
        fprintf("Results match the reference summary (%d rows).\n", height(result.summary));
    else
        fprintf("Results differ from the reference summary in %d rows:\n", height(result.differences));
        disp(result.differences)
    end
end
% 7. Step 5 (optional)
if ~isempty(s.step5_zone_type)
    result.step5 = run_step5(s);
    if s.step5_reference ~= ""
        result.step5_match = compare_step5(result.step5, readtable(s.step5_reference, TextType="string"));
        if result.step5_match
            fprintf("Step 5 matches the reference (%d rows).\n", height(result.step5));
        else
            fprintf("Step 5 differs from the reference.\n");
        end
    end
end
% 8. Zone KML files (optional)
if ~isempty(s.kml_reliability)
    result.kml = write_zone_kml(s);
    fprintf("Zone KML files: %s\n", s.kml_folder);
end
if s.make_handoff ~= ""
    write_handoff(s, result.pipeline_commit, wb_sha, result.summary, result.step5, inputs);
    fprintf("Handoff written to %s\n", s.make_handoff);
end
% 9. Part 4 (optional). It and part 5 come last, so a failure can't cost the results above
if ~isempty(s.part4_zone_type)
    try
        args = sheet_args(s);
        links = read_p2p_links_rev1([], s.workbook, args{:});
        out = part4_clearing_lists_rev1([], s.rev_folder, links, zone_type=s.part4_zone_type, ...
            reliability=s.part4_reliability, mitigation_dB=s.part4_mitigation_dB, out_folder=s.part4_folder, ua_test=s.part4_ua_test);
        result.part4 = vertcat(out.summary);
        fprintf("Clearing lists: %s\n", s.part4_folder);
        for o = out(:).'
            for id = reshape(string(s.zone_maps), 1, [])
                fprintf("Zone map: %s\n", p4_zone_map_rev1(o.folder, id).file);
            end
        end
    catch err
        result.notes(end + 1, 1) = "Part 4 failed: " + err.message;
        warning("p2pRun:Part4", "Part 4 failed; the results above are complete. %s", err.message);
    end
end
% 10. Part 5 (optional)
if s.tf_part5
    try
        args = sheet_args(s);
        csd = load(fullfile(s.rev_folder, "cell_sim_data.mat"), "cell_sim_data").cell_sim_data;
        out = part5_zone_visuals_rev1([], s.rev_folder, csd, "workbook", s.workbook, "out_folder", s.part5_folder, args{:});
        result.part5 = out.summary;
    catch err
        result.notes(end + 1, 1) = "Part 5 failed: " + err.message;
        warning("p2pRun:Part5", "Part 5 failed; the results above are complete. %s", err.message);
    end
end
% 11. Part 6 (optional)
if ~isempty(s.part6_reliability)
    try
        args = sheet_args(s);
        links = read_p2p_links_rev1([], s.workbook, args{:});
        args = {};
        if ~isempty(s.part6_limits)
            args = {"limits", s.part6_limits};
        end
        out = part6_channel_zones_rev1([], s.rev_folder, links, "reliability", s.part6_reliability, "mitigation_dB", s.part6_mitigation_dB, ...
            "zone_type", s.part6_zone_type, "channels_mhz", s.part6_channels_mhz, "step_mhz", s.part6_step_mhz, ...
            "compare_dB", s.part6_compare_dB, "out_folder", s.part6_folder, "ua_test", s.part6_ua_test, args{:});
        result.part6 = vertcat(out.summary);
        if ~isempty(s.part6_range_mhz)
            result.part6_range = p6_free_range_rev1([], vertcat(out.folder), s.part6_range_mhz);
        end
        fprintf("Channel lists: %s\n", s.part6_folder);
        result.open_areas = open_areas(s, out);
    catch err
        result.notes(end + 1, 1) = "Part 6 failed: " + err.message;
        warning("p2pRun:Part6", "Part 6 failed; the results above are complete. %s", err.message);
    end
end
% 12. Part 7 (optional)
if ~isempty(s.part7_zone_type)
    try
        args = sheet_args(s);
        links = read_p2p_links_rev1([], s.workbook, args{:});
        [~, wb_name, wb_ext] = fileparts(s.workbook);
        out = part7_encumbrance_workbook_rev1([], s.rev_folder, links, zone_type=s.part7_zone_type, ...
            reliability=s.part7_reliability, mitigation_dB=s.part7_mitigation_dB, out_folder=s.part7_folder, ...
            ua_test=s.part7_ua_test, tract_test=s.part7_tract_test, max_rx_freq_mhz=str2double(option_used(s, "max_rx_freq_mhz")), ...
            source=wb_name + wb_ext + " (SHA-256 " + extractBefore(wb_sha, 13) + "), matlab_single_entry " + result.pipeline_commit);
        result.part7 = vertcat(out.summary);
        fprintf("Encumbrance workbook: %s\n", s.part7_folder);
    catch err
        result.notes(end + 1, 1) = "Part 7 failed: " + err.message;
        warning("p2pRun:Part7", "Part 7 failed; the results above are complete. %s", err.message);
    end
end
result.status = "done";
fprintf("Done: %d sites, results in %s\n", numel(unique(result.summary.data_label1)), s.rev_folder);
end

% ========================================================================
function T = open_areas(s, out)
% For each part 6 set at the limits that part 4 also made: the links to move by area and
% channel, and the most populated urban areas and PEAs with no zone, and with 7125-7225 MHz
% free (skipped when the channels don't cover that range)
T = table();
for q = out.'                                                 % a few sets
    f = fullfile(s.part4_folder, q.zone_type + "_" + compose("%g", q.reliability) + "pct_" + compose("%g", q.mitigation_dB) + "dB");
    if q.name ~= "limits" || s.part4_folder == "" || ~isfolder(f)
        continue
    end
    p6_links_by_channel_rev1([], f, q.folder);
    try
        a = p6_open_areas_rev1([], f, q.folder);
    catch err
        if err.identifier ~= "p2p:OpenAreas"
            rethrow(err)
        end
        fprintf("No list of open areas: %s\n", err.message);
        continue
    end
    [~, name, ext] = fileparts(q.folder);
    T = [T; addvars(a.top, repmat(name + ext, height(a.top), 1), Before=1, NewVariableNames="set_folder")]; %#ok<AGROW>
end
end

function s = apply_overrides(s, args)
% Replace the settings that the name-value pairs give
if mod(numel(args), 2) ~= 0
    error("p2pRun:Settings", "Overrides come as name-value pairs.");
end
for k = 1:2:numel(args)
    name = string(args{k});
    if ~isfield(s, name)
        error("p2pRun:Settings", "Unknown setting: %s.", name);
    end
    v = args{k + 1};
    if ischar(v)
        v = string(v);
    end
    s.(name) = v;
end
end

function s = check_settings(s)
% Check the settings, and fill in the folders left empty
if s.workbook == "" || ~isfile(s.workbook)
    error("p2pRun:Settings", "Set workbook to the links workbook (.xlsx): %s", s.workbook);
end
if s.rev_folder == ""
    error("p2pRun:Settings", "Set rev_folder to an empty folder named Rev<number>.");
end
s.rev_folder = full_path(s.rev_folder);
[~, name] = fileparts(s.rev_folder);
n = str2double(extractAfter(name, "Rev"));
if ~startsWith(name, "Rev") || ~(isfinite(n) && n == round(n) && n >= 0)
    error("p2pRun:Settings", "rev_folder must be named Rev<number>, for example Rev1: %s", s.rev_folder);
end
if s.code_folder == ""
    s.code_folder = fullfile(fileparts(s.rev_folder), "p2p_code");
end
s.code_folder = full_path(s.code_folder);
% The parts treat every subfolder of the Rev folder as a site
s = check_zone_settings(s, "step5", "Step 5");
s = check_zone_settings(s, "part4", "Part 4");
s = check_zone_settings(s, "part7", "Part 7");
if ~all(ismember([s.part4_ua_test, s.part6_ua_test, s.part7_ua_test, s.part7_tract_test], ["boundary", "center"]))
    error("p2pRun:Settings", "part4_ua_test, part6_ua_test, part7_ua_test, and part7_tract_test must be ""boundary"" or ""center"".");
end
if ~isempty(s.zone_maps) && isempty(s.part4_zone_type)
    error("p2pRun:Settings", "zone_maps needs part 4: set part4_zone_type, part4_reliability, and part4_mitigation_dB.");
end
s = check_kml(s);
s = check_part6(s);
s.tf_part5 = logical(s.tf_part5);
if s.part5_folder == ""
    s.part5_folder = s.rev_folder + "_part5";
end
s.part5_folder = full_path(s.part5_folder);
for f = ["code_folder", "terrain_folder", "step5_folder", "kml_folder", "part4_folder", "part5_folder", "part6_folder", "part7_folder"]
    if s.(f) ~= "" && startsWith(full_path(s.(f)) + filesep, s.rev_folder + filesep)
        error("p2pRun:Settings", "%s can't be inside rev_folder: every subfolder of a Rev folder is treated as a site.", f);
    end
end
if ~isscalar(s.workers) || s.workers < 0 || s.workers ~= round(s.workers)
    error("p2pRun:Settings", "workers must be 0 or a whole number.");
end
s.tf_itm_dll = logical(s.tf_itm_dll);
if s.tf_itm_dll && (~ispc || ~isfile(fullfile(s.seadlib_dir, "SEADLib.dll")))
    error("p2pRun:Settings", "tf_itm_dll = true needs Windows and SEADLib.dll in %s; set tf_itm_dll = false to use matlab_itm.", s.seadlib_dir);
end
s.locations = string(s.locations);
if s.pipeline_ref == ""
    error("p2pRun:Settings", "pipeline_ref can't be empty; use ""main"" for the newest code.");
end
end

function check_matlab(s)
% Stop when the release or a toolbox is missing
if isMATLABReleaseOlderThan("R2025b")
    error("p2pRun:Matlab", "This pipeline needs MATLAB R2025b or later; this is %s.", version("-release"));
end
need = ["Mapping Toolbox", "MAP_Toolbox"; "Statistics and Machine Learning Toolbox", "Statistics_Toolbox"];
if s.workers > 0
    need = [need; "Parallel Computing Toolbox", "Distrib_Computing_Toolbox"];
end
installed = string({ver().Name});
missing = need(~ismember(need(:, 1), installed) | ~arrayfun(@(k) license("test", need(k, 2)), (1:size(need, 1)).'), 1);
if ~isempty(missing)
    error("p2pRun:Toolbox", "Missing or unlicensed: %s.", strjoin(missing, ", "));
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
        error("p2pRun:Pipeline", "Couldn't download %s: %s", s.pipeline_url, err.message);
    end
end
r = gitrepo(repo);
r = fetch_or_reclone(r, s.pipeline_url, repo);
own = replace(string(r.ModifiedFiles), "\", "/");
own(endsWith(own, "/" + submodule_list(repo))) = [];    % a submodule at another commit is listed too: update_submodules moves it
if ~isempty(own)
    error("p2pRun:Pipeline", "%s has changes of its own; move or delete that folder and run again.", repo);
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
            error("p2pRun:Pipeline", "Pipeline commit %s wasn't found in %s: %s", ref, s.pipeline_url, err.message);
        end
        switchBranch(r, pin);
    end
end
r = gitrepo(repo);
if ref ~= "main" && ~startsWith(r.LastCommit.ID, ref)
    error("p2pRun:Pipeline", "The pipeline code is at %s, not %s.", extractBefore(r.LastCommit.ID, 8), ref);
end
update_submodules(repo, s.pipeline_url, string(r.LastCommit.ID));
commit = string(r.LastCommit.ID);
fprintf("Pipeline code: %s\n", extractBefore(commit, 8));
if newest ~= "" && newest ~= commit
    notes(end + 1, 1) = sprintf("Newer pipeline code exists: main is at %s, this run uses %s.", ...
        extractBefore(newest, 8), extractBefore(commit, 8));
    fprintf("%s\n", notes(end));
end
% A newer copy of this runner in the pipeline repo
here = string(mfilename("fullpath")) + ".m";
there = fullfile(repo, "run_7ghz_p2p_rev1.m");
if isfile(there) && isfile(here) && ~strcmp(fileread(here), fileread(there))
    notes(end + 1, 1) = "This runner differs from the copy in the pipeline repo (" + there + "); consider using that copy.";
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

function update_submodules(repo, url, commit)
% Every submodule (ext/matlab_itm, ext/FDR_itu_337, ...) present, and at the
% commit that this pipeline commit names. gitclone gets them on the first
% download only. R2025b has no function that updates them, so GitHub's public
% API gives the commit, and only for a submodule that needs work.
[sub, sub_url] = submodule_list(repo);
changed = replace(string(gitrepo(repo).ModifiedFiles), "\", "/");
github = "https://github.com/";
for k = 1:numel(sub)                % a few submodules
    folder = fullfile(repo, sub(k));
    git = fullfile(folder, ".git");
    here = isfile(git) || isfolder(git);
    if here && ~any(endsWith(changed, "/" + sub(k)))
        continue                    % at its commit, with no changes
    end
    if ~startsWith(url, github)
        if here
            continue                % a copy that isn't on GitHub: leave the submodule as it is
        end
        error("p2pRun:Pipeline", "%s is missing. Delete %s and run again.", folder, repo);
    end
    try
        api = "https://api.github.com/repos/" + erase(extractAfter(url, github), ".git" + lineBoundary("end")) + "/contents/" + sub(k) + "?ref=" + commit;
        want = string(webread(api).sha);
        if ~here
            fprintf("Downloading %s\n", sub(k));
            gitclone(sub_url(k), folder, RecurseSubmodules=true);
        end
        move_submodule(folder, want);
    catch err
        error("p2pRun:Pipeline", "Couldn't get %s at the commit that the pipeline uses: %s Delete %s and run again.", sub(k), err.message, repo);
    end
end
need = [fullfile(repo, "ext", "matlab_itm", "itm_pathloss_rev1.m"), fullfile(repo, "ext", "FDR_itu_337", "src", "fdr_sm337_vec_rev1.m")];
if ~all(isfile(need))
    error("p2pRun:Pipeline", "%s is incomplete (a submodule's files are missing). Delete that folder and run again.", repo);
end
end

function move_submodule(folder, want)
% One submodule to a commit. It stops when the submodule has changes of its own
r = gitrepo(folder);
if ~isempty(r.ModifiedFiles)
    error("p2pRun:Pipeline", "%s has changes of its own.", folder);
end
if string(r.LastCommit.ID) == want
    return
end
fetch(r);
pin = "pin_" + want;
try
    switchBranch(r, pin);
catch
    createBranch(r, pin, StartPoint=want);
    switchBranch(r, pin);
end
if string(gitrepo(folder).LastCommit.ID) ~= want
    error("p2pRun:Pipeline", "%s isn't at %s.", folder, extractBefore(want, 8));
end
end

function [sub, url] = submodule_list(repo)
% The path, with /, and the address of each submodule in .gitmodules
sub = strings(0, 1);
url = strings(0, 1);
file = fullfile(repo, ".gitmodules");
if isfile(file)
    part = regexp(fileread(file), "path\s*=\s*(\S+)\s+url\s*=\s*(\S+)", "tokens");
    part = string(vertcat(part{:}));
    sub = part(:, 1);
    url = part(:, 2);
end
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
% One line for each library whose main branch is newer than the commit in use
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
% Build the Rev folder, or reuse one that has the same inputs
record = fullfile(s.rev_folder, "run_inputs.mat");
if isfolder(s.rev_folder) && isfile(record)
    old = load(record, "run_inputs").run_inputs;
    if ~isequaln(old, inputs)
        error("p2pRun:RevFolderInputs", "%s was built from a different workbook, different settings, or another pipeline commit; use a new Rev folder.", s.rev_folder);
    end
    fprintf("Reusing %s (same workbook, settings, and pipeline commit)\n", s.rev_folder);
    return
end
if isfolder(s.rev_folder)
    d = dir(s.rev_folder);
    if any(~startsWith(string({d.name}), "."))
        error("p2pRun:Settings", "%s isn't empty and wasn't made by this runner; use an empty folder.", s.rev_folder);
    end
else
    mkdir(s.rev_folder);
end
args = namedargs2cell(s.cell_sim_data);
if ~isequal(s.locations, "all")
    args = [args, {"data_label1", s.locations}];
end
fprintf("Building %s from %s\n", s.rev_folder, s.workbook);
init_p2p_rev_folder_rev1(1, s.workbook, s.rev_folder, args{:}, "tf_itm_dll", double(s.tf_itm_dll));
run_inputs = inputs;
save(record, "run_inputs");          % last: a Rev folder without it is rebuilt
end

function file = write_run_record(s, info, pipeline_commit, wb_sha, inputs)
% Write the settings and commits of this run to a file in the Rev folder
names = ["matlab_release"; "computer"; "matlab_single_entry"; info.name; "workbook_file"; "workbook_sha256"; ...
    "rev_folder"; "locations"; "workers"; "tf_itm_dll"; "time"];
[~, wb_name, wb_ext] = fileparts(s.workbook);
values = [string(version("-release")); string(computer); pipeline_commit; info.commit; wb_name + wb_ext; wb_sha; ...
    s.rev_folder; strjoin(s.locations, " "); string(s.workers); string(s.tf_itm_dll); ...
    string(datetime("now", Format="yyyy-MM-dd HH:mm:ss"))];
names(end + 1) = "freq_rule";        % red team CR-06
values(end + 1) = option_used(s, "freq_rule");
names(end + 1) = "max_rx_freq_mhz";
values(end + 1) = option_used(s, "max_rx_freq_mhz");
names(end + 1) = "tf_fspl_cut";
values(end + 1) = option_used(s, "tf_fspl_cut");
for name = (table_options().option + "_sha256").'
    if isfield(inputs, name)
        names(end + 1) = name; %#ok<AGROW>
        values(end + 1) = inputs.(name); %#ok<AGROW>
    end
end
file = fullfile(s.rev_folder, "run_record_" + string(datetime("now", Format="yyyyMMdd_HHmmss")) + ".csv");
writetable(table(names, values, VariableNames=["item", "value"]), file, QuoteStrings="all");   % commits like 31d9312 stay text
end

function v = option_used(s, name)
% The value of a cell_sim_data option in this run: the setting, or else the
% default in the pipeline commit that ran, which can be older than this file
if isfield(s.cell_sim_data, name)
    v = string(s.cell_sim_data.(name));
    return
end
code = fileread(fullfile(s.code_folder, "matlab_single_entry", "p2p", "src", "p2p_cell_sim_data_rev1.m"));
v = regexp(string(code), '^\s*opts\.' + name + '\s.*\}\s*=\s*"?([^"\s%]+)', "tokens", "once", "lineanchors", "dotexceptnewline");
if isempty(v)
    v = "not applied (this pipeline commit doesn't have it)";
end
end

% ------------------------------------------------------------------------
function T = results_summary(rev_folder)
% One row per site, mitigation, and reliability, from each site's zones file
d = dir(fullfile(rev_folder, "*", "*_zones.mat"));
parts = cell(numel(d), 1);
keep = ["mitigation_dB", "reliability", "n_kept", "max_knn_km", "max_margin_db", "pop_convex", "pop_radial", "pop_radial_unfilled", ...
    "buffer_exceeded_convex", "buffer_exceeded_radial", "boundary_status", "boundary_worst_ratio"];
for k = 1:numel(d)                   % one file per site
    z = load(fullfile(d(k).folder, d(k).name), "zones").zones;
    [~, label] = fileparts(d(k).folder);
    t = z(:, intersect(keep, string(z.Properties.VariableNames), "stable"));   % older code has no unfilled zone
    t = addvars(t, repmat(string(label), height(t), 1), Before=1, NewVariableNames="data_label1");
    parts{k} = t;
end
T = vertcat(parts{:});
if isempty(T)
    T = table(strings(0, 1), VariableNames="data_label1");
    return
end
T = sortrows(T, ["data_label1", "mitigation_dB", "reliability"]);
end

function [match, diffs] = compare_with_reference(T, R)
% Every reference row must have a result row with the same values; counts
% and populations exactly, distances and margins to 1e-9 relative
key = ["data_label1", "mitigation_dB", "reliability"];
vals = ["n_kept", "max_knn_km", "max_margin_db", "pop_convex", "pop_radial"];
R.data_label1 = string(R.data_label1);
J = outerjoin(R(:, [key, vals]), T(:, [key, vals]), Keys=key, MergeKeys=true, ...
    LeftVariables=[key, vals], RightVariables=vals);
ref = J{:, vals + "_left"};
got = J{:, vals + "_right"};
same = (ref == got) | (isnan(ref) & isnan(got)) | abs(ref - got) <= 1e-9*max(abs(ref), abs(got));
bad = ~all(same, 2);
diffs = J(bad, :);
match = ~any(bad);
end

% ------------------------------------------------------------------------
function s = check_zone_settings(s, part, label)
% All three settings of step 5, part 4, or part 7, or none; the folder defaults to
% <rev_folder>_<part>
f = part + ["_zone_type", "_reliability", "_mitigation_dB", "_folder"];
s.(f(1)) = string(s.(f(1)));
given = [~isempty(s.(f(1))), ~isempty(s.(f(2))), ~isempty(s.(f(3)))];
if any(given) && ~all(given)
    error("p2pRun:Settings", "%s needs %s, %s, and %s (or none of them).", label, f(1), f(2), f(3));
end
if ~any(given)
    return
end
if ~all(ismember(s.(f(1)), ["convex", "radial", "radial_unfilled"]))
    error("p2pRun:Settings", "%s must be ""convex"", ""radial"", ""radial_unfilled"", or several of them.", f(1));
end
if ~isnumeric(s.(f(2))) || ~isnumeric(s.(f(3))) || any(~isfinite([s.(f(2))(:); s.(f(3))(:)]))
    error("p2pRun:Settings", "%s and %s must be finite numbers.", f(2), f(3));
end
if s.(f(4)) == ""
    s.(f(4)) = s.rev_folder + "_" + part;
end
s.(f(4)) = full_path(s.(f(4)));
end

function s = check_kml(s)
% Both KML settings, or neither; kml_folder defaults to <rev_folder>_kml
given = [~isempty(s.kml_reliability), ~isempty(s.kml_mitigation_dB)];
if any(given) && ~all(given)
    error("p2pRun:Settings", "Zone KML files need kml_reliability and kml_mitigation_dB (or neither).");
end
if ~any(given)
    return
end
if ~isnumeric(s.kml_reliability) || ~isnumeric(s.kml_mitigation_dB) || ...
        any(~isfinite([s.kml_reliability(:); s.kml_mitigation_dB(:)]))
    error("p2pRun:Settings", "kml_reliability and kml_mitigation_dB must be finite numbers.");
end
if s.kml_folder == ""
    s.kml_folder = s.rev_folder + "_kml";
end
s.kml_folder = full_path(s.kml_folder);
end

function s = check_part6(s)
% Both reliability and mitigation, or neither; part6_folder defaults to <rev_folder>_part6
given = [~isempty(s.part6_reliability), ~isempty(s.part6_mitigation_dB)];
if any(given) && ~all(given)
    error("p2pRun:Settings", "Part 6 needs part6_reliability and part6_mitigation_dB (or neither).");
end
if ~any(given)
    return
end
s.part6_zone_type = string(s.part6_zone_type);
if isempty(s.part6_zone_type) || ~all(ismember(s.part6_zone_type, ["radial", "radial_unfilled"]))
    error("p2pRun:Settings", "part6_zone_type must be ""radial"", ""radial_unfilled"", or both.");
end
for f = ["reliability", "mitigation_dB", "channels_mhz", "compare_dB", "range_mhz"]
    v = s.("part6_" + f);
    if ~isnumeric(v) || any(~isfinite(v(:)))
        error("p2pRun:Settings", "part6_%s must be finite numbers.", f);
    end
end
if any(s.part6_mitigation_dB < 0) || numel(s.part6_compare_dB) > 1 || any(s.part6_compare_dB <= 0)
    error("p2pRun:Settings", "part6_mitigation_dB can't be under 0, and part6_compare_dB must be one number over 0, or [].");
end
ch = s.part6_channels_mhz;
if size(ch, 2) == 2 && all(ch >= 7125, "all")                 % edges
    ok = all(ch(:, 2) > ch(:, 1)) && all(ch <= 7400, "all");
else                                                          % sizes
    ok = isvector(ch) && all(ch > 0 & ch <= 275) && numel(unique(ch)) == numel(ch);
end
if ~ok
    error("p2pRun:Settings", "part6_channels_mhz must be different channel sizes up to 275 MHz, for example [25 50 100], or rows of low and high edges inside 7125-7400 MHz.");
end
if ~isnumeric(s.part6_step_mhz) || ~isscalar(s.part6_step_mhz) || ~(s.part6_step_mhz > 0 && isfinite(s.part6_step_mhz))
    error("p2pRun:Settings", "part6_step_mhz must be one number over 0.");
end
v = s.part6_range_mhz;
if ~isempty(v) && (size(v, 2) ~= 2 || any(v(:, 2) <= v(:, 1)) || any(v < 7125 | v > 7400, "all"))
    error("p2pRun:Settings", "part6_range_mhz must be rows of low and high edges inside 7125-7400 MHz, or [].");
end
v = sortrows(s.part6_limits);
if ~isempty(v) && size(v, 2) == 3 && (v(1, 1) > 6000 || v(end, 2) < 9000 || any(v(2:end, 1) > v(1:end - 1, 2)))
    error("p2pRun:Settings", "part6_limits must cover every frequency outside the channels (for example, from -Inf to Inf) with no gap.");
end
if ~isnumeric(s.part6_limits) || ~(isempty(s.part6_limits) || size(s.part6_limits, 2) == 3)
    error("p2pRun:Settings", "part6_limits must be rows of low MHz, high MHz, and dBm/MHz.");
end
if s.part6_folder == ""
    s.part6_folder = s.rev_folder + "_part6";
end
s.part6_folder = full_path(s.part6_folder);
end

function T = write_zone_kml(s)
% Convex hull and concave KML files for every reliability and mitigation
[~, name] = fileparts(s.rev_folder);
sim = str2double(extractAfter(name, "Rev"));
args = sheet_args(s);
links = read_p2p_links_rev1([], s.workbook, args{:});
types = ["convex", "radial", "radial_unfilled"; "convex_hull", "concave", "concave_unfilled"];
rows = cell(0, 1);
for r = s.kml_reliability(:).'
    for m = s.kml_mitigation_dB(:).'
        for t = 1:size(types, 2)
            file = fullfile(s.kml_folder, "zones_" + compose("%g", r) + "pct_" + compose("%g", m) + "dB_" + types(2, t) + ".kml");
            out = p2p_zone_kml_rev1(s.rev_folder, sim, types(1, t), r, m, links, file);
            rows{end + 1, 1} = table(types(2, t), r, m, file, height(out), nnz(out.circle_1km), ...
                VariableNames=["zone_type", "reliability", "mitigation_dB", "file", "placemarks", "circles_1km"]); %#ok<AGROW> a few files
        end
    end
end
T = vertcat(rows{:});
end

function T = run_step5(s)
% Step 5 for every zone type, reliability, and mitigation, one folder each
[~, name] = fileparts(s.rev_folder);
sim = str2double(extractAfter(name, "Rev"));
[zt, rel, mi] = ndgrid(1:numel(s.step5_zone_type), 1:numel(s.step5_reliability), 1:numel(s.step5_mitigation_dB));
n = numel(zt);
rows = cell(n, 1);
for k = 1:n                          % a few combinations
    t = s.step5_zone_type(zt(k));
    r = s.step5_reliability(rel(k));
    m = s.step5_mitigation_dB(mi(k));
    folder = fullfile(s.step5_folder, t + "_" + compose("%g", r) + "pct_" + compose("%g", m) + "dB");
    zones = s5_read_rev_zones_rev1(s.rev_folder, sim, t, r, m);
    out = s5_population_rev1([], zones, folder);
    rows{k} = [table(t, r, m, folder, VariableNames=["zone_type", "reliability", "mitigation_dB", "folder"]), out.summary];
end
T = vertcat(rows{:});
end

function match = compare_step5(T, R)
% Every reference row must have a step 5 row with the same counts (exact)
cols = ["total_population", "encumbered_population", "exclusive_population", "overlap_population", ...
    "uncovered_population", "zones", "tracts_covered"];
match = height(R) == height(T);
for k = 1:height(R)
    row = T.zone_type == R.zone_type(k) & T.reliability == R.reliability(k) & T.mitigation_dB == R.mitigation_dB(k);
    if nnz(row) ~= 1 || ~isequal(T{row, cols}, R{k, cols})
        match = false;
        fprintf("Step 5 row differs: %s, %g%%, %g dB.\n", R.zone_type(k), R.reliability(k), R.mitigation_dB(k));
    end
end
end

function [s, ref_file, wb_sha] = read_handoff(s)
% Settings, workbook, and reference results from a handoff folder
h = full_path(s.handoff_folder);
settings_file = fullfile(h, "run_settings.csv");
if ~isfile(settings_file)
    error("p2pRun:Handoff", "%s has no run_settings.csv.", h);
end
x = dir(fullfile(h, "*.xlsx"));
x = x(~startsWith(string({x.name}), "~$"));
if numel(x) ~= 1
    error("p2pRun:Handoff", "%s must hold exactly one .xlsx workbook (found %d).", h, numel(x));
end
theirs = string(fullfile(h, x.name));
own_list = false;                    % a different links list with the handoff's settings (Nick, 2026-12-25)
locations = s.locations;
if s.workbook ~= ""
    if ~isfile(s.workbook)
        error("p2pRun:Settings", "workbook not found: %s", s.workbook);
    end
    own_list = file_sha256(s.workbook) ~= file_sha256(theirs);
end
if ~own_list
    s.workbook = theirs;
end
c = readcell(settings_file, Delimiter=",", TextType="string");   % readcell undoes the doubled quotes;
if size(c, 2) ~= 2 || ~isequal(string(c(1, :)), ["name", "value"])  % detectImportOptions misreads mixed rows
    error("p2pRun:Handoff", "run_settings.csv must have the columns name and value.");
end
t = table(string(c(2:end, 1)), string(c(2:end, 2)), VariableNames=["name", "value"]);
wb_sha = "";
tab = table_options();
tab.sha = strings(height(tab), 1);
for k = 1:height(t)                  % a few dozen rows
    name = t.name(k);
    v = decode_value(t.value(k));
    if startsWith(name, "csd.")
        s.cell_sim_data.(extractAfter(name, "csd.")) = v;
    elseif name == "workbook_sha256"
        wb_sha = string(v);
    elseif ismember(name, tab.option + "_sha256")
        tab.sha(tab.option + "_sha256" == name) = string(v);
    elseif ismember(name, optional_settings())
        if endsWith(name, ["zone_type", "_test"])   % one word reads as char
            v = string(v);
        end
        s.(name) = v;
    elseif ismember(name, ["pipeline_ref", "locations", "tf_plot"])
        s.(name) = string(v);
        if name == "tf_plot"
            s.tf_plot = logical(v);
        end
    elseif name == "tf_itm_dll" && logical(v) ~= logical(s.tf_itm_dll)
        fprintf("Note: the handoff run used tf_itm_dll = %d; this run uses %d, so path loss may differ slightly.\n", v, s.tf_itm_dll);
    end
end
if s.locations == "all"
    s.locations = "all";
end
if wb_sha == ""
    error("p2pRun:Handoff", "run_settings.csv has no workbook_sha256.");
end
for k = find(tab.sha ~= "").'         % the handoff's own copies of the tables (red team RT-09)
    f = string(fullfile(h, tab.file(k)));
    if ~isfile(f) || file_sha256(f) ~= tab.sha(k)
        error("p2pRun:Handoff", "%s in %s is missing or isn't the one run_settings.csv was made from (SHA-256 differs).", tab.file(k), h);
    end
    s.cell_sim_data.(tab.option(k)) = f;
end
if own_list
    s.locations = locations;
    wb_sha = "";
    ref_file = "";
    fprintf("Using the handoff's settings with a different links list: %s\n", s.workbook);
    return
end
ref_file = fullfile(h, "reference_summary.csv");
if ~isfile(ref_file)
    ref_file = "";
end
if isfile(fullfile(h, "reference_step5.csv"))
    s.step5_reference = string(fullfile(h, "reference_step5.csv"));
end
end

function write_handoff(s, pipeline_commit, wb_sha, summary, step5, inputs)
% Write the workbook, settings, and results that recreate this run
h = full_path(s.make_handoff);
if ~isfolder(h)
    mkdir(h);
end
copyfile(s.workbook, h);
names = ["pipeline_ref"; "workbook_sha256"; "locations"; "tf_itm_dll"; "tf_plot"];
values = [encode_value(pipeline_commit); encode_value(wb_sha); encode_value(s.locations); encode_value(double(s.tf_itm_dll)); ...
    encode_value(logical(s.tf_plot))];
f = string(fieldnames(s.cell_sim_data));
tab = table_options();
for k = 1:numel(f)                   % the cell_sim_data options this run used
    v = s.cell_sim_data.(f(k));
    j = find(tab.option == f(k));
    if ~isempty(j) && v ~= ""            % the other computer needs the table itself (red team RT-09)
        copyfile(v, fullfile(h, tab.file(j)));
        v = tab.file(j);
        if file_sha256(fullfile(h, v)) ~= inputs.(f(k) + "_sha256")   % red team CR-07
            error("p2pRun:Handoff", "%s changed during the run, so the handoff wouldn't match the results.", f(k));
        end
        names(end + 1, 1) = f(k) + "_sha256"; %#ok<AGROW>
        values(end + 1, 1) = encode_value(file_sha256(fullfile(h, v))); %#ok<AGROW>
    end
    names(end + 1, 1) = "csd." + f(k); %#ok<AGROW>
    values(end + 1, 1) = encode_value(v); %#ok<AGROW>
end
for name = optional_settings()       % step 5, KML files, part 4, and part 5, when they're on
    if ~isempty(s.(name)) || (ismember(name, ["part6_compare_dB", "part6_range_mhz"]) && ~isempty(s.part6_reliability))   % [] there means none
        names(end + 1, 1) = name; %#ok<AGROW>
        values(end + 1, 1) = encode_value(s.(name)); %#ok<AGROW>
    end
end
if ~isempty(step5)                   % step 5 results
    writetable(removevars(step5, "folder"), fullfile(h, "reference_step5.csv"));
end
writetable(table(names, values, VariableNames=["name", "value"]), fullfile(h, "run_settings.csv"), QuoteStrings="all");
writetable(summary, fullfile(h, "reference_summary.csv"));
end

function names = optional_settings()
% Settings of the steps after part 2 that a handoff carries
names = ["step5_zone_type", "step5_reliability", "step5_mitigation_dB", "kml_reliability", "kml_mitigation_dB", ...
    "part4_zone_type", "part4_reliability", "part4_mitigation_dB", "part4_ua_test", "zone_maps", "tf_part5", ...
    "part6_reliability", "part6_mitigation_dB", "part6_zone_type", "part6_channels_mhz", "part6_step_mhz", "part6_limits", "part6_compare_dB", "part6_range_mhz", "part6_ua_test", ...
    "part7_zone_type", "part7_reliability", "part7_mitigation_dB", "part7_ua_test", "part7_tract_test"];
end

function args = sheet_args(s)
% The workbook sheet, for the steps that read the links again
args = {};
if isfield(s.cell_sim_data, "sheet")
    args = {"sheet", string(s.cell_sim_data.sheet)};
end
end

function t = table_options()
% cell_sim_data options that name a file, and the file's name in a handoff
t = table(["fb_table"; "channel_table"], ["antenna_fb_table.csv"; "channel_table.csv"], VariableNames=["option", "file"]);
end

function t = encode_value(v)
% Numbers as "num:" + mat2str at 17 digits (exact, keeps shape and Inf,
% which JSON can't); everything else as "json:" + jsonencode
if isnumeric(v) && isempty(v)
    t = "num:[]";
elseif isnumeric(v)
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
        error("p2pRun:Handoff", "Can't read the number %s in run_settings.csv.", t);
    end
elseif startsWith(t, "json:")
    v = jsondecode(char(extractAfter(t, "json:")));
else
    error("p2pRun:Handoff", "Unknown value %s in run_settings.csv.", t);
end
end

% ------------------------------------------------------------------------
function p = full_path(p)
% Absolute path, from the current folder when the path is relative
p = string(p);
if ~startsWith(p, filesep) && ~(ispc && ~isempty(regexp(p, "^[A-Za-z]:", "once")))
    p = fullfile(pwd, p);
end
p = strip(p, "right", filesep);
end

function h = file_sha256(file)
% SHA-256 of the file, as hex
fid = fopen(file, "r");
if fid < 0
    error("p2pRun:Settings", "Can't read %s.", file);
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
