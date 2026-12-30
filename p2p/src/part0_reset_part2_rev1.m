function deleted = part0_reset_part2_rev1(app, rev_folder, label)
%PART0_RESET_PART2_REV1 Delete a site's Part 2 results when Part 0 recomputes it.
%   deleted = PART0_RESET_PART2_REV1(app, rev_folder, label) deletes, in
%   <rev_folder>/<label>, every file that Part 0 and Part 1 don't write, and
%   returns their names. Changed inputs clear old results: the old Part 2
%   names its saved results by distance and iteration count only, so it
%   would reuse a result made from the old towers.
%
%   Kept
%     Part 0   the files of part0_site_files_rev1, the completion marker,
%              <label>_part0_claim.txt, and <label>_part0_error.mat
%     Part 1   ITM_pathloss_*, ITM_prop_mode_*, P2108_clutter_loss_*, and
%              <label>_ITM_<sim>_part1_inputs.mat, _dll_status.mat, and
%              _error.mat. Part 1 checks its own inputs and replaces these
%              itself when they are out of date
%     Folders  every subfolder (Part 1's path loss cache)
%     Temporary files of a save in progress (*.part.mat, .tmp_*)
%   Everything else in the site folder is taken for a Part 2 result: keep
%   nothing of your own in a site folder.
%
%   It also sets the site's entry to 0 in each of the old Part 2's status
%   files in the Rev folder (cell_*_<sim>_Neighborhood_status.mat) and in
%   its table of distances (cell_neighborhood_data*_<sim>.mat), so Part 2
%   runs the site again and reports the new distance. Don't run Part 0 while Part 2 is running.
%
%   Errors: agg:Part0 (a file that can't be deleted).
%
%   Library: part0_site_files_rev1, save_atomic_rev1. Built-ins: dir,
%   delete, startsWith, endsWith.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    rev_folder (1, 1) string {mustBeFolder}
    label (1, 1) string
end
rev_folder = strip(rev_folder, "right", filesep);
[~, leaf] = fileparts(rev_folder);
sim_number = extractAfter(string(leaf), "Rev");
folder = part0_site_folder_rev1(rev_folder, label);     % stops at a link: files are deleted here
deleted = strings(0, 1);
if ~isfolder(folder)
    return
end
d = dir(folder);
names = string({d(~[d.isdir]).name}).';
tag = label + "_ITM_" + sim_number;
keep = ismember(names, [label + "_" + part0_site_files_rev1().' + ".mat"; ...
    label + "_file_" + sim_number + "_grid_points_status.mat"; label + "_part0_claim.txt"; label + "_part0_error.mat"; ...
    tag + ["_part1_inputs.mat"; "_dll_status.mat"; "_error.mat"]]) ...
    | (startsWith(names, ["ITM_pathloss_", "ITM_prop_mode_", "P2108_clutter_loss_"]) & endsWith(names, "_" + sim_number + "_" + label + ".mat")) ...
    | endsWith(names, ".part.mat") | startsWith(names, ".");
deleted = names(~keep);
for name = deleted.'
    file = fullfile(folder, name);
    delete(file);
    if isfile(file)
        error("agg:Part0", "Part 0 couldn't delete the old Part 2 result %s.", file);
    end
end

% The old Part 2's status list: the site isn't done any more
s = [dir(fullfile(rev_folder, "cell_*_" + sim_number + "_Neighborhood_status.mat")); ...
    dir(fullfile(rev_folder, "cell_neighborhood_data*_" + sim_number + ".mat"))];
for k = 1:numel(s)
    file = fullfile(rev_folder, s(k).name);
    try
        cell_status = load(file, "cell_status").cell_status;
    catch
        continue                                   % unreadable: Part 2 rebuilds it
    end
    row = find(string(cell_status(:, 1)) == label);
    if ~isempty(row) && any(cell2mat(cell_status(row, 2)) ~= 0)
        cell_status(row, 2) = {0};
        save_atomic_rev1(file, struct(cell_status={cell_status}));
    end
end
end
