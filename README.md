# matlab_single_entry

DRAFT//PRE-DECISIONAL. Status: reused code in place (`lib/`); the new
init, wrapper, and app start at milestone M1 in [PLAN.md](PLAN.md).

Single-entry coordination zones in MATLAB. One base station at a time,
around each protected location, in the Generic_Bugsplat framework, with ITM
path loss from [matlab_itm](https://github.com/nicklasorte/matlab_itm).
Built to run as a compiled app on servers with MATLAB Runtime, against a
shared `rev_folder`.

- [PLAN.md](PLAN.md): design, milestones, and open decisions.
- [docs/function_inventory.md](docs/function_inventory.md): the 84
  existing functions the Generic_Bugsplat chain reaches, and which are
  reused, revised for servers, or replaced.
- [CLAUDE.md](CLAUDE.md): working rules.

## Get it

```text
git clone --recurse-submodules https://github.com/nicklasorte/matlab_single_entry.git
```

Then, in MATLAB R2025b, from the repository folder:

```matlab
setup_single_entry_rev1
```

## What's here

- `lib/`: 92 existing functions from
  [Generic_Bugsplat](https://github.com/nicklasorte/Generic_Bugsplat),
  [Basic_Functions](https://github.com/nicklasorte/Basic_Functions),
  [General_Movelist](https://github.com/nicklasorte/General_Movelist), and
  [general_terrestrial_pathloss](https://github.com/nicklasorte/general_terrestrial_pathloss),
  copied unchanged. Sources and commits: [data/SOURCES.md](data/SOURCES.md).
- `ext/`: linked repositories (git submodules):
  [matlab_itm](https://github.com/nicklasorte/matlab_itm) (ITM),
  [itu_p2108](https://github.com/nicklasorte/itu_p2108) (clutter), and
  [FDR_itu_337](https://github.com/nicklasorte/FDR_itu_337) (FDR).
- `data/`: the `.mat` files the `lib/` code loads.
- `reference/`: the NSF radio astronomy and FSS_Neighborhood init scripts
  this tool follows (not on the path).
