# Red team review: radio astronomy zones and the radial grid option

DRAFT//PRE-DECISIONAL. December 22, 2026. Two independent reviews: the
`ras/` code before its first push, and the plan for the radial grid option.
Reviewers ran the code in MATLAB R2025b with made-up sites.

## Code review

| ID | Severity | Finding | Result |
| --- | --- | --- | --- |
| RT-01 | Critical | `p2_zones_rev1` draws a 1 km radius in every whole degree with no kept point. Thinned radials leave such gaps, so the radial (concave) outline, its population, and its KML are far too small. A uniform 60 km zone at 5 km spacing has 11,310 km² and gets 1,452 km² | **Open.** It affects the 7 GHz radial zones too, and the fix needs its own plan. `ras/` results use convex zones only (11,273 km² in the same case) |
| RT-02 | Major | An Excel error (`#N/A`, `#REF!`) in an optional cell read as blank and took the default | Fixed: the reader names the cell |
| RT-03 | Major | A place within 1 km of an antenna stopped the run only at the end, after hours of path loss | Fixed: the reader checks it, and the other results are written first |
| RT-04 | Major | The lower-48 clip removed the points around a site outside the lower 48 when its search circle reached them | Fixed: the run stops with `ras:Grid` before path loss |
| RT-05 | Major | Zones that cross 180 degrees longitude are wrong | Refused in the reader |
| RT-06 | Minor | `ras_link_steps_rev1` failed at points closer than 1 km | Fixed: it skips them, or says why |
| RT-07 | Minor | The spacing used can be finer than the workbook's, without a note | Fixed: README, workbook, and `grid_spacing_km` in the summary |
| RT-08 | Minor | A site ID such as 007 came back as 7 in the handoff comparison | Fixed |
| RT-09 | Minor | `Rev01`, `TRUE`, and `35+2i` were accepted, and a Rev folder whose build stopped couldn't be used again | Fixed |
| RT-10 | Minor, plausible | Two computers on one Rev folder can collide in the land step | Documented: one computer per Rev folder |

Nine of 14 seeded errors survived the first tests. The tests
`independent_numbers` and `land_only_and_far_grid` now compute path loss,
clutter, allowed power, zone counts, and the radius flag again outside the
pipeline, for an array site with gain, its own EIRP, and its own spacing. Seven errors seeded again after the fixes,
including the part 0 restart fix, were all caught.

## Plan review: radial grid option

| ID | Severity | Finding | Result |
| --- | --- | --- | --- |
| GP-01 | Major | Part 0 saved a site's new inputs before it removed the old completion marker, so a rebuild that stopped part way was skipped on the next run, with the old grid | Fixed in part 0 rev13, with a test |
| GP-02 | Major | The draft plan also held an outline fix, an area formula, and a clip guard, two of them wrong as written | Taken out of the option |
| GP-03 | Minor | The option belongs in `location_sim_inputs_rev2`, which handles missing and blank columns | Done |

Held up: the default of 3 degrees gives the same grid as before, and 0
removes only the points near the boresight.
