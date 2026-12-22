# Red team review: the insufficient-boundary check

DRAFT//PRE-DECISIONAL.

- **Date:** 2026-12-21
- **Target:** matlab_single_entry `641d6b4`: `p2p/src/p2_boundary_check_rev1.m`, its call in part 2, and its tests
- **Question:** how can the check pass a site whose zone really extends past the area part 0 searched?
- **Reviewer:** independent agent (synthetic sites, part 0's real buffer and grid functions) plus a ground-truth experiment on 10 real sites run by the author. The agent is the same model family as the author; a human should also review before results built on this check leave NTIA.
- **Verdict:** ship with fixes. The check catches broad truncation well, but it has blind radials (RT-01), can't see a detached zone (RT-07), and its tests don't vary the reach with azimuth (RT-04).
- **Prior review:** none for this function (`2026-12-21-band-edges.md` covers the OOBE mask).

## Summary

The check compares each kept point with a reach that isn't the extent part 0 searched on that radial: it measures on a sphere and interpolates the reach linearly, while the grid lays points on WGS84 at the nearest table row's reach. The `reach - grid_spacing` limit leaves as little as 0.1 km of slack, so on some main-lobe flank radials a zone that runs to the end of the search can't be flagged. On real sites with a deliberately shrunk search area, the check caught 14 of 15 truncated cases; the miss was a zone detached from the receiver that starts past the edge, which no edge-based check can see.

## Ground truth on real sites (author)

The same 10 real sites (labels kept out of this public repo), 5 km grid, pipeline `641d6b4`. Truth: each site's zone at the default `sim_scale_factor` 5. The same sites rerun with factors 2.5, 1.5, and 1.0 (reach exactly 0.5, 0.3, and 0.2 times). A site is truncated at a factor when its true zone lies more than 1 km past that run's reach on some azimuth.

| Factor | Truncated | Caught | Missed | Flagged, not truncated |
| --- | --- | --- | --- | --- |
| 2.5 | 4 | 4 | 0 | 0 |
| 1.5 | 5 | 4 | 1 | 0 |
| 1.0 | 6 | 6 | 0 | 2 |
| All | 15 | 14 | 1 | 2 |

The polygon check in `p2_zones_rev1` caught 14 of 15 too and missed the same case. Caveat: the truth is itself a finite search; at factor 5 the largest kept-to-reach ratio was 0.88.

## Findings

### RT-01: some radials can't be flagged when the zone runs to the end of the search (critical) — CONFIRMED

- **Location:** `p2p/src/p2_boundary_check_rev1.m` lines 92-94 (spherical `distance`), 99-101 (linear `interp1` of the reach), 102 (limit). The grid: `src/hybrid_radial_reach_rev1.m` (nearest table row, ties to the larger reach) and `src/hybrid_radial_points_rev1.m:91-92` (`reckon` on `wgs84Ellipsoid("km")`).
- **Evidence:** the grid's last point on a radial is `floor(R/g)*g`, which can be 0.1 km above the limit `R - g`. The check's reach can exceed the radial's real extent: a WGS84 radial at 44.347 degrees reads 44.230 degrees on the sphere at 38.5 N (on a main-lobe flank the reach read is up to 1.16 times the radial's); an eastward point at 90.00 km on WGS84 reads 89.78 km; the integer-degree table's nearest-row reach differs from the interpolated one. The reviewer's test `test_rt_boundary_false_negatives.m` has three synthetic sites whose zone runs past the search on one flank radial; all three pass at `641d6b4` (reproduced by the author) and are flagged with the reviewer's trial fix (WGS84 distance and azimuth, and the grid's nearest-row reach). In a scan of 60 synthetic sites, 20 (F.1245 table) and 44 (integer-degree table) had at least one radial that can't be flagged; with both fixes, 0 and 5 (the 5 are radials cut by the buffer polygon).
- **Failure scenario:** terrain lets a zone run to the edge of the search along one flank of the main lobe; the site passes. On the 10 real sites, the truncated zones spanned many degrees, so this didn't cause a miss there.
- **Suggested fix:** WGS84 distance and azimuth; the reach from `hybrid_radial_reach_rev1`; better, have part 0 record each point's radial and step, and flag a kept point that is the last step of a radial the clip didn't cut.

### RT-07: a zone detached from the receiver is invisible (major) — CONFIRMED on real data

- **Location:** the method (the check looks only at kept points inside the search).
- **Evidence:** the miss above: at factor 1.5 (reach 64.8 km on the affected azimuths), the site's true zone lies 80-131 km out on 29 azimuths and is absent inside 64.8 km; kept points in the run reach only 0.69 of the reach. Margins at the search edge don't predict it: the missed site's outer band peaked at -15.8 dB while correctly passed sites reached -2.2 dB, so no margin threshold separates them.
- **Suggested fix:** probe beyond the reach: a sparse ring of points every 5 degrees at 1.1, 1.25, and 1.5 times the reach (216 path loss points per site), flagged insufficient if any probe exceeds. Simulated with the default run's points as stand-ins for the probes: probes alone catch 13 of 15, the check alone 14 of 15, the two together 15 of 15. One probe hit fell on a site that isn't truncated (a 16 km reach, where the 2.5 km stand-in tolerance is coarse). Needs a part 0 and part 1 change.

### RT-04: the tests don't vary the reach with azimuth (major, test gap) — CONFIRMED

- **Evidence:** three mutants pass all 10 boundary tests (reproduced): reach replaced by the table's largest reach (m4), the 0/360 wrap removed (m5), and `previous` instead of `linear` interpolation (m9). The other six mutants are caught.
- **Suggested fix:** add keyhole-table tests (the RT-01 cases), on part 0's real grid.

### RT-02: the square grid can miss a narrow beam (major) — PLAUSIBLE

- **Location:** `p2_boundary_check_rev1.m` lines 101-104, square layout (two or more receive points).
- **Evidence (reviewer):** two receive points 5 km apart, F.1245 D/lambda 70, 10 km grid: the farthest point within 0.25 degrees of boresight was 122.8 km against a 174.5 km reach; a zone confined to that beam and running to 226.8 km passed. The author's rerun at another boresight (90 degrees) had a point on the boresight and was flagged, so the case depends on geometry: at 174 km a 10 km spacing spans about 3.3 degrees, wider than the beam.
- **Suggested fix:** for the square layout, also flag a bin whose farthest sampled point is well short of the reach while a kept point lies within one step of it.

### RT-08: one-grid-step limit flags small, complete zones (minor) — CONFIRMED on real data

- **Evidence:** at factor 1.0, two sites whose true zones stay inside 0.92 and 0.85 of the reach were flagged; with a 5 km grid and a small reach, `reach - 5 km` is below `0.9*reach`. One of the two zones was found only by the smaller run's grid.
- **Suggested fix:** keep it (it errs safe), and say so in the help text; or use the step test only where the reach is at least ten grid steps.

### RT-03: a clip just inside 0.9 times the reach raises a false alarm (minor) — PLAUSIBLE

- **Evidence (reviewer, not reproduced):** a synthetic coastal receiver, reach 120 km, 5 km grid: a zone running to the US + 50 km clip at 110.4 km was flagged (limit 108 km); with a 125 km reach it passed.
- **Suggested fix:** don't flag a bin whose farthest point searched is below the grid's last step for that reach.

### RT-05: radials with a reach under one grid step get few or no points (minor) — PLAUSIBLE

- **Evidence (reviewer, not reproduced):** reach 8 km behind the antenna: 0 points with a 10 km grid, 4 with 5 km, 18 with 2.5 km. Neither the zones nor the check see that sector.

### RT-06: table azimuths within floating-point distance crash the check (minor) — CONFIRMED

- **Location:** `p2_boundary_check_rev1.m` lines 99-101, and the same pattern in `p2p/src/p2_nearest_azimuth_rev1.m`.
- **Evidence:** a table holding 45.3 and a 0.1-degree row 7e-15 away stops with `MATLAB:griddedInterpolant:NonUniqueCompVecsPtsErrId` (reproduced). `p2_margin_rev1` fails on the same table first, and real `gs_azimuth` values are full-precision bearings, so this is unlikely in practice.
- **Suggested fix:** `uniquetol` on `mod(az, 360)` in both functions.

## Checks run

| Check | Result |
| --- | --- |
| Ground truth, 10 real sites, factors 2.5, 1.5, 1.0 | 14 of 15 truncations caught; 2 flags on complete zones |
| Edge margin as a predictor | Doesn't separate the miss (-15.8 dB) from correct passes (up to -2.2 dB) |
| Probe ring, simulated | 15 of 15 with the check |
| Reviewer's false-negative tests at `641d6b4` | 3 of 3 fail (reproduced); pass with the trial fix |
| Zone 1.3 times the reach on every azimuth (reviewer) | Flagged for 10, 5, 2.5 km grids, radial and square layouts, both table types |
| Part 2 wiring (reviewer, traced) | Right margin column, mitigation, table, and grid spacing per zone row; nothing kept gives "none" |
| Mutation check | 6 of 9 caught (reproduced) |

## Not run

- The part 2 skip path was traced, not executed.
- The square layout wasn't scanned for blind bins beyond single cases; RT-02 wasn't reproduced.
- `reach_bound` sizing (mode 1), antimeridian sites.
- Real probes computed by part 1 (the probe ring was simulated with existing points).

## Refuted

6 candidate findings were dropped, including a miss from nearest-receiver assignment, wrap at 0/360 degrees, the skip path losing the boundary result, and a part 0 / part 2 grid spacing mismatch.
