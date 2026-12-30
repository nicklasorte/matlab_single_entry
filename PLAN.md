# matlab_single_entry: plan

DRAFT//PRE-DECISIONAL. Rev 1, December 9, 2026. Status: the reused code is in
`lib/` and `data/`, the linked repositories are in `ext/`, and
`setup_single_entry_rev1` sets the path. The new code (init, wrapper,
server-safe revisions, app) starts at M1.

This repository holds the single-entry coordination-zone code in MATLAB. It
follows the Generic_Bugsplat framework that
[7GHz_NSF_RadioAstro](https://github.com/nicklasorte/7GHz_NSF_RadioAstro)
uses. It computes path loss with
[matlab_itm](https://github.com/nicklasorte/matlab_itm). The code compiles to
an app that runs on servers with the free MATLAB Runtime: each server points
at one shared `rev_folder` and works until every location is done.

## Goal

1. On a desktop, an init script reads an Excel workbook that holds all the
   run's data ([Input workbook](#input-workbook)) and writes a
   `Rev<sim_number>` folder: `cell_sim_data.mat`, one `.mat` file per run
   variable, and one subfolder per location. This works the way
   `init_sim_folders_run_NSF_7ghz_rev1.m` works today.
1. On one or more servers, the compiled app takes `rev_folder` and the
   Generic_Bugsplat flags, then claims a location folder no other server
   has, runs it, marks it done, and moves on.
1. When every folder is done, one server merges the results into tables,
   zone polygons, KML files, and maps.

The app never waits for a key press. A crashed server loses only the folder
it was on, and a rerun picks up where the last run stopped.

## Reuse first

Nick's existing functions do almost all of this already. The rule for this
repository: copy the existing function into `lib/` unchanged and call it; write a
new revision here only where the existing one can't run unattended on a
server. SEADLib stays available behind a flag (`tf_itm_dll`). A static trace from the rev17 wrapper and the NSF
init script reaches 84 functions in five repositories
([docs/function_inventory.md](docs/function_inventory.md)):

| Plan | Functions | Examples |
|---|---|---|
| Reuse as is, copied into `lib/` (8 of them plots that need an offline basemap check; 2 used only with `tf_itm_dll` = 1) | 59 | `persistent_var_exist_with_corruption`, `load_data_*`, `start_parpool_poolsize_app`, `nearestpoint_app`, `geo_buffer_azi_rev1`, `horizontal_antenna_loss_app`, `calc_antenna_f1245_rev1`, `polymerge_multi_miti_rev1`, `pea_impact_overlap_xor_2020_rev2`, `zone_pea_list_rev1`, the plot functions |
| Reuse the logic; a server-safe next revision here that changes only the flagged lines | 13 | `part0_grid_pts_azi_pathloss_folders_rev10_custant` to `_rev11`, `part1_calc_pathloss_clutter2108_dist_max64_rev14` to `_rev15`, `part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev14` to `_rev15`, `checkout_cell_status_rev1` to `_rev2`, `server_status_rev2` to `_rev3` |
| Kept, with matlab_itm as the default: `tf_itm_dll` picks one | 2 | `ITMP2P_mechanism_rev4_embed_height` (SEADLib) or `itm_p2p_mechanism_rev1`; `itm_area_dist_array_sea_rev2` (SEADLib) or `itm_area_rev1` |
| Not used in rev 1 | 4 | TIREM and P.2001 mechanisms, `check_tirem_rev1`, `matlab_longley_rice_angles_rev2` |
| Superseded by a newer revision on the chain | 4 | wrapper rev16, part0 rev7, part1 rev13, scrap rev9 |
| Patterns for the two new entry points | 2 | NSF init script, rev17 wrapper |

"Flagged" means a `pause` that waits for a key, a `cd`, a hard-coded
`C:\` or `Z:\` path, `getenv('COMPUTERNAME')` (empty on Linux), or a path
split on `\`. The new revision keeps the original's name with the next
`_revN`, its inputs and outputs, and its variable names, so a diff against
the original shows only those lines.

The trace follows names that appear in code; a function reached only
through a string (`feval`, a callback) doesn't show. M0 reruns the trace
in MATLAB with `matlab.codetools.requiredFilesAndProducts`, which also
lists the toolboxes the compiled app needs.

Nine functions have copies in more than one repository that differ (for
example `check_rev_folders`, `disp_progress`, `server_status_rev2`,
`ParForWaitbarCreateMH_time`). The full git history shows Basic_Functions
has the most recent commit for all nine, so `lib/` holds those copies
(`data/SOURCES.md`).

## What "single entry" means here

Single entry is one base station at a time, not the aggregate. For each
base station grid point, the code asks one question: does this base station
alone exceed the protection threshold at any protection point of the
location? The zone is the set of grid points where the answer is yes, one
zone per entry in `mitigation_dB`. This is the calculation Generic_Bugsplat
already does (the "bugsplat"). The aggregate move-list analysis stays in
General_Movelist.

## Sources read

| Source | Commit | Used for |
|---|---|---|
| `nicklasorte/Generic_Bugsplat`: `wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17.m`, `wrapper_bugsplat_create_folders_rev11.m`, `part0_grid_pts_azi_pathloss_folders_rev10_custant.m`, `part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev14.m`, `scrap_data_pop_geo_id_pea_ua_2023_rev12_zone.m`, `check_rev_folders.m`, `initialize_or_load_generic_status_rev1.m` | `2b6caf4` (2026-08-27) | The framework: run folder, parts, status files, merge |
| `nicklasorte/7GHz_NSF_RadioAstro`: `init_sim_folders_run_NSF_7ghz_rev1.m` | `2206cab` (2026-01-13) | The init script pattern, multi-antenna sites |
| `nicklasorte/FSS_Neighborhood`: `init_sim_folder_FSS_neigh_rev25_fdr_github.m` | `af0f1ed` (2026-08-21) | The 42-column `cell_sim_data` header, the `dpa_threshold` formulas, `geo_sat_calc_rev1` |
| `nicklasorte/matlab_itm`: `itm_pathloss_rev1`, `itm_p2p_mechanism_rev1`, `itm_area_rev1`, `itm_setup_rev1`, `build_itm_app_rev1`, README | `a59880a` (2026-11-21) | Path loss, terrain cache, compiled-app packaging |
| Nick's 2.7 GHz single-entry tool (private repository) | `08589ab` | Lessons and the input workbook design: claim-then-work status, an atomic lock, no `pause`, atomic saves; one column-definition function behind the reader, validator, and template. No code or data from it goes into this public repository without Nick's approval (open decision 1). |

| `nicklasorte/Basic_Functions` | `a16f680` (2026-08-20) | Status, folders, retries, progress, geometry helpers |
| `nicklasorte/General_Movelist` | `a00157b` (2026-11-24) | `load_data_*`, antenna loss, PEA lists |
| `nicklasorte/general_terrestrial_pathloss` | `17e5134` (2026-07-07) | Part 1, chunked path loss, P.2108, heartbeat |

## How it runs

```text
init_sim_folder_single_entry_rev1(app, ...)        once, on a desktop
  -> <sim_folder>/Rev<sim_number>/                 shared drive
       cell_sim_data.mat, FreqMHz.mat, reliability.mat, ...   one variable per file
       Rev<sim_number>_array_dist_pl.mat           ITM area-mode loss vs distance
       <data_label1>/                              one folder per location

SingleEntryTool (compiled; one or more per server)
  -> wrapper_single_entry_rev1(app, rev_folder, parallel_flag, workers,
                               tf_server_status, tf_recalculate, tf_rescrap_rev_data)
       part0_grid_pts_azi_pathloss_folders_rev11_custant          (from rev10) grid of BS points
       part1_calc_pathloss_clutter2108_dist_max64_rev15           (from rev14) ITM via matlab_itm
       part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev15  (from rev14) zones
       scrap_data_pop_geo_id_pea_ua_2023_rev13_zone               (from rev12) merge, census, PEA
```

The wrapper keeps the first seven arguments of the Generic_Bugsplat rev17
wrapper, in the same order, so the operator procedure doesn't change.
Name-value options after them (`LossFcn`, `Sites`, `MaxSeconds`) exist for
tests and partial runs.

Parts 0, 1, and 2 stay separate, as in Generic_Bugsplat, each with its own
status file. Part 1 is almost all of the run time, and keeping it separate
lets it run in chunks that resume mid-folder.

## Input workbook

All the data a run uses comes from one Excel workbook, the way the 2.7 GHz
single-entry tool does it, in place of the hand-typed `cell_example_data`
blocks in the NSF and FSS_Neighborhood init scripts. The init script reads
it, checks every cell, and writes `cell_sim_data` and the run variables. A
copy of the workbook goes into `rev_folder/run_inputs/`, so a run folder
always shows what it was built from.

One function, `input_columns_rev1`, defines every column: name, type
(number, text, or list), whether it is required, default, allowed range,
unit, and help text. The reader, the validator, and the template builder
all use it, so the workbook and the code can't drift apart.

### Sheets

| Sheet | Rows | Becomes |
|---|---|---|
| `Locations` | One per location | One `cell_sim_data` row and one site folder |
| `Points` (optional) | One per antenna, keyed by `data_label1` | `base_protection_pts` for multi-antenna sites (the VLA and ngVLA rows in the NSF script) |
| `Patterns` (optional) | Azimuth and gain columns per `pattern_id` | `array_ant_pattern` with `TF_Custom_Ant_Pattern` = 1 |
| `Run` | One per run variable | One `.mat` file each in `rev_folder` |
| `Cases` (optional) | One per sensitivity case | Overrides swept across every location (`mitigation_dB`, `bs_eirp`, `tx_height_m`, `reliability`) |
| `README` | | How to fill it in; every column with its help text |
| `Lists` | | Drop-down values |

`make_template_rev1` writes a blank template and a filled example (the NSF
radio astronomy sites, from public data in the 7GHz_NSF_RadioAstro
workbooks), with drop-downs on list columns and range checks on number
columns.

### `Locations` columns

The column names are the `cell_sim_data` header names (columns 1 to 42 and
the appended columns 43 to 75), so a row maps to `cell_sim_data` with no
renaming.

| Column | Required | Notes |
|---|---|---|
| `data_label1` | Always | Unique; letters, digits, `-`, `_`; names the folder |
| `location_name`, `system_name` | Always | Carried into outputs |
| `gmf_num` | No | Serial number only, never GMF data |
| `latitude`, `longitude` | Always | WGS84 decimal degrees; also fill `rx_lat`, `rx_lon` and, with no `Points` rows, `base_protection_pts` and `base_polygon` |
| `rx_height` | Always | Meters above ground |
| `freq_mhz` | No | Blank uses `FreqMHz` on `Run` |
| `rx_ant_gain_mb`, `ant_hor_beamwidth`, `min_ant_loss` | Pattern-dependent | Beamwidth model |
| `min_azimuth`, `max_azimuth` | No | 0 and 360 rotate; equal values are a fixed beam |
| `Antenna_Pattern_Str`, `pattern_id`, `ant_diamter_m` | Pattern-dependent | `omni`, `tabulated` (`Patterns` sheet), or an ITU pattern in `lib/` (`itu_antenna_appendix8_annex3`, `ant_gain_itu_465_rev2`, `antenna_pattern_rev2`) |
| `Sat_ID`, `gs_azimuth`, `gs_elevation` | No | Earth stations: `geo_sat_calc_rev1` fills the pointing from `Sat_ID` |
| `rx_if_bw_mhz`, `Noise_TempK` or `rx_nf`, `in_ratio`, `X_POL_dB`, `fdr_dB` | Unless `dpa_threshold` is given | Inputs to the FSS_Neighborhood threshold formula |
| `second_in_ratio` | No | Gives `dpa_second_threshold` |
| `dpa_threshold` | No | A fixed threshold, dBm in `rx_if_bw_mhz`; skips the formula (the NSF rows use this) |
| `fdr_tx_mask_id` | No | With FDR_itu_337, computes `fdr_dB` from a mask on the `Patterns` sheet instead of a typed value |
| `mc_percentile`, `second_mc_percentile`, `tf_ant_square`, `azimuth_step`, `tf_keyhole_ant` | No | Carried for the FSS_Neighborhood aggregate code, with its defaults |
| `notes` | No | Carried into outputs |

### `Run` values

The run variables the NSF and FSS_Neighborhood init scripts save, with the
NSF Rev 1003 values as the example: `sim_number`, `FreqMHz`,
`reliability`, `confidence`, `Tpol`, `bs_eirp`, `tx_height_m`,
`grid_spacing`, `sim_scale_factor`, `max_itm_dist_km`, `mitigation_dB`,
`tf_clutter`, `tf_itm_dll`, `string_prop_model`, and the wrapper flags
(`tf_recalc_pathloss`, `tf_tropo_cut`, `tf_calc_rx_angle`, `tf_convex`,
`tf_zero_row`), and the FSS_Neighborhood aggregate values (`margin`,
`move_list_margin`, `agg_check_reliability`, `move_list_reliability`,
`mc_size`, `sim_radius_km`, `tf_full_binary_search`, `min_binaray_spacing`,
`tf_opt`, `tf_full_turnoff`, `building_loss`, `deployment_percentage`,
`maine_exception`, `tf_test`). Columns 53 to 75 on `Locations` override the
per-location ones. The server settings (`parallel_flag`, `workers`) stay on the app's
command line. Each value has
a source column. An unknown name or a non-number is an error.

### Checks before anything is written

- Every cell is read as text first, so `40 dBi` in a number column is an
  error that names the cell, not a silent NaN.
- Required, range, list, and cross-column rules come from
  `input_columns_rev1` (for example: tabulated pattern needs a
  `pattern_id` on `Patterns`; no threshold inputs and no `dpa_threshold`
  is an error).
- A row that fails is refused with the reasons in
  `run_inputs/validation_report.xlsx`; it gets no folder. The rest of the
  run goes ahead.
- Several workbooks can feed one run (they must share `Run` and `Cases`
  values, and `data_label1` can't repeat), the way the NSF script stacks
  five spreadsheets.

### Source of the code

The 2.7 GHz tool already has this, tested: `input_columns_rev1`,
`input_lists_rev1`, `read_input_workbook_rev1`, `validate_inputs_rev1`,
`read_cases_rev1`, `build_cell_sim_data_rev1`, and `make_template_rev1`
(which writes the Excel data validation into the sheet XML). Its columns
are 2.7 GHz-specific (M.1851-2 radar patterns, Task A and Task B, 2.7 GHz
tasking defaults). This repository is public, so the plan copies the
generic logic and replaces the column and default definitions with the ones
above (open decision 1).

## Run folder

```text
Rev<sim_number>/
  cell_sim_data.mat                        header row, then one row per location
  FreqMHz.mat  reliability.mat  confidence.mat  Tpol.mat
  grid_spacing.mat  mitigation_dB.mat  tx_height_m.mat  bs_eirp_reductions.mat
  sim_scale_factor.mat  max_itm_dist_km.mat  tf_clutter.mat  tf_itm_dll.mat
  norm_aas_zero_elevation_data.mat
  Rev<sim_number>_array_dist_pl.mat        loss vs distance (part 0 sizes the grid from it)
  run_inputs/                              copy of the source files; validation report
  terrain_manifest.mat                     tiles every location needs (from init)
  cell_<sim_number>_<part>_status.mat      one per part: data_label1, status, server, time
  locks/                                   short-lived lock folders
  server_status/<server>.mat               heartbeat: time, folder, part
  <data_label1>/
    <data_label1>_base_protection_pts.mat
    <data_label1>_base_polygon.mat
    <data_label1>_sim_array_list_bs.mat    grid points: lat, lon, height, azimuth, distance
    ITM_pathloss_<point_idx>_<data_label1>_<sim_number>.mat   saved in chunks
    <data_label1>_margin_<sim_number>.mat
    <data_label1>_zone_<mitigation>_<sim_number>.mat / .kml / .png
    <data_label1>_file_<sim_number>_<part>_status.mat         marker per part
    <data_label1>_error.txt                only when the folder failed
  scrap/                                   merged tables, zones, map, Excel
```

### `cell_sim_data`

`cell_sim_data` uses the 42-column header in FSS_Neighborhood
`init_sim_folder_FSS_neigh_rev25_fdr_github.m` (`af0f1ed`, lines 29 to 71),
unchanged and in the same order. Columns 1 to 32 are identical to the NSF
radio astronomy header, so the Generic_Bugsplat parts, which look columns up
by name, still find everything they read. The same file also runs in the
FSS_Neighborhood aggregate code without conversion. New columns go only at
the end, after column 42.

| # | Header | Single-entry use |
|---|---|---|
| 1 | `data_label1` | Folder name |
| 2, 3 | `latitude`, `longitude` | Location reference point |
| 4 | `rx_bw_mhz` | Carried |
| 5 | `rx_height` | Receive antenna height |
| 6 | `ant_hor_beamwidth` | Antenna loss by azimuth (beamwidth model) |
| 7, 8 | `min_azimuth`, `max_azimuth` | Pointing range; both 0 is a fixed beam |
| 9 | `rx_ant_gain_mb` | Main-beam gain |
| 10 | `rx_nf` | Carried |
| 11 | `in_ratio` | Long-term I/N for `dpa_threshold` |
| 12 | `min_ant_loss` | Antenna loss floor (beamwidth model) |
| 13 | `fdr_dB` | FDR in `dpa_threshold` |
| 14 | `dpa_threshold` | Computed by init (below) |
| 15 | `required_pathloss` | Computed by init (below) |
| 16 | `base_protection_pts` | Every antenna: lat, lon, height |
| 17 | `base_polygon` | Location outline |
| 18 | `gmf_num` | Serial number only; no GMF data in this repository |
| 19, 20 | `rx_lat`, `rx_lon` | Carried |
| 21 | `base_polyshape` | Carried |
| 22 | `ant_diamter_m` | Antenna pattern input (spelling kept) |
| 23 | `Sat_ID` | Satellite for `geo_sat_calc_rev1` (earth stations) |
| 24 | `Noise_TempK` | Noise temperature for `dpa_threshold` |
| 25 | `Ground_Elevation_m` | Carried; init fills it from matlab_itm terrain |
| 26 | `Antenna_Pattern_Str` | Pattern name |
| 27 | `rx_if_bw_mhz` | Bandwidth for `dpa_threshold` |
| 28 | `array_ant_pattern` | Tabulated pattern (azimuth, gain) |
| 29 | `TF_Custom_Ant_Pattern` | 1 uses `array_ant_pattern` |
| 30 | `X_POL_dB` | Polarization loss in `dpa_threshold` |
| 31, 32 | `gs_azimuth`, `gs_elevation` | Pointing; shifts the tabulated pattern |
| 33 | `tf_ant_square` | Carried (aggregate antenna method) |
| 34 | `second_in_ratio` | Short-term I/N for `dpa_second_threshold` |
| 35 | `second_mc_percentile` | Carried (aggregate Monte Carlo) |
| 36 | `mc_percentile` | Carried (aggregate Monte Carlo) |
| 37 | `dpa_second_threshold` | Computed by init; NaN when `second_in_ratio` is blank |
| 38 | `azimuth_step` | Carried |
| 39 | `tf_keyhole_ant` | Carried (part 0 keyhole option) |
| 40 | `tf_ue_grid` | 0 (base stations), as FSS_Neighborhood sets it; rev 1 rejects 1 |
| 41, 42 | `ue_grid_km`, `ue_height_m` | 0, as FSS_Neighborhood sets them |

Columns this repository appends, after column 42. Every workbook column
that isn't in the FSS_Neighborhood header is appended here under its
workbook name, so a `cell_sim_data` row holds everything the run used and
round-trips to the workbook row exactly. New fields are added at the end
of this list, never in between.

| # | Header | Content |
|---|---|---|
| 43 | `second_required_pathloss` | `ceil(bs_eirp_reductions - dpa_second_threshold)`; NaN when there is no second threshold |
| 44 | `freq_mhz` | Frequency for this location (blank uses `FreqMHz`) |
| 45 | `input_hash` | MD5 of the row and the run variables; reruns only changed locations |
| 46 | `location_name` | From the workbook; carried into outputs |
| 47 | `system_name` | From the workbook; carried into outputs |
| 48 | `pattern_id` | Key into the `Patterns` sheet for a tabulated pattern |
| 49 | `fdr_tx_mask_id` | Key into the `Patterns` sheet for the FDR transmit mask |
| 50 | `notes` | Carried into outputs |
| 51 | `workbook_file` | Which workbook the row came from (several can feed one run) |
| 52 | `workbook_row` | The row's number in Excel, for error messages |
| 53 | `reliability` | ITM time percentage(s); blank uses `reliability` on `Run`. Also the P.2108 percentage when `tf_clutter` is 1 |
| 54 | `confidence` | ITM confidence percentage; blank uses `confidence` on `Run` |
| 55 | `Tpol` | Polarization, 0 horizontal or 1 vertical; blank uses `Tpol` on `Run` |
| 56 | `tx_height_m` | Base station antenna height (m); blank uses `tx_height_m` on `Run` |
| 57 | `bs_eirp_reductions` | Base station EIRP (dBm in `rx_if_bw_mhz`); blank uses `bs_eirp_reductions` on `Run`. `required_pathloss` uses this row's value |
| 58 | `mitigation_dB` | EIRP reductions (dB), one zone each; blank uses `mitigation_dB` on `Run` |
| 59 | `grid_spacing` | Base station grid spacing (km); blank uses `grid_spacing` on `Run` |
| 60 | `sim_scale_factor` | Grid extent multiplier on the area-mode distance; blank uses `sim_scale_factor` on `Run` |
| 61 | `tf_clutter` | 1 adds P.2108 clutter; blank uses `tf_clutter` on `Run` |
| 62 | `max_itm_dist_km` | Grid extent cap (km); blank uses `max_itm_dist_km` on `Run` |
| 63 | `margin` | Aggregate: dB margin on the aggregate threshold (FSS_Neighborhood default 0) |
| 64 | `move_list_margin` | Aggregate: dB margin for the move list (default 0) |
| 65 | `agg_check_reliability` | Aggregate: reliability(s) for the aggregate check (default `reliability`) |
| 66 | `move_list_reliability` | Aggregate: reliability(s) for the move list (default `reliability`) |
| 67 | `mc_size` | Aggregate: Monte Carlo iterations (default 1000) |
| 68 | `sim_radius_km` | Aggregate: neighborhood search radius, km (default 512) |
| 69 | `tf_full_binary_search` | Aggregate: 1 searches every protection point, not only the farthest (default 1) |
| 70 | `min_binaray_spacing` | Aggregate: minimum binary-search distance, km (default 1; spelling kept) |
| 71 | `tf_opt` | Aggregate: 1 optimized move list, 0 WinnForum (default 1) |
| 72 | `tf_full_turnoff` | Aggregate: full turnoff option (default 0) |
| 73 | `building_loss` | Aggregate: building entry loss, dB (default 15) |
| 74 | `deployment_percentage` | Aggregate: percent of base stations deployed (default 100) |
| 75 | `maine_exception` | Aggregate: Maine exception option (default 0) |

Columns 53 to 62 are the single-entry run variables in Nick's code that a
location can override, and columns 63 to 75 are the FSS_Neighborhood
aggregate run variables, so one `cell_sim_data` file carries what both the
single-entry and the aggregate analysis need. The aggregate defaults are
the FSS_Neighborhood rev25 values (lines 150 to 171 and 541 to 544). Each matches a `.mat` file the NSF and FSS_Neighborhood init
scripts save and the rev17 wrapper loads with `load_data_*`. A blank cell
uses the `Run` value, so a run where every location shares the values
needs nothing in these columns. The init script writes the resolved value
into every row, so `cell_sim_data` alone shows what each location used.

Rules for the overrides:

- `reliability` and `mitigation_dB` can be arrays, but each row's array
  must have the same length as the `Run` array, because the merged tables
  have one column per value.
- The rev17 wrapper computes one `array_dist_pl` (area-mode loss versus
  distance) for the whole run, from `FreqMHz`, `reliability`,
  `tx_height_m`, and `max_itm_dist_km`. When a row overrides any of those
  (or `freq_mhz`), part 0 computes that row's own curve and saves it in its
  folder.
- `required_pathloss` and `second_required_pathloss` use the row's
  `bs_eirp_reductions`.
- The init script still writes each `Run` value to its own `.mat` file in
  `rev_folder` (`margin.mat`, `mc_size.mat`, and so on), as FSS_Neighborhood
  does, so today's aggregate wrapper runs on the same Rev folder unchanged.
  It reads those run files, not columns 63 to 75, so a per-location
  aggregate override takes effect only once an aggregate wrapper revision
  reads it from `cell_sim_data`; until then the validator warns when a row
  sets one that differs from the `Run` value.
- Large run arrays stay as run files, not columns: `base_station_latlonheight`
  (the base station laydown), `bs_eirp_dist`, `cell_aas_dist_data`, and
  `norm_aas_zero_elevation_data`.

### Variables in Nick's code that stay out of `cell_sim_data`

| Variable | Where it is today | In this repository |
|---|---|---|
| `sim_number` | Folder name (`get_rev_folder_number`) | Unchanged |
| `array_dist_pl` | `Rev<sim_number>_array_dist_pl.mat` | Run file, or per folder when a row overrides its inputs (above) |
| `norm_aas_zero_elevation_data`, `cell_aas_dist_data`, `bs_eirp_dist`, `base_station_latlonheight` | Saved by the FSS_Neighborhood init (the first also by the NSF init); aggregate inputs, too large for a column | Run files; the first is open decision 5 for single entry |
| `string_prop_model` | Set to `'ITM'` inside the rev17 wrapper | `Run` sheet; `ITM` only in rev 1 |
| `tf_itm_dll` | New | `Run` sheet; one engine per run |
| `tf_recalc_pathloss`, `tf_tropo_cut`, `tf_calc_rx_angle`, `tf_convex`, `tf_zero_row` | Set inside the rev17 wrapper (0, 0, 0, 1, 0) | `Run` sheet, same defaults, so a run records them |
| `D_m` | Set to 1.8 m inside part 0 rev10 as a placeholder for the custom pattern | Part 0 rev11 reads `ant_diamter_m` (column 22) instead |
| `parallel_flag`, `workers`, `tf_server_status`, `tf_recalculate`, `tf_rescrap_rev_data` | Wrapper arguments | App command line; they're per server, not per run |
| `tf_test` | FSS_Neighborhood init (0) | `Run` sheet; a debug flag for the whole run |

The init script fills the computed columns the way FSS_Neighborhood rev25
does (lines 288 to 328), reusing its formula:

- `dpa_threshold = -138.7 + 10*log10(rx_if_bw_mhz) + 10*log10(Noise_TempK)
  + in_ratio + X_POL_dB + fdr_dB` (line 298), in dBm over `rx_if_bw_mhz`.
  A row that gives `dpa_threshold` directly, as the NSF script does
  (-111 dBm per 50 MHz), keeps it and skips the formula.
- `dpa_second_threshold`: the same with `second_in_ratio` (line 313).
- `required_pathloss = ceil(bs_eirp_reductions - dpa_threshold)`, as the NSF
  script does (line 448).
- `gs_azimuth` and `gs_elevation` from `geo_sat_calc_rev1`
  (Basic_Functions), as FSS_Neighborhood calls it (line 133), for rows
  with a `Sat_ID`.

FSS_Neighborhood stops on `pause` when a threshold is NaN or when
`TF_Custom_Ant_Pattern` isn't 1 (lines 299 to 306). The init script raises
an error that names the row instead, and validates every row before it
writes the Rev folder.

## The calculation

Per location, the same steps Generic_Bugsplat runs. The ITM engine is set by
`tf_itm_dll` ([ITM engine](#itm-engine-tf_itm_dll)):

1. **Required path loss.** `required_pathloss = ceil(bs_eirp_reductions -
   dpa_threshold)`, as in the NSF init script (line 448), then reduced by
   the receive antenna's gain toward each azimuth (custom pattern shifted
   by `gs_azimuth`, or the beamwidth model with `min_ant_loss`).
1. **Grid extent.** Look up each azimuth's required path loss in
   `array_dist_pl` (ITM area mode: `itm_area_rev1`, or
   `itm_area_dist_array_sea_rev2` when `tf_itm_dll` is 1), multiply the
   distance by `sim_scale_factor`, and cap it at `max_itm_dist_km`. Buffer
   every protection point by it and lay a grid at `grid_spacing` inside,
   dropping water points. With one protection point, the grid is radials
   with points at `grid_spacing`, `2*grid_spacing`, and so on, starting at
   `min_dist_km` (1 km by default, ITM's lower limit; a smaller value uses
   free-space loss under 1 km, and also sets the step that Part 2 rounds the zone to). Two small-area rules (Nick,
   2026-12-21):
   - When no step fits on any radial (the area is smaller than one grid
     step), each radial that reaches 1 km gets one point at the area's
     edge. Locations where any step fits are unchanged.
   - When the whole area lies inside 1 km, the location gets no grid
     point. Part 1 saves empty path loss files without calling ITM, part 2
     keeps nothing, and step 5 draws the 1 km circle, as for any empty
     zone. Any other empty grid stops the run.
1. **Path loss.** ITM point to point from each grid point to each
   protection point, with `itm_p2p_mechanism_rev1`, or SEADLib's
   `ITMP2P_mechanism_rev4_embed_height` when `tf_itm_dll` is 1, at `reliability`,
   `confidence`, `FreqMHz`, and `Tpol`. When `tf_clutter` is 1, add P.2108
   clutter at the base station end with itu_p2108, using the ITM
   `reliability` value as the P.2108 percentage of locations, as Nick's
   part 1 code does. There is no separate clutter percentage.
1. **Margin.** For each grid point, the margin is the largest over the
   protection points of (required path loss toward that point's azimuth)
   minus (path loss) minus `mitigation_dB`.
1. **Zone.** Points with margin above 0 dB, one zone per `mitigation_dB`
   entry and per threshold (`dpa_threshold`, and `dpa_second_threshold`
   when it isn't NaN; open decision 10), as a polygon (convex or concave, as `tf_convex` sets in rev17),
   plus the farthest distance and the zone area.

What changes from Generic_Bugsplat on purpose:

| Generic_Bugsplat today | This repository | Why |
|---|---|---|
| SEADLib.dll only, through `ITMP2P_mechanism_rev4_embed_height` and `itm_area_dist_array_sea_rev2` | Both engines; `tf_itm_dll` picks one; matlab_itm (ITM 1.4, loud failures) is the default | Linux servers, and a direct comparison with past SEADLib runs |
| `pause` on a problem (part0 lines 138, 226, 308, 353, 433; wrapper `reliability` check) | `error()` with an identifier; the folder gets status 2 and an error file; the loop moves on | A paused compiled app hangs a server forever |
| `cd(rev_folder)` and hard-coded `C:\` paths | Every path built with `fullfile` from `rev_folder` | Several apps share one process tree; Linux paths |
| `check_rev_folders` splits the path on `\` | `fileparts` | Breaks on Linux and macOS |
| Status changes only when a folder finishes | Claim first (status 3, server, time), then work; a stale claim can be taken back | Two servers otherwise run the same folder |
| `checkout_cell_status_rev1` checks for a file, then saves one (not done yet: part 0 rev13 still calls it, and a process stopped while holding the flag or writing the status file leaves every server waiting; seen on the Mac 2026-12-21) | Lock with `java.nio.file.Files.createDirectory`, which fails if the folder exists; 10-minute stale timeout; a wait limit that ends in an error | Two servers can both see "no file" |
| `RandStream('mt19937ar','Seed','shuffle')` result unused, then the global stream reseeded | A dedicated clock-seeded `RandStream` for folder order | Folder order differs per server without touching the global stream |
| `save` in a retry loop | Save to a temporary name, then `movefile` | A crash mid-save can't leave a corrupt file |
| `ParForWaitbarCreateMH_time` opens a `waitbar` figure | Kept on the desktop; skipped when the app runs headless (no display on a Linux server) | A figure call can fail without a display |
| Plots with `geobasemap` | Kept; servers use a basemap that needs no network, or skip the PNG and write the KML | Basemap tiles download at plot time |
| One `reliability` only (wrapper pauses otherwise) | An array of reliabilities gives one zone set each; matlab_itm evaluates all of them in one geometry pass | No extra ITM cost |

### ITM engine: `tf_itm_dll`

`tf_itm_dll` is a run variable (`tf_itm_dll.mat` in `rev_folder`, read by
`load_data_tf_itm_dll`), so every server in a run uses the same engine.

| `tf_itm_dll` | Point to point | Area mode (`array_dist_pl`) | Runs on |
|---|---|---|---|
| 0 (default) | `itm_p2p_mechanism_rev1` (matlab_itm) | `itm_area_rev1` | Windows, Linux, macOS |
| 1 | `ITMP2P_mechanism_rev4_embed_height` (SEADLib, general_terrestrial_pathloss) | `itm_area_dist_array_sea_rev2` | Windows only |

Both point-to-point functions take the same inputs (SEADLib adds `app` and
`parallel_flag`) and return `dBloss` and `prop_mode` with the same mode
codes, so part 1 calls one through a small dispatcher,
`itm_p2p_dispatch_rev1`, and nothing downstream changes.

With `tf_itm_dll` set to 1:

- **The SEADLib function is called as is.** It loads `SEADLib.dll` with
  `NET.addAssembly` (from `C:\USGS` on the desktop, from the app package
  when deployed), reads terrain from `C:\USGS\`, and loads `TropoClim.mat`
  and `data_N050.mat`. The build packages the DLL and both `.mat` files;
  servers need the USGS terrain at `C:\USGS\`.
- **Its silent failure values are caught.** SEADLib returns 1000 dB, or
  1 or 999 dB for infinite loss, without an error. In the P2P pipeline,
  `seadlib_error_level_rev1` sets those to 9999 dB, and part 1 rejects any
  loss of 9999 dB or more from either engine (Nick, 2026-12-23). The part 1 revision
  keeps `fix_inf_pathloss_rev1`'s handling for these and also counts them
  per folder in the summary, so a run that leans on them is visible.
- **The app checks before it claims a folder.** On a non-Windows server,
  or when the DLL or terrain folder is missing, the app stops with an
  error that says so, rather than failing folder by folder.
- **Results are labeled.** Output file names and the merged tables carry
  the engine (`ITM_DLL` or `ITM`), so runs with the two engines can sit
  side by side and never mix.

## Running on a server

- **Entry.** The compiled app's main function parses command-line
  arguments when `isdeployed`, so a scheduled task can start it:
  `SingleEntryTool "/mnt/sims/Rev1003" parallel_flag=1 workers=16
  tf_server_status=1`. With no arguments it opens a small window with the
  same controls as the Generic_Bugsplat app.
- **No path setup when deployed.** Skip `addpath` when `isdeployed`; find
  packaged data files under `ctfroot`.
- **`app` first.** Every function takes `app` first. Pass a number to print
  to the command window, so the same code runs in MATLAB, in the app, and
  headless. Progress goes through one message function, never `disp`.
- **Terrain.** The init script calls `itm_setup_rev1(region=...)` for the
  bounding box of every location's grid extent and writes
  `terrain_manifest.mat`. Servers set `MATLAB_ITM_TERRAIN_DIR` to a shared
  tile cache and call matlab_itm with `download=false`; at startup the app
  checks the manifest and lists any missing tiles before it claims a
  folder. matlab_itm writes tiles atomically, so servers can share one
  cache.
- **ITU maps.** The build packages matlab_itm's climate and refractivity
  maps, as `build_itm_app_rev1` does, so the app needs no network.
- **Parallel.** `parallel_flag=1` runs part 1 chunks in `parfor`; `workers`
  caps the pool. Each chunk saves before the next starts.
- **Runtime release.** The servers run the MATLAB Runtime release that
  built the app (R2025b).

## Repository layout

```text
matlab_single_entry/
  setup_single_entry_rev1.m               paths for desktop use (done)
  init_sim_folder_single_entry_rev1.m     build a Rev folder (M2)
  wrapper_single_entry_rev1.m             run a Rev folder on servers (M3 to M5)
  single_entry_app_rev1.m                 compiled app entry, window or headless (M6)
  buildfile.m                             checkcode, tests, compile
  lib/                                    92 of Nick's functions, copied unchanged (done)
  src/                                    new and server-safe revisions
  data/                                   .mat files the lib/ code loads; SOURCES.md (done)
  reference/                              NSF and FSS_Neighborhood init scripts, not on the path (done)
  ext/                                    git submodules, each pinned to a commit (done)
    matlab_itm/                           ITM
    itu_p2108/                            P.2108 clutter
    FDR_itu_337/                          SM.337 FDR
  examples/                               a public example run (NSF radio astronomy sites)
  tests/                                  one test per new function; free-space fixture
  tools/build_single_entry_app_rev1.m     MATLAB Compiler build
  docs/function_inventory.md              every function the chain reaches, and its plan
```

Nick's functions from Basic_Functions, General_Movelist, Generic_Bugsplat,
and general_terrestrial_pathloss are copied into `lib/` unchanged, one copy
per function, so the repository runs and compiles on its own. When copies
differ across repositories, `lib/` holds the one with the most recent
commit to that file (Basic_Functions in all nine cases). `data/SOURCES.md`
records the source repository, commit, and MD5 of every file. Files in
`lib/` aren't edited; a change goes in `src/` as the next `_revN`.

Only three repositories are linked, as git submodules pinned to a commit:
matlab_itm, itu_p2108, and FDR_itu_337. A clone needs
`git clone --recurse-submodules` (or `git submodule update --init`), and
MATLAB's `gitclone(..., RecurseSubmodules=true)` works the same way.

- **itu_p2108** replaces `clutter_p2108_50` and
  `p2108_terrestrial_clutter_loss_vector`, which the part 1 functions call;
  the part 1 revision calls `p2108_terrestrial_rev1`. Neither old function
  is copied.
- **FDR_itu_337** gives `fdr_dB`: `fdr_modelii_compat_rev1` takes the
  inputs of `FDR_ModelII_vector_rev2`, which the FSS_Neighborhood init
  calls.

`setup_single_entry_rev1` puts `src/`, `lib/`, the three submodules, and
`data/` on the path, with `src/` first. A dependency check run on
December 9, 2026 found every function the `lib/` files call in `lib/`, the
submodules, or MATLAB, except the two old P.2108 functions (replaced, above)
and `matlab_tirem_rev1` (an unused TIREM branch).

The build (`tools/build_single_entry_app_rev1.m`) passes the entry
function to `compiler.build.standaloneApplication` with that path, and adds
the `data/` files and matlab_itm's data files the way `build_itm_app_rev1`
does. MATLAB Compiler packages only the functions the app reaches.

The census, PEA, and urban area files the part 2 and scrap code load
(`Cascade_new_full_census_2023_UA.mat` and two others, from
census_2020_dataset) aren't copied; they're staged on the shared drive
(open decision 8).

## Milestones

Each milestone ends with a check that someone other than the code's author
can run. A milestone is done when its check passes on R2025b.

| # | Deliverable | Done when |
|---|---|---|
| M0 | This plan; `CLAUDE.md`; `data/SOURCES.md` with the commit of every helper the parts call | Nick approves the plan and the open decisions |
| M1 | Server-safe helpers: `checkout_cell_status_rev2` (claim, done, failed, stale; atomic lock), `get_rev_folder_number_rev1`, `check_rev_folders_rev2`, `server_status_rev3` (heartbeat in `rev_folder`, host name on any OS) | `which` resolves every called function to `src/`, `lib/`, or a submodule; two MATLAB processes claim 50 folders and no folder is claimed twice |
| M2 | Input workbook (column definitions, reader, validator, template, NSF example workbook) and `init_sim_folder_single_entry_rev1` | A typo in any cell is refused with its cell named; the NSF example workbook builds a Rev folder and every workbook row round-trips through `cell_sim_data` unchanged; a blank override column resolves to the `Run` value and a filled one to its own; `cell_sim_data` has the FSS_Neighborhood rev25 header in columns 1 to 42; `dpa_threshold` matches FSS_Neighborhood rev25 for the same row; the Rev folder loads in the Generic_Bugsplat rev17 wrapper without error |
| M3 | Parts 0 to 2 with a `LossFcn` option | With free-space loss in place of ITM, the zone radius matches the closed form 10^((L - 20 log10 f - 32.44)/20) km within one grid cell |
| M4 | ITM in part 1, both engines | Owens Valley (the Rev 1003 setup in the NSF script) runs end to end with `tf_itm_dll` 1 and 0 on Windows. With 1, zone area and farthest distance match a Generic_Bugsplat run of the same setup. The 0-versus-1 differences are reported and traced to ITM 1.4 versus 1.2.2 and 3DEP versus the USGS terrain |
| M5 | Part 3 and the scrap | Two processes on one 10-location Rev folder run each folder once and merge once |
| M6 | Compiled app, headless start | The compiled app runs the M5 folder on a Linux machine with MATLAB Runtime and no network, from staged terrain |
| M7 | Server rate test | Measured ITM links per second per core on a server; the run-time estimate in `README.md` uses it |
| M8 | Census and PEA impact of each zone | Population in one zone matches `scrap_data_pop_geo_id_pea_ua_2023_rev12_zone` within the tract method's rounding |

## Checks that run on every change

- `buildtool`: `checkcode` with no new warnings, then every test.
- Tests that need matlab_itm or terrain are filtered, not failed, when it's
  missing, so the suite runs anywhere.
- A NaN or infinite loss, gain, or margin is an error, not a zero (MATLAB's
  `max(0, NaN)` returns 0).
- Physical bound: no ITM loss below free-space loss for the same path.

## Open decisions

Recommendations in brackets; the decisions are Nick's.

1. **Code from the private 2.7 GHz tool.** Copy its tested lock and claim
   helpers and its workbook reader, validator, and template builder into
   this public repository, with the 2.7 GHz column definitions and defaults
   replaced? Or write them new from this plan? [Copy the generic logic
   only, after a check that it holds no 2.7 GHz content.]
1. **Fixed or adaptive grid.** A fixed grid at `grid_spacing` matches
   Generic_Bugsplat and makes M4's comparison direct. Adaptive edge
   refinement needs far fewer ITM links for the same edge resolution.
   [Fixed for rev 1; adaptive as a `_rev2` part 0 to 2 after M4.]
1. **Shared drive and server operating system.** Where `rev_folder` lives,
   and whether servers are Windows or Linux. The plan supports both.
1. **Internet on the servers.** If none, terrain staging (above) is
   required before every run.
1. **Base station EIRP by azimuth.** The NSF script saves
   `norm_aas_zero_elevation_data` but sets `bs_down_tilt_reduction` to 0.
   Use the AAS pattern in the margin, or keep a flat EIRP? [Flat for rev 1,
   matching the NSF runs; AAS as an option.]
1. **Both directions.** Generic_Bugsplat runs base station to federal
   receiver only. Add federal transmitter to base station receiver here?
   [Not in rev 1.]
1. **Failed folders.** [Status 2 with an error file; listed in the scrap;
   retried on the next run when their inputs or the code changed.]
1. **Census and PEA data files.** Package them in the app, or stage them on
   the shared drive? [Stage on the shared drive; they change more often
   than the code.]
1. **Fix upstream or here.** The server-safe revisions could go back into
   Basic_Functions, general_terrestrial_pathloss, and Generic_Bugsplat as
   their next `_revN`, so the aggregate code gets the fixes too. [Build
   them here first; move them upstream after M6.]
1. **Second threshold.** FSS_Neighborhood carries a short-term
   `dpa_second_threshold`. Draw a second single-entry zone from it, or
   leave it for the aggregate code? [Draw it when the row has one; it costs
   no extra ITM.]
1. **UE grid.** FSS_Neighborhood can grid UEs instead of base stations
   (`tf_ue_grid`). [Base stations only in rev 1; error on 1.]
