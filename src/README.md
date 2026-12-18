# src

DRAFT//PRE-DECISIONAL. New code and server-safe revisions of functions in
`lib/`. A revision of a `lib/` function keeps the original's name with the
next `_revN` and changes only the lines that can't run unattended on a
server. Every function here has a test in `tests/`.

## Build a Rev folder

These functions write the `Rev<sim_number>` folder that
`wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17` (and the
Generic_Bugsplat `generic_bugsplat_rev2_0` app, which calls it) runs.

| Function | What it does |
|---|---|
| `cell_sim_data_columns_rev1` | The 75 `cell_sim_data` columns in order, with defaults and where each value comes from |
| `build_cell_sim_data_rev1` | Builds `cell_sim_data` from a table of locations (variable names are column names) and the run values; computes `dpa_threshold` and `required_pathloss` |
| `write_rev_folder_rev1` | Saves `cell_sim_data.mat` and one `.mat` per run variable, with atomic renames |
| `oobe_eirp_mask_rev1` | Base station EIRP PSD with OOBE limits (the `calc_oobe_7ghz_rev1` arithmetic) |
| `fdr_receivers_rev1` | FDR for many receivers against one transmit mask, with `fdr_sm337_vec_rev1` (FDR_itu_337) |

## P2P links

| Function | What it does |
|---|---|
| `read_p2p_links_rev1` | Reads and checks a P2P links workbook (iQ.link "Revised Table for FCC" layout) |
| `p2p_receive_sites_rev1` | One receive site per link end: each receives on the far end's original transmit frequency and points at it |
| `init_p2p_rev_folder_rev1` | Links workbook to Rev folder, following `init_p2p_example_rev109_github` (p2p_adjacent): sites, FDR, `cell_sim_data`, SEADLib area table, run files |

Example, one receive site on a 20 km grid:

```matlab
setup_single_entry_rev1
init_p2p_rev_folder_rev1(1, "links.xlsx", "D:\sims\Rev1", data_label1="LINK_A", grid_spacing=20);
wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17(1, "D:\sims\Rev1", 0, 1, 0, 0, 0);
```

Link workbooks hold real link data: keep them, and the Rev folders built
from them, out of this public repository.
