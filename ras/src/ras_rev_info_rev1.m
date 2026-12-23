function [labels, names, sim_number, cases, in, cell_sim_data] = ras_rev_info_rev1(rev_folder)
%RAS_REV_INFO_REV1 What a radio astronomy Rev folder was built from.
%   [labels, names, sim_number, cases, in, cell_sim_data] =
%       RAS_REV_INFO_REV1(rev_folder)
%   returns the site IDs and names (the ID where the name is blank), the
%   number in Rev<number>, the zone cases (ras_cell_sim_data_rev1), the
%   workbook as read, and cell_sim_data.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folder (1, 1) string {mustBeFolder}
end
rev_folder = strip(rev_folder, "right", filesep);
[~, leaf] = fileparts(rev_folder);
sim_number = str2double(extractAfter(leaf, "Rev"));
file = fullfile(rev_folder, "ras_inputs.mat");
if ~isfile(file) || isnan(sim_number)
    error("ras:RevFolder", "%s isn't a radio astronomy Rev folder.", rev_folder);
end
s = load(file, "ras_inputs", "cases");
in = s.ras_inputs;
cases = s.cases;
cell_sim_data = load(fullfile(rev_folder, "cell_sim_data.mat")).cell_sim_data;
labels = string(cell_sim_data(2:end, matches(string(cell_sim_data(1, :)), "data_label1")));
names = string(cell_sim_data(2:end, matches(string(cell_sim_data(1, :)), "location_name")));
end
