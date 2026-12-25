function rows = p2p_rev_receivers_rev1(rev_folders, stage, opts)
%P2P_REV_RECEIVERS_REV1 The receivers of one or more Rev folders, each from the folder that finished it.
%   rows = P2P_REV_RECEIVERS_REV1(rev_folders, stage)
%     rev_folders  one Rev<number> folder, or the list that together holds a run
%     stage        "zones" (part 2 finished) or "path loss" (part 1 finished)
%     tf_finished_only  name-value, default false: leave out unfinished receivers
%                  instead of stopping
%   Returns a table: label, latitude, longitude, rev_folder, sim, csd (cell:
%   cell_sim_data's header and the receiver's row), file (the stage's file).
%   rows.Properties.UserData.unfinished counts the receivers left out.
%
%   Errors: p2p:Step5Inputs, for a folder that isn't a Rev folder, a receiver
%   listed twice in one, finished in no folder or in two, or listed in two folders
%   with different values in the columns that both have. input_hash isn't compared: it
%   covers every column, so a column that only one folder has changes it.
%
%   Built-ins: ismember, isequaln, isfile.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folders (:, 1) string {mustBeFolder, mustBeNonempty}
    stage (1, 1) string {mustBeMember(stage, ["zones", "path loss"])}
    opts.tf_finished_only (1, 1) logical = false
end
suffix = "_zones.mat";
part = "part 2 zones file (run part 2 first)";
if stage == "path loss"
    suffix = "_dll_status.mat";
    part = "part 1 marker (run part 1 first)";
end
sims = zeros(numel(rev_folders), 1);
rev_folders = strip(rev_folders, "right", filesep);
F = numel(rev_folders);
rows = table(strings(0, 1), zeros(0, 1), zeros(0, 1), VariableNames=["label", "latitude", "longitude"]);
kept = cell(0, 2);                                            % header and row of each receiver, to compare folders
files = strings(0, F);
csds = cell(0, F);                                            % each folder's own row, for part 0's row check
for f = 1:F                                                   % a few folders
    [~, name] = fileparts(rev_folders(f));
    sim = str2double(extractAfter(name, "Rev"));
    sims(f) = sim;
    file = fullfile(rev_folders(f), "cell_sim_data.mat");
    if ~startsWith(name, "Rev") || ~isfinite(sim) || ~isfile(file)
        error("p2p:Step5Inputs", "%s isn't a Rev<number> folder with cell_sim_data.mat.", rev_folders(f));
    end
    csd = load(file, "cell_sim_data").cell_sim_data;
    header = string(csd(1, :));
    [ok, col] = ismember(["data_label1", "latitude", "longitude"], header);
    if ~all(ok)
        error("p2p:Step5Inputs", "cell_sim_data in %s needs data_label1, latitude, and longitude.", rev_folders(f));
    end
    label = string(csd(2:end, col(1)));
    if numel(unique(label)) ~= numel(label)
        error("p2p:Step5Inputs", "cell_sim_data in %s lists a receiver more than once.", rev_folders(f));
    end
    [again, at] = ismember(label, rows.label);
    for k = find(again).'                                     % normally the few that were run again
        [shared, a, b] = intersect(kept{at(k), 1}, header);
        a(shared == "input_hash") = [];
        b(shared == "input_hash") = [];
        if ~isequaln(kept{at(k), 2}(a), csd(k + 1, b))
            error("p2p:Step5Inputs", "A receiver is in two Rev folders with different settings (row %d of %s).", k, rev_folders(f));
        end
    end
    new = find(~again);
    rows = [rows; table(label(new), cell2mat(csd(new + 1, col(2))), cell2mat(csd(new + 1, col(3))), ...
        VariableNames=rows.Properties.VariableNames)]; %#ok<AGROW>
    kept = [kept; repmat({header}, numel(new), 1), num2cell(csd(new + 1, :), 2)]; %#ok<AGROW>
    files(end + 1:height(rows), :) = "";
    [~, at] = ismember(label, rows.label);
    csds(at, f) = cellfun(@(r) [csd(1, :); r], num2cell(csd(2:end, :), 2), UniformOutput=false);
    files(at, f) = fullfile(rev_folders(f), label, label + "_ITM_" + sim + suffix);
end
have = isfile(files) & files ~= "";
count = sum(have, 2);
if any(count > 1) || (any(count == 0) && ~opts.tf_finished_only)
    error("p2p:Step5Inputs", "%d receiver(s) have no %s, and %d have one in two folders.", nnz(count == 0), part, nnz(count > 1));
end
[~, source] = max(have, [], 2);
rows.rev_folder = rev_folders(source);
rows.sim = sims(source);
pick = sub2ind(size(files), (1:height(rows)).', source);
rows.csd = csds(pick);
rows.file = files(pick);
rows = rows(count == 1, :);
rows.Properties.UserData.unfinished = nnz(count == 0);
end
