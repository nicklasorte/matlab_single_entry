function file = ras_site_map_rev1(rev_folder, label, level_name, reliability, file)
%RAS_SITE_MAP_REV1 Map of the allowed EIRP of one tower at each grid point.
%   file = RAS_SITE_MAP_REV1(rev_folder, label, level_name, reliability, file)
%   draws one site's grid, colored by the most EIRP a tower at that point
%   could use for one protection level and time percentage, with state
%   lines, the telescope, and the workbook's places, and saves a PNG.
%   A single antenna's grid only (the site's coordinates come from
%   Locations).
%
%   Errors: ras:SiteMap (site, level, or percentage not in the run).
%
%   Library: plasma (lib/), the colormap of the repo's other heat maps.
%   Built-ins: geoaxes needs an online basemap, so this uses axesm with
%   the Mapping Toolbox's usastatehi file.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folder (1, 1) string {mustBeFolder}
    label (1, 1) string
    level_name (1, 1) string
    reliability (1, 1) double
    file (1, 1) string
end
[labels, names, sim_number, ~, in] = ras_rev_info_rev1(rev_folder);
site = find(labels == label);
q = find(in.Run.reliability == reliability);
m = find(in.Levels.level_name == level_name);
if isempty(site) || isempty(q) || isempty(m)
    error("ras:SiteMap", "%s, %s, %g%%: not in this run.", label, level_name, reliability);
end
folder = fullfile(rev_folder, label);
bs = load(fullfile(folder, label + "_sim_array_list_bs.mat")).sim_array_list_bs;
rx = load(fullfile(folder, label + "_base_protection_pts.mat")).base_protection_pts;
if size(rx, 1) > 1
    error("ras:SiteMap", "%s is an array site; this map is for one antenna.", label);
end
tail = "_1_" + sim_number + "_" + label + ".mat";
L = load(fullfile(folder, "ITM_pathloss" + tail), "pathloss").pathloss(:, q);
if in.Run.tf_clutter == 1
    c = load(fullfile(folder, "P2108_clutter_loss" + tail), "clutter_loss").clutter_loss;
    L = L + c(:, q);
end
gain = in.Locations.rx_ant_gain_dbi(in.Locations.data_label1 == label);
eirp = ras_threshold_rev1(in.Levels.protect_dbw_m2_hz(m), in.Run.FreqMHz, in.Run.bs_bw_mhz) - gain + L;

f = figure(Visible="off", Color="w", Position=[100 100 900 820]);
theme(f, "light")                       % a dark MATLAB desktop would carry into the file
done = onCleanup(@() close(f));
pad = 0.15;
ax = axesm("lambert", MapLatLimit=[min(bs(:, 1)) - pad, max(bs(:, 1)) + pad], MapLonLimit=[min(bs(:, 2)) - pad, max(bs(:, 2)) + pad], Frame="off");
axis(ax, "off")
scatterm(bs(:, 1), bs(:, 2), 22, eirp, "filled", Marker="s");
states = readgeotable("usastatehi.shp");
geoshow(ax, states, FaceColor="none", EdgeColor=[0.25 0.25 0.25]);
plotm(rx(1), rx(2), "p", MarkerSize=16, MarkerFaceColor="w", MarkerEdgeColor="k");
textm(rx(1), rx(2), names(site) + "   ", FontWeight="bold", Interpreter="none", HorizontalAlignment="right");
p = in.Places(in.Places.data_label1 == label, :);
if height(p) > 0
    plotm(p.latitude, p.longitude, "ko", MarkerSize=4, MarkerFaceColor="k");
    textm(p.latitude, p.longitude, "  " + p.place_name, FontSize=8, Interpreter="none");
end
colormap(ax, plasma(100));
cb = colorbar(ax, "southoutside");
cb.Label.String = compose("Allowed EIRP of one tower (dBm in %g MHz)", in.Run.bs_bw_mhz);
title(ax, compose("%s limit, %g%% of the time", level_name, reliability), "DRAFT//PRE-DECISIONAL", Interpreter="none");
exportgraphics(f, file, Resolution=200);
end
