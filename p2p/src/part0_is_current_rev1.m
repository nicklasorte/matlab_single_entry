function [tf, why] = part0_is_current_rev1(app, rev_folder, label, row, part0_rev, code_sha, inputs_sha, mode, header)
%PART0_IS_CURRENT_REV1 True when Part 0 already finished a site for the inputs as they are now.
%   [tf, why] = PART0_IS_CURRENT_REV1(app, rev_folder, label, row, part0_rev)
%   is true when, in <rev_folder>/<label>:
%     - the completion marker is there. Part 0 deletes it first and writes
%       it last, so its date doesn't matter
%     - _sim_inputs.mat holds the same cell_sim_data row (part0_row). The
%       row holds the tower file's SHA-256, so a changed tower file is a
%       changed row
%     - it holds the same Part 0 revision (part0_rev)
%     - it holds the same code hash (code_sha, part0_code_sha256_rev1).
%       Leave code_sha out to skip this check
%     - it holds the same hash of what the row doesn't hold (inputs_sha).
%       Handsets: the grid's points (part0_ue_grid_rev1), so new terrain
%       tiles or another US boundary file count. Single entry's grid: the
%       area-mode table, the Rev folder's run inputs, and the point filter.
%       Towers: the tower table and pattern
%     - it holds the same column names (header, optional): a corrected name
%       can change what a value means
%     - every file Part 0 writes for the site in this mode loads and holds
%       its variable (part0_site_files_rev1)
%   Part 0 then skips the site. A finished site is never touched, so a
%   server in Part 1 keeps the marker it needs. why says what differs, ""
%   when tf is true.
%
%   Inputs
%     rev_folder  the Rev folder, ending in Rev<number>
%     label       the site's data_label1
%     row         the site's row of cell_sim_data (1-by-M cell)
%     part0_rev   the revision the caller writes, for example
%                 'part0_base_stations_rev3'
%
%   It only reads. A file that won't load counts as not current.
%
%   Built-ins: isfile, dir, load, isequaln.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    rev_folder (1, 1) string
    label (1, 1) string
    row (1, :) cell
    part0_rev (1, 1) string
    code_sha (1, 1) string = ""
    inputs_sha (1, 1) string = ""
    mode (1, 1) string = "base_stations"
    header (1, :) string = strings(1, 0)
end
tf = false;
rev_folder = strip(rev_folder, "right", filesep);
[~, leaf] = fileparts(rev_folder);
sim_number = extractAfter(string(leaf), "Rev");
folder = fullfile(rev_folder, label);
path_of = @(name) fullfile(folder, label + "_" + name + ".mat");
marker = path_of("file_" + sim_number + "_grid_points_status");
inputs = path_of("sim_inputs");
if ~isfile(marker)
    why = "no completion marker";
    return
elseif ~isfile(inputs)
    why = "no _sim_inputs.mat";
    return
end
try
    saved = load(inputs);
catch
    why = "_sim_inputs.mat won't load";
    return
end
if ~isfield(saved, "part0_rev") || ~isequal(string(saved.part0_rev), part0_rev)
    why = "another Part 0 revision";
elseif ~isfield(saved, "part0_row") || ~isequaln(saved.part0_row, row)
    why = "the site's row or the tower file changed";
elseif ~isempty(header) && (~isfield(saved, "part0_header") || ~isequal(string(saved.part0_header), header))
    why = "the column names changed";
elseif code_sha ~= "" && (~isfield(saved, "part0_code_sha256") || string(saved.part0_code_sha256) ~= code_sha)
    why = "the code changed";
elseif inputs_sha ~= "" && saved_inputs_sha(saved) ~= inputs_sha
    switch mode
        case "grid", why = "the area-mode table, the Rev folder's run inputs, or the point filter changed";
        case "ue_grid", why = "the handset grid changed";
        otherwise, why = "the tower table or the tower pattern changed";
    end
else
    [names, rules] = part0_site_files_rev1(mode);
    lost = names(~isfile(path_of(names)));
    why = "";
    if ~isempty(lost)
        why = "missing " + strjoin("_" + lost + ".mat", ", ");
        return
    end
    for k = 1:height(rules)
        try
            ok = isfield(load(path_of(rules.name(k))), rules.variable(k));
        catch
            ok = false;
        end
        if ~ok
            why = "_" + rules.name(k) + ".mat is damaged";
            return
        end
    end
    tf = true;
end
end

function h = saved_inputs_sha(saved)
% The input hash in the saved file, or "" when it has none
h = "";
if isfield(saved, "ue_grid")
    h = string(saved.ue_grid.sha256);
elseif isfield(saved, "grid_inputs_sha256")
    h = string(saved.grid_inputs_sha256);
elseif isfield(saved, "part0_inputs_sha256")
    h = string(saved.part0_inputs_sha256);
end
end
