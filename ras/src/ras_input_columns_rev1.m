function c = ras_input_columns_rev1()
%RAS_INPUT_COLUMNS_REV1 Every input in the radio astronomy workbook, in one list.
%   c = RAS_INPUT_COLUMNS_REV1() returns a table, one row per input:
%     sheet, name, type ("number", "list", "label", "text", "yesno", "choice"),
%     required, default (used for a blank optional cell; for a choice, the
%     position of the default word), min, max, unit, help,
%     choices (the words a choice takes, separated by spaces),
%     if_blank (what a blank cell means, where the default doesn't say it)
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
    "Run",       "bs_eirp_dbm",      "number", false, NaN,     -100,  150,   "dBm",           "EIRP toward the telescope, one tower, in bs_bw_mhz"
    "Run",       "tx_height_m",      "number", false, NaN,     0.5,   3000,  "m",             "Tower antenna height above ground"
    "Run",       "reliability",      "list",   true,  NaN,     0.1,   99.9,  "%",             "ITM time percentage(s), for example 2 50"
    "Run",       "confidence",       "number", false, 50,      0.1,   99.9,  "%",             "ITM confidence"
    "Run",       "Tpol",             "number", false, 1,       0,     1,     "",              "ITM polarization: 0 horizontal, 1 vertical"
    "Run",       "grid_spacing_km",  "number", true,  NaN,     0.05,  100,   "km",            "Distance between simulated towers; made finer when it is more than max_radius_km/15"
    "Run",       "max_radius_km",    "number", false, NaN,     2,     1900,  "km",            "Search radius around each site"
    "Run",       "main_beam_points", "yesno",  false, 0,       0,     1,     "",              "yes adds the extra grid points within 3 degrees of north that a narrow main beam needs; no for a telescope"
    "Run",       "mitigation_dB",    "list",   false, 0,       0,     200,   "dB",            "EIRP reductions; one zone for each"
    "Run",       "tf_clutter",       "number", false, 0,       0,     1,     "",              "1 adds ITU-R P.2108 clutter at the tower"
    "Run",       "land_only",        "yesno",  false, 1,       0,     1,     "",              "yes drops simulated towers that fall in the sea"
    "Run",       "tower_model",      "choice", false, 1,       NaN,   NaN,   "",              "fixed uses bs_eirp_dbm; imt_matlab takes the EIRP toward the horizon from the 5G base station model in imt-matlab"
    "Run",       "bs_environment",   "choice", false, NaN,     NaN,   NaN,   "",              "imt_matlab: base station deployment, which sets the antenna height and cell radius"
    "Run",       "eirp_density_dbm_mhz", "list", false, NaN,   -100,  100,   "dBm/MHz",       "imt_matlab: peak EIRP density of one sector; each value in a list gets its own zones"
    "Run",       "activity_factor",  "number", false, 1,       1e-3,  1,     "",              "imt_matlab: share of the time the base station transmits; lowers the average EIRP only"
    "Run",       "num_mc",           "number", false, 2000,    10,    1e5,   "",              "imt_matlab: random draws of user locations"
    "Run",       "seed",             "number", false, 1,       0,     4294967295, "",         "imt_matlab: random number seed"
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
c.choices(:) = "";
c.choices(c.name == "tower_model") = "fixed imt_matlab";
c.choices(c.name == "bs_environment") = "urban suburban";
c.if_blank(:) = "";
run = c.sheet == "Run";
c.if_blank(run & c.name == "bs_eirp_dbm") = "not allowed for fixed; required blank for imt_matlab";
c.if_blank(run & c.name == "tx_height_m") = "not allowed for fixed; imt_matlab uses the model's height";
c.if_blank(run & c.name == "max_radius_km") = "sized from ITM area mode (smooth earth)";
c.if_blank(run & ismember(c.name, ["bs_environment", "eirp_density_dbm_mhz"])) = "not allowed for imt_matlab; required blank for fixed";
end
