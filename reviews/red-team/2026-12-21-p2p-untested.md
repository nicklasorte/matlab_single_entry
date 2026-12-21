# Red team review: matlab_single_entry p2p untested code

DRAFT//PRE-DECISIONAL

- Date: December 21, 2026
- Target: nicklasorte/matlab_single_entry@6de06fd (main), folder `p2p/`
- Reviewer: independent agent (didn't write the code)
- Verdict: **ship with fixes**

## Summary

Part 0 has two major defects that the existing tests miss. Both were
reproduced end to end on synthetic Kansas sites with MATLAB R2025b:

1. A row with `TF_Custom_Ant_Pattern = 0` (the default in
   `cell_sim_data_columns_rev1`) stops part 0 with an undefined variable. When
   it runs after an Appendix 8 row in the same call, it silently inherits that
   row's pattern name and adds the antenna gain to the required path loss a
   second time.
2. The base buffer cache (`<label>_base_buffer_<km>km.mat`) is keyed by the
   label and the reach only, and nothing ever deletes it, not even
   `tf_recalc = 1`. After a receive point moves, part 0 lays the new sim
   points inside the old buffer: 48 points instead of 93 for a one-point site
   moved 44 km, and an unchanged grid for a two-point site.

Five minor findings follow: a dependency CSV reader that drops rows when a
pinned hash looks like a number, a square Appendix 8 pattern that compares
azimuth with elevation (inherited from rev10, off by default), a convex hull
that breaks at the antimeridian, a part 0 seed that repeats across start
times, and two latent edge cases (multipart polylines, git worktrees).

The Appendix 8 branch (path a) itself is correct for the default
`tf_ant_square = 0`: gain versus azimuth matches `antenna_ap8_annex3_rev1` by
hand at four azimuths, the azimuth wraps at 360 degrees, and the threshold
doesn't count the gain twice.

Test strength is weak for the in-scope helpers: of six single-line mutations,
the existing part 0, part 1, wrapper, and run-script tests caught one.

## Findings

### RT-01: Non-custom antenna rows crash part 0, and after an Appendix 8 row they count the gain twice (major) — CONFIRMED

- Location: `p2p/src/part0_grid_pts_azi_pathloss_folders_rev13_custant.m`
  line 624 (`if matches(temp_str_ant_pattern,'itu_antenna_appendix8_annex3')`).
  `temp_str_ant_pattern` is set only inside the `tf_custom_ant_pat==1` branch
  (line 378). Inherited from lib rev10 line 522.
- Evidence (batch job, `scratch/rt_job_noncustom.m`):
  - One location, `TF_Custom_Ant_Pattern = 0`, omni (`ant_hor_beamwidth` 360):
    `MATLAB:UndefinedFunction: Unrecognized function or variable 'temp_str_ant_pattern'`.
  - Two locations in one call (R1_A Appendix 8, R1_B non-custom omni), six
    runs: four errored as above (R1_B first); two stopped with
    `p2p:ReachBound: R1_B: the Rev folder's area-mode table tops out at 246.5 dB, below the 251.8 dB required`
    (R1_A first). R1_B's threshold already includes its receive gain, and the
    leaked name skips the normalization, so the gain is added again.
- Failure scenario: any cell_sim_data built with the generic column defaults
  (`TF_Custom_Ant_Pattern` default 0) stops part 0. Mixed with an Appendix 8
  location, and with an area-mode table that reaches far enough, the zone is
  silently sized for a required path loss about `rx_ant_gain_mb` dB too high.
- Suggested fix: set `temp_str_ant_pattern = ''` before line 375 for every
  location (or read `Antenna_Pattern_Str` once per row), and add a part 0
  test with `TF_Custom_Ant_Pattern = 0`.
- Failing test: `tests/test_rt_part0_rev13_paths.m`, `rt01_non_custom_pattern_runs`
  (Mac: `/Users/nicklasorte/github/_claude_stage/rt_untested/scratch/rt_tests/`).
  Output on 6de06fd: errored, `MATLAB:UndefinedFunction ... (line 624)`.

### RT-02: Part 0 reuses a stale base buffer after a receive point moves, even with tf_recalc = 1 (major) — CONFIRMED

- Location: `p2p/src/base_buffer_azi_multi_rev5.m` lines 26-32 (cache name
  `<label>_base_buffer_<ceil(max reach)>km.mat`, no point or azimuth data in
  the key); `part0_grid_pts_azi_pathloss_folders_rev13_custant.m` line 217
  deletes only the square-grid cache on `tf_recalc = 1`, and nothing deletes
  the buffer. The square grid cache in `wrapper_grid_points_rev3_outside_USA`
  has the same key problem when `tf_recalc = 0`.
- Evidence (batch jobs `scratch/rt_job_stale.m`, `rt_job_stale2.m`): receive
  point and polygon moved 0.5 degrees east (about 44 km) in cell_sim_data.
  - One point (radial layout): first run 93 sim points (mean longitude
    -98.0713); after the edit, 48 points (mean -98.0310), the same with
    `tf_recalc = 1`; a fresh Rev folder at the moved point gives 93 points
    (mean -97.5713).
  - Two points (square layout): buffer mean longitude -98.8205 before, after
    the edit, and after `tf_recalc = 1`; sim points identical (149, mean
    -98.0246) in all three runs, though the receive points moved 0.5 degrees.
  - Unit: two calls with label `SYN`, the same 30 km reach, points 1 degree
    apart: the second call returns the first buffer (`isequal` true).
- Failure scenario: Nick corrects a site's coordinates (the RT-08 rewrite of
  `_base_protection_pts.mat` is meant to carry that through). Part 1 passes
  its checks (it compares heights and the receive file, not geometry), and
  part 2 builds a zone from sim points clipped to, or laid around, the old
  location.
- Suggested fix: put a hash of `base_protection_pts` and
  `azi_required_pathloss` in both cache names (or store them in the cache and
  compare on load), and delete `<label>_base_buffer_*km.mat` with the grid
  cache when `tf_recalc = 1` or the row changed.
- Failing tests: `tests/test_rt_untested_units.m` `rt02_base_buffer_cache_follows_points`
  (actual shift 0 degrees, expected 1); `tests/test_rt_part0_rev13_paths.m`
  `rt02_moved_point_moves_sim_points` (actual 48x5, expected 93x5).

### RT-03: A pinned hash that looks like a number drops every earlier dependency row (minor) — CONFIRMED

- Location: `p2p/src/p2p_pinned_commit_rev1.m` lines 34-36; the same reader
  is in `p2p/setup_p2p_rev1.m`.
- Evidence: `detectImportOptions` treats a row whose `ref` parses as a number
  (`4417e12`, `0812345`) as the first data line, so the rows above it vanish
  even after `setvartype(..., "string")`. With the real three rows plus
  `new_lib,...,4417e12`, all three real names give `p2p:Dependency ... isn't
  listed once`; with `a417c12` all four read correctly. Padded refs
  (`  0812345  `) read correctly.
- Failure scenario: about 4 percent of new short hashes are all digits, and
  more are digits with one `e`. Part 1 then stops at its digest step, and
  setup reads only the rows from the numeric one on (PLAUSIBLE, not run:
  setup would skip cloning the earlier repos without a message).
- Suggested fix: set `o.DataLines = [2 Inf]` and `o.VariableNamesLine = 1`
  after `detectImportOptions` (or read with `readcell`), in both files.
- Failing test: `tests/test_rt_pinned_commit.m` `rt01_numeric_looking_ref_drops_rows`
  (errored, `p2p:Dependency`).

### RT-04: The square Appendix 8 rule compares azimuth with elevation (minor) — CONFIRMED

- Location: `p2p/src/part0_appendix8_azi_gain_rev2.m` lines 27-31
  (`delta_ele = abs(gs_azimuth - gs_elevation)`), ported unchanged from lib
  rev10 line 365.
- Evidence: 3.0 m dish, 45 dBi, 7125 MHz (D/lambda 71.3, back lobe
  10 - 10 log10(71.3) = -8.53 dBi). `tf_square = 1`, boresight 10 degrees,
  elevation 5 degrees: 15.99 dBi (G at 5 degrees) at azimuths 10, 100 and
  190. End to end (Rev201, elevation 2 degrees): 10.89 dBi (G at 8 degrees)
  on every azimuth outside the main lobe, against -8.53 dBi with
  `tf_square = 0`.
- Failure scenario: off by default (`tf_ant_square` 0 in
  `cell_sim_data_columns_rev1`; the P2P builder doesn't set it). A row with
  `tf_ant_square = 1` and a boresight azimuth near its elevation gets a
  near-main-lobe gain all around, which inflates the zone in every direction.
- Suggested fix: confirm the intended square rule with Nick (likely
  `max(delta_azi, gs_elevation)`), or reject `tf_ant_square = 1` for P2P rows.
- Failing test: `tests/test_rt_untested_units.m` `rt01_square_pattern_back_lobe`
  (actual 15.9949 dBi, expected -8.5309 dBi).

### RT-05: Sites near the antimeridian get a buffer and grid that span the globe (minor) — CONFIRMED

- Location: `p2p/src/base_buffer_azi_multi_rev5.m` line 45 (`convhull(lon, lat)`
  in raw longitude); `grid_points_app_rev2.m` and
  `wrapper_grid_points_rev3_outside_USA.m` then work in raw longitude too.
- Evidence: two receive points at 51.9 N, 179.95 E and 179.98 E (made up),
  30 km reach: buffer longitudes -179.997 to 179.996, polygon area
  211.8 deg^2 (expected about 0.4). The square grid from that buffer has 9
  points, 6 of them more than 60 km from the site, the farthest 8,529 km.
- Failure scenario: a two-point site in the western Aleutians (Nick's study
  covers all US&P).
- Suggested fix: unwrap longitudes about the first receive point
  (`unwrap` in radians or `wrapTo180(lon - lon0) + lon0`) before `convhull`
  and the grid, and wrap the outputs back.
- Failing test: `tests/test_rt_untested_units.m` `rt03_base_buffer_antimeridian`
  (actual 211.8 deg^2, limit 1).

### RT-06: Part 0 seeds its folder order from sum(100*clock), which repeats (minor) — CONFIRMED

- Location: `part0_grid_pts_azi_pathloss_folders_rev13_custant.m` line 129
  (`reset(RandStream.getGlobalStream,sum(100*clock))`). Part 1 and part 2
  moved to `process_rand_stream_rev1` (RT-03 of December 19); part 0 didn't.
- Evidence: 12:01:30.25, 12:02:29.25 and 13:00:30.25 on one day all sum to
  210225 and give the same `randperm(10)`. A fractional sum is truncated
  (210225.5 gives the 210225 stream). `process_rand_stream_rev1` gave 200
  unique seeds in 200 calls.
- Failure scenario: servers started together (or at matching clock sums)
  walk locations in the same order and compute the same folder at once,
  wasting time and racing on the same files. Impact on results: PLAUSIBLE
  only (the saves retry; not reproduced).
- Suggested fix: `randperm(process_rand_stream_rev1(), num_folders)`.
- Failing test: `tests/test_rt_untested_units.m` `rt07_part0_seed_not_clock_sum`.

### RT-07: curvspace_app_rev2 bridges NaN-separated parts with a made-up segment (minor, latent) — CONFIRMED

- Location: `p2p/src/curvspace_app_rev2.m` lines 27-30 (NaN rows and the row
  after them are dropped, and the jump between parts gets the length of the
  next segment).
- Evidence: `[0 0; 0 1; NaN NaN; 5 5; 5 6]`, N = 5, returns `(2.5, 3.5)`,
  which is on neither part. `grid_points_app_rev2` on a two-region polygon
  returns 151 points, 47 of them neither inside nor on the polygon. The
  original `curvspace_app` errors on the same input.
- Failure scenario: none today; `wrapper_grid_points_rev3_outside_USA` takes
  the convex hull of a multi-region polygon first. Any new caller that passes
  a multi-region polygon gets edge points off the polygon without an error.
- Suggested fix: error on NaN rows (as the original effectively does) or walk
  each part separately.
- Failing test: `tests/test_rt_untested_units.m` `rt06_curvspace_multipart`.

### RT-08: p2p_pinned_commit_rev1 can't read a git worktree on a branch (minor) — CONFIRMED

- Location: `p2p/src/p2p_pinned_commit_rev1.m` `head_commit`, lines 61-70: it
  looks for the branch ref only inside the worktree's own git folder, not in
  the common dir that `commondir` names.
- Evidence: fake worktree layout, `HEAD` = `ref: refs/heads/feature`, ref in
  `<main>/.git/refs/heads/feature`: `p2p:Dependency: Can't read the
  checked-out commit`. Detached HEAD, packed refs only, and a relative
  submodule `gitdir:` all read correctly. A `HEAD` shorter than 7 characters
  gives `MATLAB:string:PositionOutOfRange` instead of `p2p:Dependency`.
- Failure scenario: Nick runs from a `git worktree add` copy; part 1 stops
  with a message that blames a missing `.git` folder.
- Suggested fix: read `commondir` when present and look up the ref (loose,
  then packed) there; check `strlength(c) >= 7`.
- Failing test: `tests/test_rt_pinned_commit.m` `rt02_worktree_branch`.

## Test strength (mutation check)

Each mutant is a copy of `p2p/` with one exact text replacement (asserted to
match once), run against `test_part0_rev12_e2e`, `test_part0_rev13`,
`test_wrapper_rev20_e2e`, `test_part1_rev17` and `test_run_7ghz_p2p_rev1`
(54 tests) in a batch job.

| Mutant | Change | Caught by existing tests |
| --- | --- | --- |
| m1 | `part0_appendix8_azi_gain_rev2`: no 360 wrap | No |
| m2 | `curvspace_app_rev2`: `"linear"` to `"nearest"` | No |
| m3 | `base_buffer_azi_multi_rev5`: buffer radius halved | Yes (1 test: `test_part0_rev13/bound_points_match_factor_points`) |
| m4 | `p2p_pinned_commit_rev1`: 6-character hash | No |
| m5 | `grid_points_app_rev2`: inside test inverted | No |
| m6 | `wrapper_grid_points_rev3_outside_USA`: lower-48 clip removed | No |

Caveat: in the mutant layout (p2p copied, the rest symlinked), 9 tests fail
and 11 are incomplete on the unmutated copy too (seadlib, pool-dependent
part 1 tests, and every `test_run_7ghz_p2p_rev1` test), so those tests could
not catch m4. The square-grid path (m5, m6) is reached by no existing test:
every test site has one receive point.

## Vectorization candidates

Not findings. The in-scope helpers are already vectorized.

- `part0_grid_pts_azi_pathloss_folders_rev13_custant.m:87-101`: status loop
  per location, one `load` each; could compare markers in one pass.
- `part0_grid_pts_azi_pathloss_folders_rev13_custant.m:170, 188, 196, 236, 293, 407, 430, 475, 513, 532, 587, 600, 693, 718, 775, 789, 803`:
  unbounded `while retry` loops for `cd`, `mkdir` and `save`; one bounded
  retry helper would replace them (and remove the hang risk).
- `part0_grid_pts_azi_pathloss_folders_rev13_custant.m:555-576`: the
  non-custom pattern is stitched from three pieces with `nearestpoint_app`;
  one `interp1` over 0:360 with wrap would do it.
- `part1_calc_pathloss_clutter2108_dist_max64_rev17.m:322`: serial loop over
  receive points, each through the chunk cache; multi-point sites could batch
  all points' paths into one cache call.
- `part1_calc_pathloss_clutter2108_dist_max64_rev17.m:299, 348`: `arrayfun`
  of `final_point_ready_rev1` over points (file checks; small).

## Checks run

| Check | Function or path | Result |
| --- | --- | --- |
| Appendix 8 branch end to end, `tf_ant_square` 0 and 1 (Rev201, Rev202) | rev13 lines 453-525, `part0_appendix8_pattern_rev1`, `part0_appendix8_azi_gain_rev2` | Runs; gain at azimuths 10, 55, 100, 190 matches `antenna_ap8_annex3_rev1` by hand; square rule wrong (RT-04) |
| Threshold counts Appendix 8 gain once | `part0_dpa_threshold_rev1` | Correct: threshold -107.26 dB equals the hand value with 0 dB receive gain |
| Azimuth wrap 0/360 | `part0_appendix8_azi_gain_rev2` | Correct: gain at 0 equals gain at 360; boresight 355 gives G(10 deg) = 8.469 dBi at azimuth 5 |
| Non-custom pattern, one and two locations | rev13 line 624 | RT-01 |
| Moved receive point, one and two points, `tf_recalc` 0 and 1 | `base_buffer_azi_multi_rev5`, `wrapper_grid_points_rev3_outside_USA` | RT-02 |
| Antimeridian, two points | `base_buffer_azi_multi_rev5`, `wrapper_grid_points_rev3_outside_USA` | RT-05 |
| NaN-separated polyline, duplicate-only polyline | `curvspace_app_rev2`, `grid_points_app_rev2` | RT-07; duplicates return the point N times (fine) |
| Packed refs, detached HEAD, relative gitdir, worktree, short HEAD | `p2p_pinned_commit_rev1` | RT-08; others correct |
| CSV quotes, padding, CR, numeric and exponent-like refs | `p2p_pinned_commit_rev1` | RT-03 |
| Seed uniqueness | `process_rand_stream_rev1` | 200 unique of 200 |
| Clock-sum seed | rev13 line 129 | RT-06 |
| Mutation check, 6 mutants | in-scope helpers | 1 of 6 caught |
| Read tests for untested branches | part 1 rev17, wrapper rev20 | Untested: `parallel_flag = 1` pool creation (part 1 lines 165-170), wrapper pool deletion and `tf_itm_dll` mismatch branch |

All runs: MATLAB R2025b on Nick's Mac, clone of 6de06fd in
`/Users/nicklasorte/github/_claude_stage/rt_untested/mse`, scratch helpers in
`.../rt_untested/scratch`, synthetic sites from `test_part0_rev12_e2e.links`
and made-up coordinates.

## Not run

- SEADLib (`tf_itm_dll = 1`): Windows only.
- `parallel_flag = 1` in part 1 (pool creation) and the wrapper (it deletes
  the current pool at the end, including one the caller opened): needs a pool
  in a batch job; read only.
- Wrapper `tf_itm_dll` mismatch branch: read only; it prints a message and
  continues with an area-mode table built by the other engine (PLAUSIBLE
  design gap, not reported as a finding).
- Receive points at the poles.
- `setup_p2p_rev1` with a numeric-looking ref (would try to clone a made-up
  URL); the shared reader is shown failing in RT-03.

## Refuted (6)

Appendix 8 gain counted twice (the threshold zeroes the receive gain for
that pattern); azimuth wrap at 0/360 in the Appendix 8 gain; seed reuse in
`process_rand_stream_rev1`; packed-refs, detached-HEAD and relative-gitdir
reads; padded CSV refs; point ordering of the multi-point buffer (matches the
rev4 order, convex hull unchanged).
