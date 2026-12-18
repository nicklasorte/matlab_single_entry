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

## Base station grid points

`grid_points_hybrid_rev1` lays the base station points for one location
inside the simulation area, from part 0's `wider_keyhole` and base buffer.
It doesn't change part 0 yet; a part 0 revision would call it in place of
`wrapper_grid_points_rev2_outside_USA`.

- `layout="auto"` (default): radials for one protection point, the square
  grid for more than one.
- Radials start at `anchor_azimuth_deg` (the antenna boresight), every
  `radial_step_deg` (1), with points `grid_spacing` apart out to each
  azimuth's reach. They're thinned near the center (kept radials evenly
  spaced, at least `grid_spacing` apart, nested); every point within
  `sector_halfwidth_deg` (3) of boresight is kept.
- `layout="square"`: the wrapper's square grid, vectorized, with repeated
  points dropped.
- `layout="hybrid"`: both; radial points outside the boresight sector
  within `overlap_km` (`grid_spacing/4`) of a square point are dropped.

| Function | What it does |
|---|---|
| `grid_points_hybrid_rev1` | Entry point: the layouts above, clipped to the simulation area and CONUS + 50 km |
| `hybrid_sim_area_rev1` | Simulation area: the base buffer clipped to the CONUS polygon (convex hull if several pieces) |
| `hybrid_square_points_rev1` | The square grid inside the area, clipped, repeats dropped |
| `hybrid_square_lattice_rev1` | `grid_points_app` (lib) without loops: the same points, about twice as fast |
| `hybrid_radial_azimuths_rev1` | Radial azimuths anchored on boresight, with an optional fine sector |
| `hybrid_radial_reach_rev1` | Each radial's reach from the nearest `wider_keyhole` azimuth |
| `hybrid_radial_points_rev1` | Points along the radials (WGS84), thinned |
| `hybrid_thin_radials_rev1` | The thinning rule (divisor chain of the radial count) |
| `hybrid_crop_poly_rev1` | Crops the clip polygon near the points, so `isinterior` checks fewer vertices |
| `hybrid_merge_points_rev1` | Joins the sets: drops repeats and, for `hybrid`, near overlaps |
