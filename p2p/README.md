# 7 GHz point-to-point coordination zones

DRAFT//PRE-DECISIONAL.

This folder holds a pipeline that turns a workbook of fixed point-to-point
(P2P) links into a coordination zone around each link end, and counts the
census population inside each zone. One file runs all of it:
[`run_7ghz_p2p_rev1.m`](../run_7ghz_p2p_rev1.m) at the top of this repo.

## Run it

You need:

- MATLAB R2025b or later with the Mapping and Statistics and Machine
  Learning toolboxes. Parallel Computing Toolbox is needed only when
  `workers` is more than 0.
- Internet access to github.com. The runner downloads the code it needs.
- The links workbook, from whoever asked you to run the analysis. It isn't
  in this repo.

To run every part with a short list of inputs, use the starter,
[`init_7ghz_p2p_starter_rev1.m`](../init_7ghz_p2p_starter_rev1.m). The code, census
shapes, terrain, and results all go in the starter's folder, so put it on a drive
with plenty of space. For every option, follow these steps:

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
results match theirs. If their run had step 5, the KML files, part 4, or part 5,
yours has them too.

To run the same settings on a different or updated links list, set
`handoff_folder` and also set `workbook` to the new list. Every location in the
new list runs, all the lists are built from it, and nothing is compared with
the old results.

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
   writes the Rev folder. A receiver that only receives above 7450 MHz isn't run:
   it's listed in `skipped_sites.csv` in the Rev folder. A receiver with
   frequencies on both sides of 7450 MHz runs on those at or below it. The
   option is `max_rx_freq_mhz` (`Inf` for no limit).
1. Part 0 searches each azimuth out to the smooth-earth distance times
   `sim_scale_factor`, or to the distance where free-space loss alone meets the
   required path loss plus 1 dB, whichever is shorter. `tf_fspl_cut = 0` turns
   off the free-space limit. A Rev folder built from a different workbook or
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

## Population, urban areas, and PEAs (step 5)

After the runner finishes, step 5 counts the people under a set of zones
and sums them by census urban area and FCC Partial Economic Area (PEA). Pick
one zone type, reliability, and mitigation from the Rev folder, or read a
folder of zone KML files:

```matlab
zones = s5_read_rev_zones_rev1(rev_folder, 101, "convex", 50, 0);
% or: zones = s5_read_kml_zones_rev1("my_zone_kml_folder");
out = s5_population_rev1([], zones, fullfile(rev_folder, "outputs", "step5_convex_50pct_0dB"));
```

It writes `zone_population.csv`, `tract_encumbrance.csv`,
`urban_area_encumbrance.csv`, `pea_encumbrance.csv`, and
`encumbrance_summary.csv`. A census tract counts as covered when its center
(the TIGER/Line internal point) is inside a zone, on the edge included. A
site whose zone is empty (no kept points) gets a 1 km radius circle, and
step 5 counts the people in it (`circle_1km` in `zone_population.csv`).
Urban areas and PEAs count whole member tracts. Covered population splits
into exclusive (one zone) and overlap (two or more zones). Census data comes
from [census_2020_dataset](https://github.com/nicklasorte/census_2020_dataset),
TIGER/Line 2023 release.

From the one-file runner, set `step5_zone_type`, `step5_reliability`, and
`step5_mitigation_dB` to run step 5 for every combination of them after the
pipeline; the tables go in `<rev_folder>_step5`, next to the Rev folder.

## Zone KML files

`p2p_zone_kml_rev1` writes one KML file of every site's zone, with one
polygon placemark per site location (latitude and longitude). Sites at one
location are merged into one polygon, named by the GMF serial number there
(for example `DOI 123456`), or by every serial there joined with `; `. A
location with no kept points gets a 1 km radius circle. From the runner, set
`kml_reliability` and `kml_mitigation_dB`: it writes three files for each
combination to `<rev_folder>_kml`, `..._convex_hull.kml` (convex zones),
`..._concave.kml` (part 2's radial zones), and `..._concave_unfilled.kml` (radial zones
without the fill near the receiver). The serials and locations come
from the workbook's `_SITE_Serial Number`, `_LAT_WGS84`, and `_LON_WGS84`
columns for sites A and B.

## Radial zones near the receiver

A radial zone has one distance for each whole degree: the farthest point that exceeds the
threshold. To save time, part 0 simulates only some directions close to the receiver.
Part 2 fills the others from their neighbors (`p2_radial_zones_rev1`), up to where each
direction's own points start. A direction that was simulated and doesn't exceed isn't
filled. The zones table has the number of filled directions (`radial_filled`). It also
has the zone without the fill (`radial_unfilled`), for comparison. Step 5 and part 4 take
`"radial"`, `"radial_unfilled"`, or both as the zone type, part 6 makes both unless
`part6_zone_type` says otherwise, and parts 4 and 6 put one row for each version in
`comparison.csv`. A zone
with a radius under about 4 grid steps comes out too large, so use a smaller
`grid_spacing` where that matters.

## Links to move to clear each area (part 4)

Set `part4_zone_type`, `part4_reliability`, and `part4_mitigation_dB` in the
runner, or call part 4 on finished Rev folders. It needs part 2's zones, and it
runs before part 5:

```matlab
links = read_p2p_links_rev1([], "links.xlsx");
out = part4_clearing_lists_rev1([], rev_folder, links, ...
    zone_type="radial", reliability=50, mitigation_dB=0);
```

If two or more Rev folders together hold the run, pass them as a string array.
The results go to `<rev_folder>_part4`, with one subfolder for each
combination of settings:

- **`zone_areas.csv`:** every urban area and PEA that each receiver's zone meets.
- **`urban_area_order.csv` and `pea_order.csv`:** areas by population, largest
  first, with the links to clear each one and the links that earlier areas
  didn't already move.
- **`urban_area_moves.csv` and `pea_moves.csv`:** the links in the order they
  move, with both GMF numbers.
- **`no_zone_peas.csv`:** PEAs that no zone touches.
- **`zone_area_pairs.csv`:** one row for each zone and area, with the people and
  the share of the PEA in the zone.
- **`no_zone_urban_areas.csv`:** urban areas that no zone meets.
- **`receivers_without_zone.csv`:** receivers that hear 7125-7400 MHz but have no
  zone in the run. While this list isn't empty, the no-zone lists and the people
  outside are upper limits.
- **`links_to_check.csv`:** links that share a GMF number but not a path, or have
  no usable number.
- **`summary.csv`:** people outside every zone, as a count and a percentage.
- **`clearing_lists.xlsx`:** the lists to read, in one workbook.

To map one receiver's zone over the PEAs and urban areas that it overlaps, name the receiver
and a part 4 subfolder. The map uses part 4's saved results and the saved zone, so no path loss or
zone is recalculated:

```matlab
out = p4_zone_map_rev1("Rev1_part4/radial_50pct_0dB", "EXAMPLE1_A");
```

Leave out the receiver to map the zone over the most urban areas. In the runner, set
`zone_maps` to `"most"` or to a list of receivers. The PNG shows the zone in red, the PEAs as
tints, and the urban areas in blue, with a numbered key of the share and number of each area's
people in the zone. People are counted at tract centers for PEAs and at block points for urban areas, as in
part 7. An area that the zone only touches can have 0%. The map shows a real receiver's location,
so keep it private.

A zone meets an urban area when it overlaps the area's boundary (`ua_test="boundary"`,
the runner's setting), or when it holds the centroid of at least one of its
census tracts. It meets a PEA when it overlaps the PEA's area at all. Both ends
of a link move, and the count is links. A receiver with no kept points has a 1 km
circle as its zone. The no-zone lists cover only the receivers in the run, not other systems
in the band. The lists hold GMF numbers, so keep
them private.

## Stacked zones and error checks (part 5)

Set `tf_part5 = true` in the runner, or call part 5 on a finished Rev folder:

```matlab
csd = load(fullfile(rev_folder, "cell_sim_data.mat")).cell_sim_data;
out = part5_zone_visuals_rev1([], rev_folder, csd, workbook="links.xlsx");
```

It turns each receiver's zone so its main beam points north, then writes these
to `<rev_folder>_part5`:

- **Figures:** the share of receivers whose threshold is exceeded at each
  place, the distance in front of the antenna against the distance behind it,
  distance by angle, the same stack by group, a map, and people by angle when
  part 2's zones exist. Ten more (V8 to V17) show the typical outline,
  contour lines, distance curves, every receiver as one row, front minus back,
  shape families, area by angle and distance, area against receiver values, a
  needle map, and the link check.
- **`part5_receivers.csv`:** one row for each receiver.
- **`part5_review.csv`:** receivers whose data or result needs a cause, in
  review order. A flag isn't an error by itself.

The front and back distances use windows of the same width, within 3 degrees of
the main beam and of straight behind. Part 0 places few points close to the
receiver outside the main beam, so a distance of 0 behind means that the zone
ends short of the first simulated point (`back_first_km`). The link check
(`p5_link_check_rev1`) compares the path loss on each receiver's own link with
free space, and the workbook's azimuth, length, and ground height with computed
values. It needs only the workbook and terrain, so you can run it before a run.

Use `tf_finished_only=1` to look at a run that hasn't finished.

## Blocked and free 5G channels (part 6)

Set `part6_reliability` and `part6_mitigation_dB` in the runner, or call part 6 on
Rev folders that part 1 has finished:

```matlab
links = read_p2p_links_rev1([], "links.xlsx");
out = part6_channel_zones_rev1([], rev_folder, links, reliability=50, mitigation_dB=0);
```

It says which 5G channels in 7125-7400 MHz each receiver blocks, and which are free in
each PEA. Set the channel size with `part6_channels_mhz` (default 25), or give several
sizes, such as `[25 50 100]`, to get tables for each and one row for each in
`comparison.csv`. A channel wider than the license block (`part6_step_mhz`, 25) can start
at any block, so its channels overlap. To choose the channels yourself, give rows of low
and high edges.

Part 6 reads the saved path loss and calculates none. A base station on
one channel puts a fixed number of dB less into a receiver than one that uses the
whole band, so that number works like a mitigation. The 5G power per MHz is the run's.

- **`pea_free_spectrum.csv`:** free channels, free MHz, and the widest free block in
  each PEA.
- **`pea_channels.csv` and `urban_area_channels.csv`:** each area and channel, and the
  GMF numbers of the links that block it.
- **`receiver_channels.csv`:** each receiver's offset, status, and reach on each channel.
- **`channel_summary.csv`:** receivers, people, and free PEAs for each channel.
- **`summary.csv`**, **`channel_lists.xlsx`**, and two figures (V18 and V19).

To count the PEAs that have all of a range free, and their percent of the population,
set `part6_range_mhz` (default 7125-7225 MHz), or run it on a folder that part 6 made:

```matlab
T = p6_free_range_rev1([], rev_folder + "_part6", [7125 7225]);
```

It writes `free_range.csv`, and `free_range_peas.csv` with each PEA. A PEA counts with all
of its people.

To list the most populated urban areas and PEAs that no zone touches, and those with
7125-7225 MHz free, use a set of part 4 and the matching set of part 6. The runner does this
when both parts are on:

```matlab
out = p6_open_areas_rev1([], part4_set, part6_set, top_n=10);
```

It writes `top_open_areas.csv`, `open_urban_areas.csv`, `open_peas.csv`,
`day1_urban_areas.csv`, and `day1_peas.csv`. A Day 1 area is one with all of
7125-7225 MHz free and no link moved.

For a table of areas against channels, with the number of links to move in each cell:

```matlab
out = p6_links_by_channel_rev1([], part4_set, part6_set);
```

It writes `links_by_channel.xlsx`, with PEAs and urban areas, and the same tables counting
only links whose receiver overlaps the channel.

Channels that don't overlap a receiver depend on how much power a base station may
emit outside its channel, so always give the limit with the number. When a receiver's
band ends exactly at a channel's edge, the receiver's own filter matters more. There are
two cases. `limits` is -13 dBm/MHz, conducted, outside the channel, and the run's limits
outside 7125-7400 MHz. `down_45dB`
is 45 dB below the channel's own level inside the band. `free_overlap_only` counts only channels that
overlap a receiver. Change them with `part6_limits` and `part6_compare_dB`. 

A channel that isn't free needs coordination: any overlap between a zone and the PEA
counts, however small. It doesn't mean that 5G can't use the channel there. "Free"
covers only the receivers in the run, one base station at a time. A receiver
marked `close-in check` could still get interference from a base station closer than
1 km, where there are no simulated points. A zone that reaches under 30 km rests on few
points (`low_confidence`), and `summary.csv` also gives the free counts without those
zones. Each set of channels and limits has its own folder. The lists hold GMF numbers, so keep them private.

## Links over each census tract, urban area, and PEA (part 7)

Set `part7_zone_type`, `part7_reliability`, and `part7_mitigation_dB` in the runner, or call
part 7 on finished Rev folders. It needs part 2's zones:

```matlab
links = read_p2p_links_rev1([], "links.xlsx");
out = part7_encumbrance_workbook_rev1([], rev_folder, links, ...
    zone_type="radial", reliability=50, mitigation_dB=0);
```

It writes `encumbrance.xlsx` to `<rev_folder>_part7`, in one subfolder for each combination
of settings. The workbook is the input for optimizing the order in which the links move:

- **Census tracts:** one row for each tract in the census file, by geo ID, with the links
  whose zone holds the tract's centroid, or overlaps the tract.
- **Urban areas:** one row for each urban area, most populated first, with the share of its
  land and people inside a zone.
- **PEAs:** one row for each of the 416 PEAs, most populated first. A zone that crosses a
  PEA's edge encumbers it even when it holds none of its tracts, as in part 4.
- **Links:** one row for each link in the workbook, with the links that share a GMF number
  with it, and the tracts, people, urban areas, and PEAs it encumbers.

- **Read me:** what each column means, the settings, and the totals.

Next to it, `links_by_area.xlsx` is a simple version to read and share inside the project. It
has a tab each for PEAs, urban areas, and census tracts. Each row has the area's name,
centroid, population, share of land and people inside a zone (land only for tracts, and only with the boundary rule), number of links, and one list of the links by GMF number, with the
study link numbers beside it. A link over several areas is in the row of each, and
the tab **Links in several areas** counts and lists those links.

The tab **Links, both ends** has every link, with the GMF number at each end, what each end
listens to, and whether it has a zone or why not.

`ua_test` and `tract_test` choose when a zone counts: `"boundary"` when it overlaps the area at
all, and `"center"` when it holds a tract's center point. Urban areas use the boundary by default,
and tracts use the center. The runner uses the boundary for both, and for the urban areas of parts 4 and 6, so every list counts the same
way. Its settings are `part4_ua_test`, `part6_ua_test`, `part7_ua_test`, and `part7_tract_test`. PEAs always count by their boundary.

Two maps show the zone of the link over the most PEAs: `most_PEAs_link_map_PEAs.png` and
`most_PEAs_link_map_urban_areas.png`. To map another link, call `p7_link_maps_rev1` with
`link="<study link ID>"`. The maps show a real link's location, so keep them private.

Each entry in `link_gmf_numbers` is one link, written as its two GMF numbers: `A / B`. The
`also_move` columns list links that don't encumber the area but share a GMF number with one
that does, so they have to move too. Each sheet is also a CSV file. They hold GMF numbers, so keep them private.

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
| `src/` | The pipeline functions (parts 0 to 2, step 5 (`s5_*`), zone KML files, the workbook reader, the wrapper) |
| `config/dependencies_p2p_rev1.csv` | The other repos the pipeline uses, each at a listed commit |
| `setup_p2p_rev1.m` | Downloads those repos and sets the path |
| `tests/` | Unit and end-to-end tests, synthetic data only (`runtests("tests")` from this folder) |

Error identifiers start with `p2p:` (pipeline) and `p2pRun:` (runner).
