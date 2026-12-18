function files = write_rev_folder_rev1(app, rev_folder, cell_sim_data, run)
%WRITE_REV_FOLDER_REV1 Write the Rev folder that the Generic_Bugsplat wrapper runs.
%   files = WRITE_REV_FOLDER_REV1(app, rev_folder, cell_sim_data, run)
%   creates rev_folder if needed and saves, one variable per .mat file named
%   after it, the files that
%   wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17 loads (the
%   generic_bugsplat_rev2_0 app calls that wrapper):
%     cell_sim_data.mat
%     FreqMHz, reliability, confidence, Tpol, grid_spacing, mitigation_dB,
%     tx_height_m, bs_eirp_reductions, sim_scale_factor, tf_clutter,
%     max_itm_dist_km, norm_aas_zero_elevation_data (.mat each)
%     tf_itm_dll.mat, when run has tf_itm_dll
%     Rev<sim_number>_array_dist_pl.mat, when run has array_dist_pl
%   norm_aas_zero_elevation_data defaults to a flat pattern: azimuth -180
%   to 180 in column 1 and zeros in columns 2 to 4 (rural, suburban,
%   urban), as the NSF and P2P init scripts save it.
%
%   rev_folder must end in Rev<sim_number> (for example ...\Rev109), the
%   name get_rev_folder_number reads. Each file is saved under a temporary
%   name in rev_folder, then renamed into place with an atomic move, so a
%   reader never sees a missing or partial file.
%
%   Output: files, the full paths written (string column).
%
%   Errors: single_entry:RevFolder (folder name, cell_sim_data layout,
%   missing run field).
%
%   Built-ins: mkdir, save, tempname, fullfile, java.nio.file.Files.move.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    rev_folder (1, 1) string
    cell_sim_data cell
    run (1, 1) struct
end

[~, leaf] = fileparts(strip(rev_folder, "right", filesep));
tok = regexp(leaf, "^Rev(\d+)$", "tokens", "once");
if isempty(tok)
    error("single_entry:RevFolder", "rev_folder must end in Rev<number>, not ""%s"".", leaf);
end
sim_number = str2double(tok{1});
if size(cell_sim_data, 1) < 2 || ~strcmp(cell_sim_data{1, 1}, 'data_label1')
    error("single_entry:RevFolder", "cell_sim_data needs a header row starting with data_label1 and at least one location.");
end

names = ["FreqMHz", "reliability", "confidence", "Tpol", "grid_spacing", "mitigation_dB", ...
    "tx_height_m", "bs_eirp_reductions", "sim_scale_factor", "tf_clutter", "max_itm_dist_km"];
miss = names(~isfield(run, names));
if ~isempty(miss)
    error("single_entry:RevFolder", "run has no field %s.", strjoin(miss, ", "));
end
if ~isfield(run, "norm_aas_zero_elevation_data")
    run.norm_aas_zero_elevation_data = [(-180:180).', zeros(361, 3)];
end
names = [names, "norm_aas_zero_elevation_data"];
if isfield(run, "tf_itm_dll")
    names = [names, "tf_itm_dll"];
end

if ~isfolder(rev_folder)
    mkdir(rev_folder);
end
files = strings(0, 1);
files(end + 1) = save_one(rev_folder, "cell_sim_data.mat", "cell_sim_data", cell_sim_data);
for name = names
    files(end + 1) = save_one(rev_folder, name + ".mat", name, run.(name)); %#ok<AGROW>
end
if isfield(run, "array_dist_pl")
    files(end + 1) = save_one(rev_folder, "Rev" + sim_number + "_array_dist_pl.mat", "array_dist_pl", run.array_dist_pl);
end
end

function file = save_one(folder, file_name, var_name, value)
% Save one variable under its own name: write a temporary file in the same
% folder, then rename it into place. movefile deletes then copies, so a
% server reading the folder could see the file missing; the Java move with
% ATOMIC_MOVE replaces it in one step (matlab-builtin-first skill).
file = fullfile(folder, file_name);
s.(var_name) = value;
tmp = tempname(folder) + ".mat";
save(tmp, "-struct", "s");
if usejava("jvm")
    opt = javaArray("java.nio.file.CopyOption", 2);
    opt(1) = java.nio.file.StandardCopyOption.REPLACE_EXISTING;
    opt(2) = java.nio.file.StandardCopyOption.ATOMIC_MOVE;
    java.nio.file.Files.move(java.io.File(tmp).toPath(), java.io.File(file).toPath(), opt);
else
    movefile(tmp, file, "f");   % no JVM (matlab -nojvm): not atomic
end
end
