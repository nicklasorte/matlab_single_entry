# CLAUDE.md

Instructions for Claude sessions and people working in this repository.
DRAFT//PRE-DECISIONAL.

## What this repo is

Single-entry coordination zones in MATLAB, in the Generic_Bugsplat
framework, with path loss from matlab_itm. It builds a `Rev<sim_number>`
folder on a desktop and runs it on one or more servers with a compiled app
on MATLAB Runtime. The plan is [PLAN.md](PLAN.md); the reuse list is
[docs/function_inventory.md](docs/function_inventory.md).

## Start of every session

1. `git pull` and `git submodule update --init`, then
   `setup_single_entry_rev1` in MATLAB.
1. Read `PLAN.md` (status, milestones, open decisions).
1. Check `docs/function_inventory.md` before writing any function.

## Rules

- **Reuse first.** Nick's existing functions are in `lib/`, copied
  unchanged; call them. Don't edit `lib/`, `data/`, or `reference/`. Only
  matlab_itm, itu_p2108, and FDR_itu_337 are linked (submodules in `ext/`).
  Write a new revision in `src/` only when the original can't run
  unattended on a server (a key-wait `pause`, `cd`, a hard-coded drive
  path, `getenv('COMPUTERNAME')`, a path split on `\`). SEADLib stays available behind the `tf_itm_dll` flag; matlab_itm is the default.
  The new revision keeps the name with the next `_revN`, the same inputs,
  outputs, and variable names, and changes only those lines.
- **Record sources.** Every reused or revised function gets a line in
  `data/SOURCES.md`: repository, commit, and which copy when copies differ.
- **Movelist style.** `snake_case`, `_revN` suffixes, `app` first in every
  function, `tf_` flags, one variable per `.mat` file named after it, and
  the variable names in Generic_Bugsplat and General_Movelist
  (`cell_sim_data`, `data_label1`, `rev_folder`, `sim_number`, `FreqMHz`,
  `reliability`, `cell_status`, and so on).
- **Server-safe.** No key-wait `pause`, no `cd`, no `addpath` when
  `isdeployed`, paths built with `fullfile` from `rev_folder`, data files
  found under `ctfroot` when deployed. A failed folder gets status 2 and an
  error file; the loop moves on.
- **Fail loudly.** `error()` with an identifier `single_entry:<Name>`.
  Assert `isfinite` on losses, gains, and margins.
- **Randomness.** Folder order comes from a dedicated clock-seeded
  `RandStream`, never the global stream.
- **MATLAB.** Target R2025b. Use built-in and toolbox functions first.
  Lint with `checkcode` and run the tests (`buildtool`) before committing.
- **Tests.** Every new function in `src/` has a test. Tests that need
  matlab_itm or terrain are filtered, not failed, when it's missing.
- **Sources.** Public and cleared material only. No GMF data, internal
  tasking, or unreleased figures in this public repository.
- **Writing.** Google developer documentation style; mark documents
  DRAFT//PRE-DECISIONAL.
- **Confirm** with Nick before finalizing any deliverable that leaves the
  repository, and before deciding any open decision in `PLAN.md`.
