function cols = cell_sim_data_columns_rev1(app)
%CELL_SIM_DATA_COLUMNS_REV1 The cell_sim_data columns, in order, with defaults.
%   cols = CELL_SIM_DATA_COLUMNS_REV1(app) returns a table with one row per
%   cell_sim_data column (PLAN.md, "cell_sim_data"):
%     name     column header (string)
%     default  value a blank cell takes (cell); see "source"
%     source   where the value comes from when the location leaves it blank:
%                "default"   the default column
%                "required"  no default; build_cell_sim_data_rev1 errors
%                "run"       the run value of the same name (columns 53 to 62)
%                "computed"  build_cell_sim_data_rev1 computes it
%
%   Columns 1 to 42 are the FSS_Neighborhood rev25 header, unchanged and in
%   the same order, so the Generic_Bugsplat parts (which find columns by
%   name) and the FSS_Neighborhood aggregate code both read the file.
%   Columns 43 to 75 are appended for single entry and the aggregate
%   analysis. New columns go only at the end.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
end

c = {
    % 1 to 42: FSS_Neighborhood init_sim_folder_FSS_neigh_rev25_fdr_github.m
    'data_label1',              [],     "required"
    'latitude',                 [],     "required"
    'longitude',                [],     "required"
    'rx_bw_mhz',                NaN,    "default"
    'rx_height',                [],     "required"
    'ant_hor_beamwidth',        NaN,    "default"
    'min_azimuth',              0,      "default"
    'max_azimuth',              0,      "default"
    'rx_ant_gain_mb',           NaN,    "default"
    'rx_nf',                    NaN,    "default"
    'in_ratio',                 NaN,    "default"
    'min_ant_loss',             0,      "default"
    'fdr_dB',                   NaN,    "default"
    'dpa_threshold',            NaN,    "computed"
    'required_pathloss',        NaN,    "computed"
    'base_protection_pts',      [],     "computed"
    'base_polygon',             [],     "computed"
    'gmf_num',                  NaN,    "default"
    'rx_lat',                   NaN,    "computed"
    'rx_lon',                   NaN,    "computed"
    'base_polyshape',           [],     "default"
    'ant_diamter_m',            NaN,    "default"
    'Sat_ID',                   NaN,    "default"
    'Noise_TempK',              NaN,    "default"
    'Ground_Elevation_m',       NaN,    "default"
    'Antenna_Pattern_Str',      '',     "default"
    'rx_if_bw_mhz',             NaN,    "default"
    'array_ant_pattern',        [],     "default"
    'TF_Custom_Ant_Pattern',    0,      "default"
    'X_POL_dB',                 0,      "default"
    'gs_azimuth',               0,      "default"
    'gs_elevation',             0,      "default"
    'tf_ant_square',            0,      "default"
    'second_in_ratio',          NaN,    "default"
    'second_mc_percentile',     NaN,    "default"
    'mc_percentile',            NaN,    "default"
    'dpa_second_threshold',     NaN,    "computed"
    'azimuth_step',             0,      "default"
    'tf_keyhole_ant',           0,      "default"
    'tf_ue_grid',               0,      "default"
    'ue_grid_km',               0,      "default"
    'ue_height_m',              0,      "default"
    % 43 to 52: single entry and the input workbook
    'second_required_pathloss', NaN,    "computed"
    'freq_mhz',                 NaN,    "computed"
    'input_hash',               '',     "computed"
    'location_name',            '',     "computed"
    'system_name',              '',     "default"
    'pattern_id',               '',     "default"
    'fdr_tx_mask_id',           '',     "default"
    'notes',                    '',     "default"
    'workbook_file',            '',     "default"
    'workbook_row',             NaN,    "default"
    % 53 to 62: run variables a location can override (blank = run value)
    'reliability',              [],     "run"
    'confidence',               [],     "run"
    'Tpol',                     [],     "run"
    'tx_height_m',              [],     "run"
    'bs_eirp_reductions',       [],     "run"
    'mitigation_dB',            [],     "run"
    'grid_spacing',             [],     "run"
    'sim_scale_factor',         [],     "run"
    'tf_clutter',               [],     "run"
    'max_itm_dist_km',          [],     "run"
    % 63 to 75: aggregate run variables, FSS_Neighborhood rev25 defaults
    'margin',                   0,      "default"
    'move_list_margin',         0,      "default"
    'agg_check_reliability',    NaN,    "computed"
    'move_list_reliability',    NaN,    "computed"
    'mc_size',                  1000,   "default"
    'sim_radius_km',            512,    "default"
    'tf_full_binary_search',    1,      "default"
    'min_binaray_spacing',      1,      "default"
    'tf_opt',                   1,      "default"
    'tf_full_turnoff',          0,      "default"
    'building_loss',            15,     "default"
    'deployment_percentage',    100,    "default"
    'maine_exception',          0,      "default"
    };
cols = table(string(c(:, 1)), c(:, 2), string(c(:, 3)), VariableNames=["name", "default", "source"]);
end
