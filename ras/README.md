# Radio astronomy single entry zones

DRAFT//PRE-DECISIONAL.

This folder holds a pipeline that turns an Excel workbook of radio telescope
sites and protection levels into single entry zones: the places where one
tower alone would exceed the protection level at the telescope. One file runs
all of it: [`run_2695mhz_ras_rev1.m`](../run_2695mhz_ras_rev1.m) at the top of
this repo. It doesn't add up many towers; that's a separate analysis.

## Run it

You need:

- MATLAB R2025b or later with the Mapping and Statistics and Machine
  Learning toolboxes. Parallel Computing Toolbox is needed only when
  `workers` is more than 0.
- Internet access to github.com, and to the USGS terrain server on first use.
- The input workbook, from whoever asked you to run the analysis. It isn't
  in this repo.

Steps:

1. Download [`run_2695mhz_ras_rev1.m`](../run_2695mhz_ras_rev1.m). You don't
   need to clone this repo.
1. Open it in MATLAB and set the values under **Settings**:
   - `workbook`: the input workbook, or leave it empty to pick the file when
     you run.
   - `rev_folder`: an empty folder named `Rev<number>`, for example
     `C:\ras\Rev1`.
   - `workers`: the number of parallel workers for path loss, or `0`.
1. Press **Run**. A run that stops picks up where it left off when you run it
   again.

To make a blank workbook, run `run_2695mhz_ras_rev1("template", "inputs.xlsx")`.

To send a run to someone else, set `make_handoff` to an empty folder. They set
`handoff_folder` to it, and the runner uses your code commit and tells them
whether their results match yours.

## The workbook

The `README` sheet in the workbook lists every input, its unit, and its
allowed range.

| Sheet | Holds |
| --- | --- |
| `Run` | Frequency, bandwidth, the tower (see [The tower](#the-tower)), time percentages, grid spacing, and search radius |
| `Locations` | One row per site, with `run` set to yes or no |
| `Points` | Optional: one row per antenna for an array site |
| `Levels` | Protection levels as spectral power flux density, dB(W/(m²·Hz)), and an optional offset in dB below each one |
| `Places` | Optional: towns or tower locations where you want the allowed power |

Tower EIRP, levels, and sites have no default. The runner checks every cell
first and lists each problem by sheet and cell.

### The tower

`tower_model` on the `Run` sheet picks where the tower's EIRP comes from:

- **`fixed`** (the default): `bs_eirp_dbm` and `tx_height_m` from the workbook.
- **`imt_matlab`**: the 2.7 GHz base station in
  [imt-matlab](https://github.com/nicklasorte/imt-matlab), whose beams follow
  random users. You give `bs_environment` (urban or suburban) and
  `eirp_density_dbm_mhz`, the sector's peak in dBm/MHz. The height comes from
  the model unless you type one.

`imt_matlab` gives zones for two EIRP cases:

| Case | EIRP toward the telescope | Use it for |
| --- | --- | --- |
| `average` | Mean power of the site's three sectors at the horizon, averaged over direction, times `activity_factor` | Levels defined over a long integration time, such as RA.769's 2000 s |
| `peak` | One sector's peak | An upper bound for one sector |

The model's channel is in 2700-2800 MHz. The run assumes the same power per
MHz in its own band.

### The search radius

Leave `max_radius_km` blank to size the search from ITM area mode. The runner
finds the smooth earth distance where the loss reaches what the strictest level
needs at the lowest time percentage, and multiplies it by 1.2, up to 1,900 km.
Path loss itself always uses terrain. Before you use a long radius:

- **Distance.** ITM warns beyond 1,000 km. Treat results past that as rough.
- **Terrain.** Paths over Canada and Mexico use Copernicus terrain, which
  includes trees and buildings. A long radius downloads many more tiles.
- **Grid.** Radials are 1 degree apart, so towers are 17 km apart sideways at
  1,000 km, whatever `grid_spacing_km` is.
- **Sites.** All sites in a run use the largest distance. Type a radius for a
  site outside the lower 48 states (see [Limits](#limits)).
- **Clutter.** The sizing leaves it out.

## Results

Results go in `<rev_folder>_results`:

| File | Holds |
| --- | --- |
| `results_summary.csv` | Zone size and population for each site, level, EIRP case, mitigation, and time percentage |
| `places.csv` | Allowed EIRP and ERP at each row of `Places` |
| `<site>_allowed_power.csv` | Allowed EIRP and ERP at every grid point |
| `kml/` | Convex zones for Google Earth |
| `maps/` | Allowed EIRP maps for one-antenna sites, when `tf_plot` is true |

## How it calculates

1. **Threshold.** The level in dB(W/(m²·Hz)) becomes received power in the run
   bandwidth at 0 dBi, as in Recommendation ITU-R RA.769.
1. **Grid.** Towers sit along radials every degree, out to `max_radius_km`,
   with fewer radials close in. Array sites use a square grid. With
   `land_only`, towers in the sea are dropped.
   - **Main beam points.** The 7 GHz grid keeps every point within 3 degrees
     of the antenna's pointing direction. A telescope is modeled with the same
     gain in every direction, so `main_beam_points` is no unless you set it.
   - **Spacing.** The run uses `grid_spacing_km`, or `max_radius_km`/15 when
     that is smaller (but not below 0.25 km). `grid_spacing_km` in
     `results_summary.csv` is the spacing used.
   - **Density.** Points per square kilometer change with distance, so weight
     by area before you compute a percentage or a median over the grid.
1. **Path loss.** ITM (Longley-Rice) point to point from
   [matlab_itm](https://github.com/nicklasorte/matlab_itm), with USGS terrain.
1. **Zone.** A grid point is in the zone when EIRP minus path loss plus
   telescope gain is at or above the threshold.

Things to know when you read the results:

- **Zone shape.** Results use the convex outline around the grid points that
  exceed the level. The pipeline's radial (concave) outline is left out: it's
  far too small wherever radials are thinned.
- **Search radius.** `reached_radius_limit` is true when a zone reaches the
  edge of the search area. The real zone may be larger; raise `max_radius_km`.
- **Rounding.** Zones round the required path loss up to a whole dB, as the
  rest of this repo does. The allowed power files use the exact threshold.
- **One path loss run covers every level and EIRP case**, because a higher level
  or a lower EIRP shifts the margin the same way mitigation does.

## Limits

- Run one computer per Rev folder.
- The grid is cut at the lower 48 states plus 50 km. For a site outside them,
  keep `max_radius_km` short enough that the circle doesn't reach them.
- A search area that crosses 180 degrees longitude isn't supported.
- Places must be at least 1 km from the telescope.

## Keep the results private

The workbook and results are study data. Don't commit them to this or any
public repo.

## Layout

| Path | What it holds |
| --- | --- |
| `config/` | The repos this pipeline adds, with their commits |
| `src/` | Workbook reader and template, thresholds, land filter, and result files |
| `setup_ras_rev1.m` | Sets the path, using `p2p/setup_p2p_rev1` |
| `tests/` | Tests with made-up sites (`runtests("tests")` from this folder) |

The grid, path loss, and zones run the 7 GHz pipeline's parts in
[`p2p/src/`](../p2p/src). Error identifiers start with `ras:`
(pipeline) and `rasRun:` (runner).
