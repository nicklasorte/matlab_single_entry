# Red team review: 7125-7400 MHz base station band and OOBE mask boundaries

DRAFT//PRE-DECISIONAL.

- **Date:** 2026-12-21
- **Target:** matlab_single_entry `1bdba74..fd3c2af` (`src/oobe_eirp_mask_rev1.m`, the transmitter defaults in `p2p/src/init_p2p_rev_folder_rev1.m` and `p2p/src/p2p_cell_sim_data_rev1.m`, and their tests)
- **Reviewer:** independent agent (same model family as the author; it saw the code, the claims, and the pass conditions, not the drafting). A human or a different model should also review results built on this code before they leave NTIA.
- **Verdict:** ship with fixes. The fixes are in `cf27b41` (tests), `0755e41` (fixes), and `e25ac8e` (vectorized mask).
- **Prior review:** none for this code (`2026-12-21-p2p-untested.md` covers other functions).

## Summary

The new defaults build the right mask, and the pipeline FDR matches an independent integration within 0.02 dB at both band edges, in band, and out of band. The serious problem was in the new boundary points: a channel edge that isn't exact in floating point stopped the mask with `single_entry:OOBEMask`, or put its step in the wrong place, which moved FDR by up to 1.7 dB. The tests also missed three mutants of the defaults, and the runner reused a Rev folder built under the old defaults.

## Findings

### RT-01: a decimal channel edge stops the mask or misplaces its step (major) — CONFIRMED, fixed

- **Location:** `src/oobe_eirp_mask_rev1.m` (at `fd3c2af`: the edge point, the in-band test `off <= bw/2`, and the segment test on `f = center + off`).
- **Evidence:** `(center + bw/2) - center` isn't `bw/2` for many decimal inputs (275.2 MHz at 7262.4 MHz is 3.7e-13 MHz larger). 275.2 MHz at 7262.4 MHz and 100.2 MHz at 7349.9 MHz stopped with "No OOBE segment covers 7400 MHz". 100.2 MHz at 7300.1 MHz with a segment starting at the edge ran, but stepped between two points 9e-13 MHz apart instead of over 0.1 MHz; FDR was 1.68 dB higher for a 10 MHz receiver at 55.1 MHz separation. Reproduced by the author before the fix.
- **Failure scenario:** a channel-plan edge such as 7124.8 MHz, or a 100.2 MHz carrier, stops `init_p2p_rev_folder_rev1`, or changes FDR silently.
- **Fix:** offsets are rounded to 1e-9 MHz, and every in-band and segment test is made on offsets (`0755e41`). The segment loop is now one offsets-by-segments comparison (`e25ac8e`), identical to the loop, about 3 times faster.
- **Tests:** `test_fdr_receivers_rev1/decimal_edges_stay_in_band`, `decimal_edge_keeps_the_ramp`, `matches_a_per_segment_loop` (fail at `fd3c2af`, pass at `e25ac8e`).

### RT-02: the tests don't pin the conducted-power and center defaults (minor) — CONFIRMED, fixed

- **Location:** `p2p/tests/test_init_p2p_rev_folder_rev1.m` (at `fd3c2af`).
- **Evidence:** three mutants passed every suite: `init_p2p_rev_folder_rev1` conducted power 37.5 dBm (FDR at a 30 MHz receiver at 7450 MHz fell 4.39 dB), and `p2p_cell_sim_data_rev1` center 7350 MHz or conducted power 37.5 dBm.
- **Fix:** `defaults_are_the_7125_7400_band` checks both builders' defaults against an explicit 275 MHz, 7262.5 MHz, 41.893 dBm call. It fails on all three mutants.

### RT-03: the runner reuses a Rev folder built at another pipeline commit (major) — PLAUSIBLE in review, CONFIRMED by test, fixed

- **Location:** `run_7ghz_p2p_rev1.m`, the reuse key in step 4 and `build_or_reuse_rev_folder`.
- **Evidence:** the key held the workbook hash, locations, explicit options, and the ITM flag, not the pipeline commit. A Rev folder built with the 100 MHz carrier at 7350 MHz was reused under the new defaults with its old FDR and 62.5 dBm EIRP.
- **Fix:** the key now holds the pipeline commit; another commit stops with `p2pRun:RevFolderInputs` (`0755e41`). Rev folders built before this change are refused: start a new one.
- **Test:** `test_run_7ghz_p2p_rev1/rev_folder_refused_at_another_commit` (fails at `cf27b41`, passes at `0755e41`).

## Pass conditions

| ID | Condition | Result |
| --- | --- | --- |
| P1 | Root and p2p suites pass | Pass at `e25ac8e`: root 129 of 130 (1 filtered), p2p 222 of 234 on the work branch (12 filtered, 2 runner tests that need a `main` branch, which pass on main) |
| P2 | One point on each boundary, edge in band, segment ends in their segment | Failed at `fd3c2af` for decimal edges (RT-01); pass at `e25ac8e` |
| P3 | Pipeline FDR within 0.05 dB of an independent integration at both edges, in band, out of band | Pass: 0.016 dB or less at the edges, under 3e-5 dB elsewhere; the lower edge mirrors the upper |
| P4 | In-band FDR = 10log10(275/bw) within 0.1 dB | Pass: 9.607 against 9.622 dB (30 MHz) |
| P5 | Default EIRP 42.5 + 10log10(275) dBm, in-band EIRP per MHz unchanged | Pass: 66.8933 dBm; 70.8154 dBm/MHz for both widths |
| P6 | Nothing else assumes 100 MHz at 7350 MHz | Pass, except the Rev folder reuse path (RT-03) |
| P7 | Mutation check | 5 of 8 caught at `fd3c2af`; the 3 misses (RT-02) are caught at `e25ac8e` |

## Not run

- SEADLib, display, and parallel tests: filtered on the Mac test copies.
- Parts 0 to 2 at many decimal carriers: covered at the mask and FDR level only.

## Refuted

6 candidate findings were dropped, including OOBE EIRP differences that come from the array correlation scaling with bandwidth (an open question in the private plan, out of scope here) and a near-duplicate-offset concern in `fdr_mask_from_psd_rev1`.

## Observation

For a receiver whose passband starts at the band edge, FDR depends on the 0.1 MHz ramp the mask uses past each boundary (from the reference code). Shrinking it to 0.001 MHz changes FDR by 1.66 dB (10 MHz receiver), 0.63 dB (30 MHz), and 0.39 dB (50 MHz). The method write-up should state this.
