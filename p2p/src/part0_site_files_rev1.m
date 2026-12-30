function [names, rules] = part0_site_files_rev1(mode)
%PART0_SITE_FILES_REV1 The files Part 0 writes for each site, in one list.
%   [names, rules] = PART0_SITE_FILES_REV1(mode) returns the names (each file
%   is <label>_<name>.mat) and, for each, what it holds. The completion
%   marker, <label>_file_<sim>_grid_points_status.mat, isn't on the list:
%   its name holds the Rev number.
%   mode is base_stations (the default) or ue_grid for the aggregate, and
%   grid for single entry. The grid's optional files (rx_pattern,
%   reach_bound, land_filter, and the buffer cache) aren't on the list.
%   part0_base_stations_rev3 and part0_grid_site_rev1 write them, part0_is_current_rev1 and
%   check_rev_folder_ready_rev1 look for them, and part0_reset_part2_rev1
%   keeps them.
%
%   rules is a table: name, variable (the variable in the file), and
%   part2 (true when the old Part 2 loads the file).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    mode (1, 1) string {mustBeMember(mode, ["base_stations", "ue_grid", "grid"])} = "base_stations"
end
x = {
    "sim_inputs",             "part0_row",              false
    "base_protection_pts",    "base_protection_pts",    true
    "base_polygon",           "base_polygon",           true
    "sim_array_list_bs",      "sim_array_list_bs",      true
    "custom_antenna_pattern", "custom_antenna_pattern", true
    "dpa_threshold",          "dpa_threshold",          true
    "ant_beamwidth",          "ant_beamwidth",          true
    "min_ant_loss",           "min_ant_loss",           true
    "min_azimuth",            "min_azimuth",            true
    "max_azimuth",            "max_azimuth",            true
    "rx_pointing",            "rx_pointing",            false
    "tx_geometry",            "tx_geometry",            false
    };
if mode == "grid"
    x = {
        "sim_inputs",             "part0_row",              false
        "base_protection_pts",    "base_protection_pts",    true
        "base_polygon",           "base_polygon",           true
        "sim_array_list_bs",      "sim_array_list_bs",      true
        "custom_antenna_pattern", "custom_antenna_pattern", true
        "dpa_threshold",          "dpa_threshold",          true
        "azi_required_pathloss",  "azi_required_pathloss",  true
        "wider_keyhole",          "wider_keyhole",          true
        "site_spacing",           "site_spacing",           true
        };
end
rules = cell2table(x, VariableNames=["name", "variable", "part2"]);
names = rules.name.';
end
