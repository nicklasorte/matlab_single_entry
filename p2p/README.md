# 7 GHz point-to-point coordination zones

DRAFT//PRE-DECISIONAL.

This folder holds a pipeline that turns a workbook of fixed point-to-point
(P2P) links into a coordination zone around each link end, and counts the
census population inside each zone. One file runs all of it:
[`run_7ghz_p2p_rev1.m`](../run_7ghz_p2p_rev1.m) at the top of this repo.

## Run it

You need:

- MATLAB R2025b or later with the Mapping, Statistics and Machine Learning,
  and Phased Array System toolboxes. Parallel Computing Toolbox is needed
  only when `workers` is more than 0.
- Internet access to github.com. The runner downloads the code it needs.
- The links workbook, from whoever asked you to run the analysis. It isn't
  in this repo.

Steps:

1. Download [`run_7ghz_p2p_rev1.m`](../run_7ghz_p2p_rev1.m). You don't need
   to clone this repo.
1. Open it in MATLAB and set the values under **Settings**:
   - `workbook`: the links workbook, or leave it empty to pick the file
     when you run.
   - `rev_folder`: an empty folder named `Rev<number>`, for example
     `C:\p2p\Rev1`. Results go here.
   - `workers`: the number of parallel workers for path loss, or `0`.
1. Press **Run**.

To recreate someone else's run exactly, set `handoff_folder` to the folder
they sent you (the workbook, `run_settings.csv`, and
`reference_summary.csv`) and set `rev_folder`. The runner uses their code
commit and settings, and when it finishes it tells you whether your
results match theirs.

To send your own run to someone else, set `make_handoff` to an empty
folder before you run.

## What the runner does

1. Checks MATLAB, the toolboxes, and the settings before downloading
   anything.
1. Downloads this repo (with its submodules) into the code folder, by
   default `p2p_code` next to the Rev folder, at `pipeline_ref`. `"main"`
   is the newest code; a commit hash holds the code at that commit, and the
   runner tells you when newer code exists.
1. Downloads the other public repos at the commits listed in
   [`config/dependencies_p2p_rev1.csv`](config/dependencies_p2p_rev1.csv)
   (`setup_p2p_rev1`), and tells you when any of them has newer commits.
1. Reads the workbook, builds `cell_sim_data` (one row per link end), and
   writes the Rev folder. A Rev folder built from a different workbook or
   different settings is refused.
1. Writes a run record (MATLAB release, every repo commit, the workbook's
   SHA-256, and the settings), then runs part 0 (simulation points and
   required path loss), part 1 (ITM path loss), and part 2 (zones and
   population).
1. Writes `results_summary.csv`: for each site, mitigation, and
   reliability, the number of kept points, the farthest distance, the
   largest margin, and the population inside the convex and radial zones.

A second run with the same inputs picks up where the last one stopped and
recomputes nothing that is already finished.

## Time and disk

With `tf_itm_dll = false`, path loss uses
[matlab_itm](https://github.com/nicklasorte/matlab_itm), which downloads
USGS 3DEP terrain the first time each area is used. For many sites, the
first run can take hours and tens of GB of disk. Set `terrain_folder` to
keep the terrain somewhere with room. On Windows, `tf_itm_dll = true`
uses the SEADLib ITM DLL with USGS terrain in `seadlib_dir` instead.

## Keep the results private

The links workbook and everything in the Rev folder are study data. Don't
commit them to this or any public repo.

## Layout

| Path | What it holds |
| --- | --- |
| `src/` | The pipeline functions (parts 0 to 2, the workbook reader, the wrapper) |
| `config/dependencies_p2p_rev1.csv` | The other repos the pipeline uses, each at a listed commit |
| `setup_p2p_rev1.m` | Downloads those repos and sets the path |
| `tests/` | Unit and end-to-end tests, synthetic data only (`runtests("tests")` from this folder) |

Error identifiers start with `p2p:` (pipeline) and `p2pRun:` (runner).
