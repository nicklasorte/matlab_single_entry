# matlab_single_entry

DRAFT//PRE-DECISIONAL. Status: reused code in place (`lib/`); the new
init, wrapper, and app start at milestone M1 in [PLAN.md](PLAN.md).

Single-entry coordination zones in MATLAB. One base station at a time,
around each protected location, in the Generic_Bugsplat framework, with ITM
path loss from [matlab_itm](https://github.com/nicklasorte/matlab_itm).
Built to run as a compiled app on servers with MATLAB Runtime, against a
shared `rev_folder`.

- [PLAN.md](PLAN.md): design, milestones, and open decisions.
- [docs/function_inventory.md](docs/function_inventory.md): the 84
  existing functions the Generic_Bugsplat chain reaches, and which are
  reused, revised for servers, or replaced.
- [CLAUDE.md](CLAUDE.md): working rules.

## 7 GHz point-to-point zones

The shortest way to run the entire pipeline is
[`init_7ghz_p2p_starter_rev1.m`](init_7ghz_p2p_starter_rev1.m). Put it in a folder with
your links workbook, set the inputs at the top, and press **Run**. As it is, it
runs one made-up link.

To set every option yourself, download the one file
[`run_7ghz_p2p_rev1.m`](run_7ghz_p2p_rev1.m), set its settings, and run
it: it downloads this repo and the other code it needs. See
[p2p/README.md](p2p/README.md) for the steps, the requirements, and how to
recreate someone else's run from a handoff folder.

To compile the 7 GHz P2P app on Windows, download the one file
[`compile_7ghz_p2p_app_rev1.m`](compile_7ghz_p2p_app_rev1.m) and run it: it
downloads this repo and the other code, then compiles the app. The app
itself is [`p2p/app/p2p_bugsplat_app_rev1.m`](p2p/app/p2p_bugsplat_app_rev1.m).

## Radio astronomy zones

To run single entry zones around radio astronomy sites from an Excel
workbook, download the one file
[`run_2695mhz_ras_rev1.m`](run_2695mhz_ras_rev1.m), set its settings, and run
it. See [ras/README.md](ras/README.md) for the steps, the workbook, and how
to read the results.

## Get it

```text
git clone --recurse-submodules https://github.com/nicklasorte/matlab_single_entry.git
```

Then, in MATLAB R2025b, from the repository folder:

```matlab
setup_single_entry_rev1
```

## What's here

- `lib/`: 92 existing functions from
  [Generic_Bugsplat](https://github.com/nicklasorte/Generic_Bugsplat),
  [Basic_Functions](https://github.com/nicklasorte/Basic_Functions),
  [General_Movelist](https://github.com/nicklasorte/General_Movelist), and
  [general_terrestrial_pathloss](https://github.com/nicklasorte/general_terrestrial_pathloss),
  copied unchanged. Sources and commits: [data/SOURCES.md](data/SOURCES.md).
- `ext/`: linked repositories (git submodules):
  [matlab_itm](https://github.com/nicklasorte/matlab_itm) (ITM),
  [itu_p2108](https://github.com/nicklasorte/itu_p2108) (clutter), and
  [FDR_itu_337](https://github.com/nicklasorte/FDR_itu_337) (FDR).
- `data/`: the `.mat` files the `lib/` code loads.
- `reference/`: the NSF radio astronomy and FSS_Neighborhood init scripts
  this tool follows (not on the path).

## `cell_sim_data` fields

`cell_sim_data` has a header row, then one row per location. Columns 1 to
42 are the FSS_Neighborhood rev25 header
(`init_sim_folder_FSS_neigh_rev25_fdr_github.m`), unchanged, so the same
file runs in Generic_Bugsplat and the FSS_Neighborhood aggregate code.
Columns 43 to 75 are added for single entry, the aggregate analysis, and
the input workbook. Columns 53 to 62 (single entry) and 63 to 75
(aggregate, FSS_Neighborhood defaults) are run variables a location can
override; a blank cell uses the workbook's `Run` value. One file carries
what both analyses need. New
fields go at the end. Details: [PLAN.md](PLAN.md#cell_sim_data).

| # | Field | Use |
|---|---|---|
| 1 | `data_label1` | Location ID and folder name |
| 2 | `latitude` | Reference point |
| 3 | `longitude` | Reference point |
| 4 | `rx_bw_mhz` | Kept for the aggregate code |
| 5 | `rx_height` | Receive antenna height (m) |
| 6 | `ant_hor_beamwidth` | Beamwidth antenna model |
| 7 | `min_azimuth` | Pointing range start |
| 8 | `max_azimuth` | Pointing range end (equal to 7 = fixed beam) |
| 9 | `rx_ant_gain_mb` | Main-beam gain |
| 10 | `rx_nf` | Noise figure |
| 11 | `in_ratio` | Long-term I/N |
| 12 | `min_ant_loss` | Antenna loss floor |
| 13 | `fdr_dB` | FDR |
| 14 | `dpa_threshold` | Computed (or given directly) |
| 15 | `required_pathloss` | Computed |
| 16 | `base_protection_pts` | Every antenna: lat, lon, height |
| 17 | `base_polygon` | Location outline |
| 18 | `gmf_num` | Serial number only |
| 19 | `rx_lat` | Kept for the aggregate code |
| 20 | `rx_lon` | Kept for the aggregate code |
| 21 | `base_polyshape` | Kept for the aggregate code |
| 22 | `ant_diamter_m` | Antenna diameter (spelling kept) |
| 23 | `Sat_ID` | Satellite, for earth station pointing |
| 24 | `Noise_TempK` | Noise temperature |
| 25 | `Ground_Elevation_m` | Filled from terrain |
| 26 | `Antenna_Pattern_Str` | Pattern name |
| 27 | `rx_if_bw_mhz` | Threshold bandwidth |
| 28 | `array_ant_pattern` | Tabulated pattern |
| 29 | `TF_Custom_Ant_Pattern` | 1 = use the tabulated pattern |
| 30 | `X_POL_dB` | Polarization loss |
| 31 | `gs_azimuth` | Pointing azimuth |
| 32 | `gs_elevation` | Pointing elevation |
| 33 | `tf_ant_square` | Kept for the aggregate code |
| 34 | `second_in_ratio` | Short-term I/N |
| 35 | `second_mc_percentile` | Kept for the aggregate code |
| 36 | `mc_percentile` | Kept for the aggregate code |
| 37 | `dpa_second_threshold` | Computed; NaN if there's no short-term I/N |
| 38 | `azimuth_step` | Kept for the aggregate code |
| 39 | `tf_keyhole_ant` | Kept for the aggregate code |
| 40 | `tf_ue_grid` | 0 = base stations |
| 41 | `ue_grid_km` | 0 |
| 42 | `ue_height_m` | 0 |
| 43 | `second_required_pathloss` | From `dpa_second_threshold` |
| 44 | `freq_mhz` | Per-location frequency (blank = `FreqMHz`) |
| 45 | `input_hash` | Reruns only the locations whose inputs changed |
| 46 | `location_name` | Shown in outputs |
| 47 | `system_name` | Shown in outputs |
| 48 | `pattern_id` | Points to a pattern on the `Patterns` sheet |
| 49 | `fdr_tx_mask_id` | Points to a transmit mask, for computing FDR |
| 50 | `notes` | Shown in outputs |
| 51 | `workbook_file` | Which workbook the row came from |
| 52 | `workbook_row` | Excel row number, for error messages |
| 53 | `reliability` | ITM reliability (blank = `Run` value); also the P.2108 percentage |
| 54 | `confidence` | ITM confidence (blank = `Run` value) |
| 55 | `Tpol` | Polarization, 0 H or 1 V (blank = `Run` value) |
| 56 | `tx_height_m` | Base station height, m (blank = `Run` value) |
| 57 | `bs_eirp_reductions` | Base station EIRP (blank = `Run` value) |
| 58 | `mitigation_dB` | EIRP reductions, one zone each (blank = `Run` value) |
| 59 | `grid_spacing` | Grid spacing, km (blank = `Run` value) |
| 60 | `sim_scale_factor` | Grid extent multiplier (blank = `Run` value) |
| 61 | `tf_clutter` | 1 adds P.2108 clutter, and 3 adds it to urban and suburban transmitters only (blank = `Run` value) |
| 62 | `max_itm_dist_km` | Grid extent cap, km (blank = `Run` value) |
| 63 | `margin` | Aggregate: dB margin on the threshold (default 0) |
| 64 | `move_list_margin` | Aggregate: dB margin for the move list (default 0) |
| 65 | `agg_check_reliability` | Aggregate: reliability for the aggregate check (default `reliability`) |
| 66 | `move_list_reliability` | Aggregate: reliability for the move list (default `reliability`) |
| 67 | `mc_size` | Aggregate: Monte Carlo iterations (default 1000) |
| 68 | `sim_radius_km` | Aggregate: search radius, km (default 512) |
| 69 | `tf_full_binary_search` | Aggregate: 1 searches every protection point (default 1) |
| 70 | `min_binaray_spacing` | Aggregate: minimum search distance, km (default 1; spelling kept) |
| 71 | `tf_opt` | Aggregate: 1 optimized move list, 0 WinnForum (default 1) |
| 72 | `tf_full_turnoff` | Aggregate: full turnoff option (default 0) |
| 73 | `building_loss` | Aggregate: building entry loss, dB (default 15) |
| 74 | `deployment_percentage` | Aggregate: percent deployed (default 100) |
| 75 | `maine_exception` | Aggregate: Maine exception option (default 0) |

Computed fields, from the FSS_Neighborhood and NSF init scripts:

- `dpa_threshold` = −138.7 + 10·log10(`rx_if_bw_mhz`) +
  10·log10(`Noise_TempK`) + `in_ratio` + `X_POL_dB` + `fdr_dB`
- `dpa_second_threshold`: the same, with `second_in_ratio` in place of
  `in_ratio`
- `required_pathloss` = ceil(`bs_eirp_reductions` − `dpa_threshold`)

Optional columns for a single-entry grid. They go after column 75. Without a
column, or with a blank cell, the results don't change. Each one stops the run
in the aggregate's modes.

| Field | Use |
|---|---|
| `sector_start_deg` | For `Antenna_Pattern_Str` = `sector_sweep`: where the beam's sector starts, 0 to less than 360 degrees |
| `sector_width_deg` | The sector's width, clockwise from the start, 0 to 360 degrees |
| `limit_rule` | `exact`: the limit uses Boltzmann's constant, `rx_nf`, and `rx_loss_dB`, and `required_pathloss` isn't rounded. `Noise_TempK` must be 290 |
| `rx_loss_dB` | Receive loss, dB, for `limit_rule` = `exact`. A positive loss makes the zone smaller |
| `land_rule` | `terrain` drops grid points in the sea. `us_land` also drops points outside the United States. A run with its own point filter, such as radio astronomy, refuses it |
| `land_min_elev_m` | With a `land_rule`, also drops points at this elevation (m) or lower |

Two pattern names read `array_ant_pattern`, with angle in the first column and
gain (dBi) in the second. Its peak must be `rx_ant_gain_mb`, and
`TF_Custom_Ant_Pattern` must be 1:

- `sector_sweep`: off-axis angle, 0 to 180 degrees. Each tower gets the largest
  gain that a beam pointed anywhere in the sector gives it.
- `tabulated`: azimuth clockwise from `gs_azimuth`, 0 to 360 degrees. The grid
  keeps every radial line, starting from the pattern's peak, so it has more
  points than other patterns.

A column whose name differs from one of these optional names only in letter case or
punctuation, such as `rx_loss_db`, stops the run.

Clutter: when `tf_clutter` is 1, P.2108 clutter uses the ITM `reliability`
value as its percentage of locations, so there is no separate clutter field.
