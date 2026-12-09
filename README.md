# matlab_single_entry

DRAFT//PRE-DECISIONAL. Status: plan only, no code yet.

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

It reuses Nick's existing functions from
[Generic_Bugsplat](https://github.com/nicklasorte/Generic_Bugsplat),
[Basic_Functions](https://github.com/nicklasorte/Basic_Functions),
[General_Movelist](https://github.com/nicklasorte/General_Movelist), and
[general_terrestrial_pathloss](https://github.com/nicklasorte/general_terrestrial_pathloss),
pinned as git submodules.
