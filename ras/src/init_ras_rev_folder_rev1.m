function files = init_ras_rev_folder_rev1(app, workbook, rev_folder, opts)
%INIT_RAS_REV_FOLDER_REV1 Build a Rev folder from the radio astronomy workbook.
%   files = INIT_RAS_REV_FOLDER_REV1(app, workbook, rev_folder) reads the
%   workbook, builds cell_sim_data, and writes the Rev folder:
%     what write_rev_folder_rev1 writes (cell_sim_data and the run values)
%     ras_inputs.mat   the workbook as read, with the tower and search radius
%                      filled in (ras_inputs), and the zone cases
%     zone_cases.csv   which level, EIRP case, and mitigation each offset
%                      stands for
%     bs_eirp_by_azimuth.csv   for tower_model imt_matlab, the base station's
%                      mean EIRP at the horizon by azimuth
%
%   Name-value options
%     locations  "all" (default: every site with run = yes), or data_label1
%                values to run instead, whatever their run cell says
%
%   Errors: ras:Workbook, ras:Locations, ras:Threshold.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    workbook (1, 1) string {mustBeFile}
    rev_folder (1, 1) string
    opts.locations string = "all"
end
in = read_ras_workbook_rev1(app, workbook);
if ~isequal(opts.locations, "all")
    lost = setdiff(opts.locations, in.Locations.data_label1);
    if ~isempty(lost)
        error("ras:Locations", "Not on the Locations sheet: %s.", strjoin(lost, ", "));
    end
    in.Locations.run = double(ismember(in.Locations.data_label1, opts.locations));
end
[cell_sim_data, run, cases, in] = ras_cell_sim_data_rev1(app, in);
files = write_rev_folder_rev1(app, rev_folder, cell_sim_data, run);
ras_inputs = in;
files(end + 1) = fullfile(rev_folder, "ras_inputs.mat");
save(files(end), "ras_inputs", "cases");
files(end + 1) = fullfile(rev_folder, "zone_cases.csv");
writetable(cases, files(end));
if height(in.BsByAzimuth) > 0
    files(end + 1) = fullfile(rev_folder, "bs_eirp_by_azimuth.csv");
    writetable(in.BsByAzimuth, files(end));
end
end
