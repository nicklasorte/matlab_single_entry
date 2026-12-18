# src

DRAFT//PRE-DECISIONAL. New code and server-safe revisions of functions in
`lib/`. A revision of a `lib/` function keeps the original's name with the
next `_revN` and changes only the lines that can't run unattended on a
server. Every function here has a test in `tests/`.

## Build a Rev folder

These functions write the `Rev<sim_number>` folder that
`wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17` (and the
Generic_Bugsplat `generic_bugsplat_rev2_0` app, which calls it) runs. They
take a table of locations and the run values; reading a study's own input
files belongs in that study's repository.

| Function | What it does |
|---|---|
| `cell_sim_data_columns_rev1` | The 75 `cell_sim_data` columns in order, with defaults and where each value comes from |
| `build_cell_sim_data_rev1` | Builds `cell_sim_data` from a table of locations (variable names are column names) and the run values; computes `dpa_threshold` and `required_pathloss` |
| `write_rev_folder_rev1` | Saves `cell_sim_data.mat` and one `.mat` per run variable, with atomic renames. It creates no subfolders: the Generic_Bugsplat parts treat every subfolder as a location |
| `oobe_eirp_mask_rev1` | Base station EIRP PSD with OOBE limits (the `calc_oobe_7ghz_rev1` arithmetic in 7GHz_OOBE_FDR) |
| `fdr_receivers_rev1` | FDR for many receivers against one transmit mask, with `fdr_sm337_vec_rev1` (FDR_itu_337); the receiver curve is an input |
