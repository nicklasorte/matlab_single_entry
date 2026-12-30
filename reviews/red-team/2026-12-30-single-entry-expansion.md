# Red team review: single-entry expansion, steps 0 to 2

DRAFT//PRE-DECISIONAL

- **Date:** 2026-12-30
- **Target:** `matlab_single_entry` `9431601` on `single-entry-expansion`, against `39b24c2`
- **Reviewer:** independent agent. It didn't write the code. It ran everything in MATLAB R2025b on made-up sites
- **Verdict at `9431601`: don't ship.** 1 critical, 1 major, and 5 minor findings. All are confirmed, and all are fixed in the commit that adds this review
- **Not covered:** step 3 (land only), built after `9431601`, and the fixes themselves

## Findings and fixes

| ID | Severity | Finding | Fix |
|---|---|---|---|
| RT-401 | Critical | A `tabulated` pattern whose peak isn't at `gs_azimuth` could miss its own beam. The grid's lines started on `gs_azimuth`, and thinning took out the close points on other lines. For one 1 degree beam at 45 degrees, the zone reached 2 km instead of 14 km, with no message | The lines start on the peak, and a table keeps every line |
| RT-402 | Major | A new column with another letter case, such as `rx_loss_db`, was ignored. In the test, 5 dB of loss disappeared | `check_option_names_rev1` stops on a near miss |
| RT-403 | Minor | Part 0 lays its lines on WGS84, and Part 2 read azimuths on a sphere, up to 0.12 degrees off. A beam that falls 12 dB in a degree lost 1.2 dB on its strongest line | The two new patterns use WGS84 in Part 2. Older patterns keep their rule, so their results don't change |
| RT-404 | Minor | A `gs_azimuth` of `'5'`, as text, aimed the antenna at 53 degrees | Text stops |
| RT-405 | Minor | A typed `dpa_second_threshold` was accepted with `limit_rule` `exact` | It stops |
| RT-406 | Minor | An old row with two `Antenna_Pattern_Str` columns stopped. It ran before | It runs again |
| RT-407 | Minor | The plan said that `exact` stops for radio astronomy rows, and the frozen run said that it compares every number. Neither was true | The plan is corrected. Rows with a second I/N, a typed limit, and Part 2's summary table are frozen too, and the help lists what isn't |

The tests are in `p2p/tests/test_part0_sector_rev1.m` and `tests/test_rx_limit_rev1.m`.

## Checks run by the reviewer

| Check | Result |
|---|---|
| Tests of the changed code | 83 of 83 passed |
| Frozen results | 4 of 4 passed |
| Old and new Part 0 on 160 random older rows | 150 the same to the last bit. The other 10 are RT-406 |
| `sector_gain_rev1` against an exact search: 400 random sectors, 16,000 azimuths | No difference over 1e-6 dB |
| Planted errors | 13 of 18 caught. Tests now cover four of the five that survived. The fifth, pattern angles before the sector's start missing from the azimuth table, is worth at most 0.05 degrees of the pattern's slope |
| Private data in the diff | None found |

No test ran a new input through Parts 1 and 2, which is why RT-401 and RT-403 weren't caught.
`one_beam_two_ways_through_part_2` does now.

## Not run

The full suite, Parts 4 to 7, the compiled app, `tf_itm_dll` 1, basemap plots, and the new patterns on a square grid in Part 2.
