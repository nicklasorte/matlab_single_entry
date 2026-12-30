# Plan: expand single entry without changing old results

DRAFT//PRE-DECISIONAL

- **Status:** stage 2, December 30, 2026. An independent reviewer checked the first version: 0
  critical, 12 major, and 6 minor findings. This version answers them, and hasn't been
  reviewed again. Steps 0 to 3 are built on the branch `single-entry-expansion`. An independent
  reviewer checked steps 0 to 2, and the fixes are in. Step 3 isn't reviewed yet. See [Progress](#progress).
- **Based on:** `matlab_single_entry` `39b24c2` and `matlab_aggregate` `c62d4d5`.
- **Home:** `docs/PLAN_SINGLE_ENTRY_EXPANSION.md` in `matlab_single_entry`.

## Goal

Run any receiver through single entry, including one whose beam sweeps a sector, on
land only, with its real noise figure and losses. A run that doesn't ask for something
new must give the same numbers as today, to the last bit.

**Out of scope:** the aggregate's Monte Carlo, elevation patterns, new propagation
models, `ue_per_sector`, and handset or `base_stations` grids. A new input on one of those
grids stops the run.

## The compatibility rule

Every new behavior is off until a new, optional `cell_sim_data` column turns it on, as
`min_dist_km` works today. Blank means `[]`, `NaN`, `missing`, or empty text.

| Promise | How it's kept |
|---|---|
| Old workbooks and Rev folders give the same numbers | A run that uses no new input gets no new column. The 75 standard columns don't change. |
| Old code still calls the same functions | No function is renamed. New inputs are optional and come last. |
| Old files still load | No file or variable is renamed. New results are added only when a row asks for them. |
| Unused columns don't change meaning | No part reads `rx_nf` or `array_ant_pattern` today. They take effect only with a new setting. |
| A mistake stops the run | An unknown value, or a new input without the setting that uses it, is an error. |

**Good to know:**

- `cell_sim_data` is one table. When one site uses a new column, every site in that run gets it,
  and Part 0 runs again for all of them, with the same numbers.
- An old copy of the code stops on a new pattern name only when `TF_Custom_Ant_Pattern` is 1.
  With 0, it ignores the name and uses a flat or fixed beam. New code stops on that mix, and
  the workbook reader always writes 1.
- Today, a code update doesn't just recompute. `run_7ghz_p2p_rev1`, `run_2695mhz_ras_rev1`, and
  the aggregate's setup refuse the old Rev folder. Step 6 fixes this for the first two.

## What gets added

| Step | Addition | New inputs |
|---|---|---|
| 1 | Sector beam and tabulated pattern | `Antenna_Pattern_Str` = `sector_sweep` or `tabulated`, `sector_start_deg`, `sector_width_deg` |
| 2 | Exact limit | `limit_rule` = `exact`, `rx_loss_dB` |
| 3 | Land only | `land_rule` = `terrain` or `us_land`, `land_min_elev_m` |
| 4 | Alpha zone, one solid outline | `alpha_radius_km` |
| 5 | Single-entry workbook and its reader | None |
| 6 | Path loss that survives an update | `min_code_rev` |

## Steps

### Step 0: freeze today's results

- **Cases, all with made-up sites:** each current pattern; one and several receive points; each
  `sizing_mode`; several reliabilities and mitigations; clutter 0, 1, and 3 with area codes;
  `tf_fspl_cut`; `min_dist_km`; `tf_itm_dll` = 1; the radio astronomy path; handset and
  `base_stations` grids; Parts 4 to 7; `cell_sim_data` with its `input_hash`; and an old Rev
  folder opened by new code.
- **Test:** `test_backward_compat_rev1` compares every saved array with `isequaln`, with no
  tolerance. The baseline goes on the Terrain drive, with its hash in the repo.
- On another computer or MATLAB release, the test is filtered and says so. It isn't a pass.
- **Gate for every later step:** this test, and all the tests in both repos.

### Step 1: antenna patterns

- **`sector_gain_rev1`** (new). The beam can point anywhere from `sector_start_deg`, clockwise
  through `sector_width_deg`.
  - Inside, a tower sees the peak gain.
  - Outside, by an angle x from the nearer edge, it sees the largest gain at any off-axis angle from
    x to x plus the sector's width, which are the angles that the sweep gives. Taking the running
    minimum instead would carry the first null outward and make the zone too small.
  - Start is 0 to less than 360. Width is 0 to 360, where 0 is a fixed beam and 360 is a full
    sweep. A blank stops the run.
  - These are new columns because blank `min_azimuth` and `max_azimuth` already mean 0.
- **`tabulated`:** gain by azimuth, clockwise from `gs_azimuth`. The 0 and 360 entries must
  match. A blank `gs_azimuth` is already 0 (north) in today's columns, so the workbook reader in
  step 5 requires it.
- **`array_ant_pattern`** holds angle and gain. For a sector, the angles run from 0 to 180.
- **Azimuth table:** 0.1 degree steps, as the dish patterns have, plus the exact sector edges, the peak, and every angle
  in the pattern. The table's peak must equal `rx_ant_gain_mb`, or the run stops. Without this, a
  2 degree beam at 10.5 degrees would be off by 0.75 dB everywhere.
- **Edit:** two new branches in `part0_grid_site_rev1` (`gain_by_azimuth`).
- **Built-ins:** `mod`, `max`, `interp1` (linear).
- **Pass:**
  - Hand-worked gains at both edges, across north, at a fractional edge, and for a pattern with a
    null and then a higher side lobe.
  - A 360 degree sweep gives the same zone as `flat_gain`.
  - Blank angles, `TF_Custom_Ant_Pattern` of 0, and a peak mismatch each stop the run.

### Step 2: exact limit

Today's formula stays the default (decided December 29).

```text
N        = 10*log10(k * T0 * B) + 30 + NF      dBm, at the receiver, T0 = 290 K
limit    = N + I/N + rx_loss_dB + X_POL_dB + fdr_dB - G      dBm, at the antenna
required = EIRP - limit                         dB, not rounded
```

- `k` is 1.380649e-23 J/K. `B` is `rx_if_bw_mhz` in Hz. `NF` is `rx_nf`. A positive loss raises
  the limit, so it makes the zone smaller.
- **`Noise_TempK` must be 290 with `exact`.** A noise figure is defined at 290 K, and another value
  usually means that the noise figure is already in it. For a system temperature, keep
  today's formula.
- `G` is 0 for a pattern that keeps its true gain, which is Part 0's rule today.
- The same rule applies to `second_in_ratio`.
- **`rx_limit_rev1`** (new) serves both `part0_dpa_threshold_rev1` and `build_cell_sim_data_rev1`
  (lines 160 to 188) for `exact` only.
- **The run stops when:** `rx_nf` is blank (0 is allowed), `dpa_threshold` or `dpa_second_threshold` is typed in, `rx_loss_dB`
  is filled in without `exact`. The radio astronomy workbook works back from today's constant and has
  no `limit_rule`, so don't add one to its rows by hand.
- **Pass:** hand-worked limits to 1e-9 dB, with each term changed alone. A filled-in `rx_nf`
  without `exact` changes nothing.

### Step 3: land only

- **`part0_land_filter_rev1`** (new) runs inside Part 0. `terrain` drops the sea. `us_land` also
  drops land outside the United States. It uses `part0_on_the_sea_rev1` and
  `part0_us_boundary_rev1`.
- `land_min_elev_m` also drops points at or below that height. It needs `land_rule`.
- **Stale results:** Part 0 saves the whole grid and which points stayed. Before it skips a finished
  site, it applies the rule again and compares. So a new tile or boundary file computes the site
  again exactly when it changes which points stay. Other rows keep today's check.
- **Radial fill:** `p2_radial_zones_rev1` fills a direction whose first point is far out,
  because it takes that for thinning. Water makes the same gap. The fill now
  reads where each direction's points begin from the saved whole grid, for these rows.
- **Existing filters stay.** The radio astronomy path and the aggregate always pass their own
  filter, so `land_rule` stops there.
- **Pass:** a made-up coast, with elevations passed in through a new `elevation_fn` option.
  - Every point left is on land, and the IDs run from 1 to N.
  - A bay with land behind it isn't filled in.
  - A changed boundary file or elevation runs Part 0 again.
  - A site with no land point stops.

### Step 4: alpha zone

The code already calls the radial zone "concave" in KML and Excel file names, so this
outline is named `alpha`.

- **`p2_alpha_zone_rev1`** (new): one solid outline around the points over the limit and the
  receiver. It fills the narrow notches that the radial zone follows.
- **Set the tightness in km.** `alpha_radius_km` is the alpha radius: a gap narrower than about twice
  that is filled. MATLAB's `boundary` shrink factor is a rank within one set of points, so the
  same factor can mean very different distances on two grids.
- **Method:** project to a tangent plane at the receiver, in km. Take the `alphaShape` with holes
  filled, and join it with a disc of half a grid step around every point over the limit
  and the receiver. The discs keep lone points, which `alphaShape` can drop.
- With fewer than three points, or points in a line, the discs are the zone.
- If the result has more than one region, the run keeps them all and says so.
- The run stops if the radius is smaller than the space between radial lines at the zone's edge,
  because the outline would then break up along the lines.
- **Output:** columns `alpha` and `pop_alpha`, at the end of the zones table, only for a row with
  `alpha_radius_km`.
- **Readers to update:** `s5_read_rev_zones_rev1` and `_rev2`, `p2p_zone_kml_rev1`, Parts 4 and 7,
  and `run_7ghz_p2p_rev1`. Part 6 doesn't support it, so it stops on `alpha`.
- **Built-ins:** `alphaShape`, `boundaryFacets`, `polybuffer`, `union`.
- **Pass:** a made-up C-shaped area.
  - The zone holds every point over the limit and the receiver, including a lone point.
  - Its area is no larger than the convex zone's with the same half-step buffer.
  - Two grids of the same area, one with four times the points, agree within 5%.
- Add the function to Part 2's hash list, and add a test that the list is complete.

### Step 5: a new workbook for single entry

Decided December 30: single entry gets its own workbook. The filled-in workbook stays in a
private repo. This repo gets only the reader, a blank template, and made-up examples.

- **Sheets:** `Locations`, `Patterns`, `EIRP`, `Run`, `Checks`, and `README`.
- **`read_single_entry_workbook_rev1`** (new) checks every cell, and names the sheet and
  cell of each problem before it writes anything.
- **`run_single_entry_workbook_rev1`** (new) builds the Rev folder and calls Parts 0, 1, and 2.
  It prints the sector's width and middle, so that a sector entered backward is easy to see.
- It warns when a zone's radius is under 80 grid steps. Other runners don't change. A test
  covers one zone on each side of that number.
- `matlab_aggregate` and its workbook don't change.
- **Pass:** the private workbook builds the same inputs as the scripts behind the private
  comparison. A text value in a number cell stops the run and names the cell.

### Step 6: path loss that survives an update

Decided December 30: a code update must not throw away saved path loss.

- **Part 1's key.** Replace the `matlab_single_entry` commit with what the loss depends on:
  - the hash of Part 1's own code, as today, plus `seadlib_error_level_rev1`
  - the `matlab_itm` and `itu_p2108` commits
  - a hash of the ITM climate and refractivity files, which today's hash misses
  - the terrain and map folder names
- Keep the full commit for `tf_itm_dll` = 1 and for the compiled app, which can't read its source.
- **The new key applies once.** Path loss saved under today's key is computed again the first
  time, and survives updates after that.
- **The runners.** `run_7ghz_p2p_rev1` and `run_2695mhz_ras_rev1` stop on any new commit. When
  only the commit differs, they build `cell_sim_data` again and compare it with the saved one.
  If it's equal, they go on and record the new commit. If not, they stop, as today.
- The aggregate's setup keeps its own rule.
- **`min_code_rev`:** `single_entry_code_rev_rev1` (new) returns a whole number that goes up with each
  new input. The row builder writes the number that the row needs, and each part stops if its own is
  lower. Code from before this step can't check it.
- **Pass, through each runner and not only Part 1:**
  - A commit that changes only a README computes no path loss.
  - One changed byte in an ITM code file, or in `itm_maps.mat`, computes all of it.
  - A changed default in `cell_sim_data` stops the run.
- **Limit:** new terrain tiles in the same folder don't change the key. That's true today.

### Step 7: prove it

1. Run the private reference case through the workbook, with no outside code.
1. **Pass:** radial and convex areas match the private comparison's corrected zones to
   0.1%, and the farthest tower matches to one grid step.
1. Run the frozen cases with `parallel_flag` = 1, and with two servers in one Rev folder.
1. Build the compiled app, and run one case with each new input. Check that it finds the
   boundary file and the terrain.
1. Update the README's column table, `data/SOURCES.md`, and `docs/function_inventory.md`.
1. Move the pinned commit in `matlab_aggregate`, and later in the private repos, one at a
   time. Each one's own tests must pass first. Until then, they run the old code.

## Progress

| Step | State |
|---|---|
| 0, freeze results | Built: `tests/compat`, frozen from `39b24c2`. 23 pattern and option sites and 2 radio astronomy sites through Parts 0, 1, and 2. Still to freeze: Parts 4 to 7, the handset and `base_stations` grids, and `tf_itm_dll` = 1. Freeze Parts 4 to 7 before step 4 |
| 1, antenna patterns | Built: `sector_gain_rev1` and `tabulated` |
| 2, exact limit | Built: `rx_limit_rev1` |
| 3, land only | Built: `part0_land_filter_rev1` |
| 4 to 7 | Not started |

Found on the way: Part 0 lays its radials on the WGS84 ellipsoid, and Part 2 reads each tower's azimuth
on a sphere. The two differ by up to 0.12 degrees at 38.5 degrees north. The error in dB is the pattern's
slope times that angle. `sector_sweep` and `tabulated` now use WGS84 in both parts. The older patterns
keep the sphere, because fixing them would change old results.

## Grid spacing

The default stays at 1 km, because changing it would change old results. The spacing is along each
line, and the lines are 1 degree apart, about 1 km at 60 km. Refining the grid at the zone's edge
is a good later step, but it needs a loop between Parts 0, 1, and 2.

## Order and size

| Order | Step | Size |
|---|---|---|
| 1 | 0, freeze results | Medium |
| 2 | 1, antenna patterns | Medium |
| 3 | 3, land only | Medium |
| 4 | 2, exact limit | Small |
| 5 | 6, path loss that survives an update | Medium |
| 6 | 4, alpha zone | Large, because of its readers |
| 7 | 5, workbook | Medium |
| 8 | 7, prove it | Medium |

Push steps 1, 2, 3, 4, and 6 together. They change the hashed files, so each Rev folder then
runs again only once.

## What could go wrong without an error

1. **Noise figure counted twice.** Step 2 requires 290 K.
1. **Sector entered backward.** A start of 15 with a width of 285 is valid, but wrong. The runner prints it.
1. **A stale result.** A file that matters is missing from a hash list. Steps 3, 4, and 6 test the lists.

## Decisions (Nick, December 30, 2026)

1. **Workbook:** a new Excel workbook for single entry, kept in the private repo.
1. **Path loss survives a code update:** yes (step 6).
1. **Water:** the 7 GHz runs allow base stations over water today, so they keep allowing it.
   `land_rule` stays blank by default, in the code and in the blank template. A workbook can turn it on.

## Review answers

| Finding | Answer |
|---|---|
| F1, F2, F6, F7: pattern math, blanks, old copies, 1 degree table | Step 1 and the compatibility rule |
| F3, F5, F14: cache key, runners, version number | Step 6 |
| F4, F11, F17: stale land results, water fill, land details | Step 3 |
| F8, F9, F16: outline method, name, hash list | Step 4 |
| F10: limit formula | Step 2 |
| F12: missing frozen cases | Step 0 |
| F13: one column goes to every site | The compatibility rule |
| F15: grid warning | Step 5 |
| F18: line numbers and order | Step 2, and Order and size |
| Unreleased figures | Removed |
