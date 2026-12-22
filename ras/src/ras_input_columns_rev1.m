function c = ras_input_columns_rev1()
%RAS_INPUT_COLUMNS_REV1 Every input in the radio astronomy workbook, in one list.
%   c = RAS_INPUT_COLUMNS_REV1() returns a table, one row per input:
%     sheet, name, type ("number", "list", "label", "text", "yesno"),
%     required, default (used for a blank optional cell), min, max, unit, help
%   The reader (read_ras_workbook_rev1) and the template maker
%   (make_ras_template_rev1) both use it, so they can't drift apart.
%   Study values (tower height, EIRP, protection levels, sites) have no
%   default: a blank cell there is an error.
%
%   DRAFT//PRE-DECISIONAL.

x = {
    % sheet      name                type      req    default  min    max    unit             help
    "Run",       "FreqMHz",          "number", true,  NaN,     1000,  20000, "MHz",           "Center frequency"
    "Run",       "bs_bw_mhz",        "number", true,  NaN,     1e-3,  1000,  "MHz",           "Bandwidth of the EIRP and the threshold"
    "Run",       "rx_temp_k",        "number", true,  NaN,     1,     1e4,   "K",             "Telescope system noise temperature; sets only the reported I/N"
    "Run",       "bs_eirp_dbm",      "number", true,  NaN,     -100,  150,   "dBm",           "EIRP toward the telescope, one tower, in bs_bw_mhz"
    "Run",       "tx_height_m",      "number", true,  NaN,     0.5,   3000,  "m",             "Tower antenna height above ground"
    "Run",       "reliability",      "list",   true,  NaN,     0.1,   99.9,  "%",             "ITM time percentage(s), for example 2 50"
    "Run",       "confidence",       "number", false, 50,      0.1,   99.9,  "%",             "ITM confidence"
    "Run",       "Tpol",             "number", false, 1,       0,     1,     "",              "ITM polarization: 0 horizontal, 1 vertical"
    "Run",       "grid_spacing_km",  "number", true,  NaN,     0.05,  100,   "km",            "Distance between simulated towers; made finer when it is more than max_radius_km/15"
    "Run",       "max_radius_km",    "number", true,  NaN,     2,     1900,  "km",            "Search radius around each site"
    "Run",       "main_beam_points", "yesno",  false, 0,       0,     1,     "",              "yes adds the extra grid points within 3 degrees of north that a narrow main beam needs; no for a telescope"
    "Run",       "mitigation_dB",    "list",   false, 0,       0,     200,   "dB",            "EIRP reductions; one zone for each"
    "Run",       "tf_clutter",       "number", false, 0,       0,     1,     "",              "1 adds ITU-R P.2108 clutter at the tower"
    "Run",       "land_only",        "yesno",  false, 1,       0,     1,     "",              "yes drops simulated towers that fall in the sea"
    "Locations", "data_label1",      "label",  true,  NaN,     NaN,   NaN,   "",              "Site ID: letters, digits, - and _ only"
    "Locations", "location_name",    "text",   false, NaN,     NaN,   NaN,   "",              "Site name for the tables and KML files"
    "Locations", "run",              "yesno",  true,  NaN,     0,     1,     "",              "yes runs this site"
    "Locations", "latitude",         "number", true,  NaN,     -90,   90,    "degrees",       "WGS84, north positive"
    "Locations", "longitude",        "number", true,  NaN,     -180,  180,   "degrees",       "WGS84, east positive"
    "Locations", "rx_height_m",      "number", true,  NaN,     0.5,   3000,  "m",             "Telescope height above ground"
    "Locations", "rx_ant_gain_dbi",  "number", true,  NaN,     -50,   100,   "dBi",           "Telescope gain toward the tower"
    "Locations", "bs_eirp_dbm",      "number", false, NaN,     -100,  150,   "dBm",           "Overrides Run for this site"
    "Locations", "grid_spacing_km",  "number", false, NaN,     0.05,  100,   "km",            "Overrides Run for this site"
    "Locations", "notes",            "text",   false, NaN,     NaN,   NaN,   "",              "Not used in the calculation"
    "Points",    "data_label1",      "label",  true,  NaN,     NaN,   NaN,   "",              "Site ID on Locations"
    "Points",    "latitude",         "number", true,  NaN,     -90,   90,    "degrees",       "WGS84, one antenna per row"
    "Points",    "longitude",        "number", true,  NaN,     -180,  180,   "degrees",       "WGS84"
    "Points",    "rx_height_m",      "number", true,  NaN,     0.5,   3000,  "m",             "Antenna height above ground"
    "Levels",    "level_name",       "label",  true,  NaN,     NaN,   NaN,   "",              "Name for the tables and file names"
    "Levels",    "spfd_dbw_m2_hz",   "number", true,  NaN,     -400,  0,     "dB(W/(m2 Hz))", "Spectral power flux density limit, as published"
    "Levels",    "offset_below_dB",  "number", false, 0,       -100,  100,   "dB",            "Protect to this many dB below the limit (negative: above it)"
    "Places",    "data_label1",      "label",  true,  NaN,     NaN,   NaN,   "",              "Site ID on Locations"
    "Places",    "place_name",       "text",   true,  NaN,     NaN,   NaN,   "",              "Town or tower location"
    "Places",    "latitude",         "number", true,  NaN,     -90,   90,    "degrees",       "WGS84"
    "Places",    "longitude",        "number", true,  NaN,     -180,  180,   "degrees",       "WGS84"
    };
c = cell2table(x, VariableNames=["sheet", "name", "type", "required", "default", "min", "max", "unit", "help"]);
end
