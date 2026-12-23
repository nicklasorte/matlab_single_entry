function [steps, link] = ras_link_steps_rev1(rev_folder, label, near_point, opts)
%RAS_LINK_STEPS_REV1 The calculation for one grid point, step by step.
%   steps = RAS_LINK_STEPS_REV1(rev_folder, label, near_point) takes the
%   grid point closest to near_point = [latitude longitude], repeats the
%   single entry calculation for it from the grid point to the allowed
%   power, and returns one row per value: step, stage, quantity, value (as
%   text), unit, how (the function or formula).
%   The stages follow the 7 GHz run:
%     1 grid       part 0's grid around the site and the point used
%     2 geometry   distance and azimuth on the WGS84 ellipsoid
%     3 terrain    profile between the two antennas
%     4 path loss  ITM point-to-point, with free-space loss beside it
%     5 clutter    ITU-R P.2108 when the run uses it
%     6 threshold  each protection level as power at the telescope
%     7 margin     received power against each level
%     8 allowed    the most power this tower could use
%   Path loss is computed again here and must equal what part 1 saved for
%   the point, so the steps are the run's own numbers.
%
%   [steps, link] also returns a struct: point (row of the grid), tower
%   and telescope [lat lon height_m], distance_km, azimuth_deg,
%   pathloss_dB (with clutter), and the ITM intermediate values (itm).
%
%   Name-value options
%     point_idx    the grid point to use, whatever near_point says
%     rx_idx       antenna of an array site (default 1)
%     figure_file  a new .png name: draws the terrain profile
%
%   Errors: ras:LinkSteps (site not in the run, a point within 1 km of the
%   antenna, where part 1 uses free-space loss instead of ITM, or a path loss
%   that differs from part 1's file).
%
%   Built-ins: distance, azimuth, fspl is Phased Array/Antenna only, so
%   free-space loss is typed in.
%   Library: itm_pathloss_rev1 with part 1's settings.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folder (1, 1) string {mustBeFolder}
    label (1, 1) string
    near_point (1, 2) double {mustBeFinite}
    opts.point_idx (1, 1) double = NaN
    opts.rx_idx (1, 1) double {mustBePositive, mustBeInteger} = 1
    opts.figure_file (1, 1) string = ""
end
[labels, names, sim_number, ~, in, csd] = ras_rev_info_rev1(rev_folder);
site = find(labels == label);
if isempty(site)
    error("ras:LinkSteps", "%s isn't a site of %s.", label, rev_folder);
end
r = in.Run;
folder = fullfile(rev_folder, label);
bs = load(fullfile(folder, label + "_sim_array_list_bs.mat")).sim_array_list_bs;
rx_all = load(fullfile(folder, label + "_base_protection_pts.mat")).base_protection_pts;
if opts.rx_idx > size(rx_all, 1)
    error("ras:LinkSteps", "%s has %d antennas, not %d.", label, size(rx_all, 1), opts.rx_idx);
end
rx = rx_all(opts.rx_idx, 1:3);
wgs = wgs84Ellipsoid("km");

% 1. Grid
k = opts.point_idx;
d_all = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs);
if isnan(k)
    off = distance(near_point(1), near_point(2), bs(:, 1), bs(:, 2), wgs);
    off(d_all < 1) = Inf;                       % ITM starts at 1 km
    [~, k] = min(off);
end
if d_all(k) < 1
    error("ras:LinkSteps", "Grid point %d is within 1 km of the antenna: part 1 uses free-space loss there.", k);
end
tx = bs(k, 1:3);
spacing = load(fullfile(folder, label + "_site_spacing.mat")).site_spacing.spacing_km;
rows = {
    1, "grid", "Site", names(site), "", "Locations sheet"
    1, "grid", "Telescope latitude, longitude", latlon(rx), "degrees", "Locations sheet"
    1, "grid", "Telescope height above ground", num(rx(3)), "m", "rx_height_m"
    1, "grid", "Grid points on land", num(size(bs, 1)), "", "part 0, ras_land_filter_rev1"
    1, "grid", "Grid spacing", num(spacing), "km", "grid_spacing_km, or finer: at most max_radius_km/15"
    1, "grid", "Farthest grid point", num(max(d_all)), "km", "max_radius_km, " + num(r.max_radius_km) + " km from the " + r.radius_from
    1, "grid", "Grid point used", num(k), "row", "closest to the requested location"
    1, "grid", "Tower latitude, longitude", latlon(tx), "degrees", "sim_array_list_bs"
    1, "grid", "Tower height above ground", num(tx(3)), "m", "tx_height_m"
    };

% 2. Geometry
d_km = d_all(k);
az = azimuth(tx(1), tx(2), rx(1), rx(2), wgs);
rows = [rows; {
    2, "geometry", "Distance", num(d_km), "km", "distance, WGS84"
    2, "geometry", "Azimuth from tower to telescope", num(az), "degrees", "azimuth, WGS84"
    }];

% 3. Terrain and 4. path loss, as part 1 calls ITM
pol = ["horizontal", "vertical"];
[L, itm] = itm_pathloss_rev1(tx, rx, r.FreqMHz, r.reliability, confidence=r.confidence, ...
    polarization=pol(r.Tpol + 1), climate_rule="endpoints", validity="warn");
tail = "_" + opts.rx_idx + "_" + sim_number + "_" + label + ".mat";
saved = load(fullfile(folder, "ITM_pathloss" + tail), "pathloss").pathloss(k, :);
if max(abs(saved(:) - L(:))) > 1e-6             % the same function and inputs: only rounding may differ
    error("ras:LinkSteps", "Path loss for grid point %d differs from part 1's file by %g dB.", k, max(abs(saved(:) - L(:))));
end
z = itm.profile.elevation_m(:);
fs = 32.45 + 20*log10(d_km) + 20*log10(r.FreqMHz);
modes = dictionary([0 5 6 9 10], ["line of sight", "diffraction, one horizon", "troposcatter, one horizon", ...
    "diffraction, two horizons", "troposcatter, two horizons"]);
rows = [rows; {
    3, "terrain", "Profile points", num(numel(z)), "", "itm_terrain_profile_rev1"
    3, "terrain", "Profile spacing", num(itm.profile.spacing_m), "m", "30 m target, whole intervals"
    3, "terrain", "Ground elevation at the tower", num(z(1)), "m", "terrain tiles"
    3, "terrain", "Ground elevation at the telescope", num(z(end)), "m", "terrain tiles"
    3, "terrain", "Highest ground on the path", num(max(z)), "m", "terrain tiles"
    3, "terrain", "Terrain irregularity (delta h)", num(itm.delta_h_m), "m", "ITM, from the profile"
    4, "path loss", "Free-space loss", num(fs), "dB", "32.45 + 20 log10(km) + 20 log10(MHz)"
    4, "path loss", "Radio climate code", num(itm.climate), "", "ITU-R P.617, lower of the two ends"
    4, "path loss", "Sea-level refractivity N0", num(itm.N_0), "N-units", "ITU-R P.452, path midpoint"
    4, "path loss", "Propagation mode", modes(itm.mode_code), "", "ITM"
    }];
for q = 1:numel(r.reliability)
    rows(end + 1, :) = {4, "path loss", compose("ITM path loss, %g%% of the time", r.reliability(q)), num(L(q)), "dB", "itm_pathloss_rev1"}; %#ok<AGROW> a few percentages
end

% 5. Clutter
if r.tf_clutter == 1
    c = load(fullfile(folder, "P2108_clutter_loss" + tail), "clutter_loss").clutter_loss(k, :);
    for q = 1:numel(r.reliability)
        rows(end + 1, :) = {5, "clutter", compose("Clutter loss, %g%%", r.reliability(q)), num(c(q)), "dB", "ITU-R P.2108, part 1"}; %#ok<AGROW>
    end
    L = L(:).' + c;
else
    rows(end + 1, :) = {5, "clutter", "Clutter loss", "0", "dB", "tf_clutter = 0"};
end

% 6. Threshold, 7. margin, 8. allowed power
gain = in.Locations.rx_ant_gain_dbi(in.Locations.data_label1 == label);
eirp = csd{site + 1, string(csd(1, :)) == "bs_eirp_reductions"};
eirp_from = "bs_eirp_dbm";
if r.tower_model == "imt_matlab"
    [~, top] = max(in.Towers.eirp_dbm);
    eirp_from = "imt-matlab, the highest case: " + in.Towers.eirp_case(top) + ", " + num(in.Towers.eirp_density_dbm_mhz(top)) + " dBm/MHz";
end
lambda = 299792458 / (r.FreqMHz*1e6);
thr = ras_threshold_rev1(in.Levels.protect_dbw_m2_hz, r.FreqMHz, r.bs_bw_mhz);
rows = [rows; {
    6, "threshold", "Effective area of a 0 dBi antenna", num(10*log10(lambda^2/(4*pi))), "dB(m2)", "10 log10(lambda^2 / 4 pi)"
    6, "threshold", "Bandwidth", num(10*log10(r.bs_bw_mhz*1e6)), "dB(Hz)", "10 log10(bs_bw_mhz)"
    }];
for m = 1:numel(thr)
    lev = in.Levels(m, :);
    rows = [rows; {
        6, "threshold", lev.level_name + ": published limit", num(lev.spfd_dbw_m2_hz), "dB(W/(m2 Hz))", "Levels sheet"
        6, "threshold", lev.level_name + ": offset below the limit", num(lev.offset_below_dB), "dB", "Levels sheet"
        6, "threshold", lev.level_name + ": level to protect", num(lev.protect_dbw_m2_hz), "dB(W/(m2 Hz))", "limit - offset"
        6, "threshold", lev.level_name + ": level at the telescope", num(thr(m)), "dBm", "level to protect + effective area + bandwidth + 30"
        }]; %#ok<AGROW>
end
rows = [rows; {
    7, "margin", "Tower EIRP", num(eirp), "dBm", eirp_from
    7, "margin", "Telescope gain toward the tower", num(gain), "dBi", "rx_ant_gain_dbi"
    }];
allowed = cell(0, 6);
for q = 1:numel(r.reliability)
    received = eirp - L(q) + gain;
    rows(end + 1, :) = {7, "margin", compose("Received power, %g%%", r.reliability(q)), num(received), "dBm", "EIRP - path loss + gain"}; %#ok<AGROW>
    for m = 1:numel(thr)
        rows(end + 1, :) = {7, "margin", compose("Above %s, %g%%", in.Levels.level_name(m), r.reliability(q)), ...
            num(received - thr(m)), "dB", "received power - level at the telescope; positive exceeds it"}; %#ok<AGROW>
        allowed(end + 1, :) = {8, "allowed", compose("Allowed EIRP for %s, %g%%", in.Levels.level_name(m), r.reliability(q)), ...
            num(thr(m) - gain + L(q)), "dBm", "level at the telescope - gain + path loss"}; %#ok<AGROW>
    end
end
rows = [rows; allowed];
steps = cell2table(rows, VariableNames=["step", "stage", "quantity", "value", "unit", "how"]);
link = struct(point=k, tower=tx, telescope=rx, distance_km=d_km, azimuth_deg=az, pathloss_dB=L(:).', itm=itm);
if opts.figure_file ~= ""
    draw_profile(link, names(site), opts.figure_file)
end
end

function s = num(x)
s = compose("%.6g", x);
end

function s = latlon(p)
s = compose("%.6f, %.6f", p(1), p(2));
end

function draw_profile(link, name, file)
% Terrain with the 4/3 earth's bulge added, and the straight line between antennas
z = link.itm.profile.elevation_m(:);
d = linspace(0, link.distance_km, numel(z)).';
bulge = d.*(link.distance_km - d)*1e6 / (2*(4/3)*6371e3);
g = z + bulge;
ends = [z(1) + link.tower(3), z(end) + link.telescope(3)];
f = figure(Visible="off", Color="w", Position=[100 100 1000 420]);
theme(f, "light")                       % a dark MATLAB desktop would carry into the file
done = onCleanup(@() close(f));
ax = axes(f);
hold(ax, "on")
area(ax, d, g, min(g) - 20, FaceColor=[0.80 0.77 0.70], EdgeColor=[0.45 0.42 0.36]);
plot(ax, [0 link.distance_km], ends, "-", Color=[0 0.32 0.61], LineWidth=1.5);
plot(ax, [0 0], [z(1) ends(1)], "k-", LineWidth=2.5);
plot(ax, link.distance_km*[1 1], [z(end) ends(2)], "k-", LineWidth=2.5);
text(ax, 0, ends(1), "  Tower", VerticalAlignment="bottom", FontWeight="bold");
text(ax, link.distance_km, ends(2), name + "  ", HorizontalAlignment="right", VerticalAlignment="bottom", Interpreter="none");
ylim(ax, [min(g) - 20, max([g; ends(:)]) + 40]);
xlim(ax, [0 link.distance_km]);
xlabel(ax, "Distance from the tower (km)");
ylabel(ax, "Elevation with 4/3 earth curvature (m)");
title(ax, "Terrain between the tower and the telescope", compose("%.1f km. DRAFT//PRE-DECISIONAL", link.distance_km));
box(ax, "off");
exportgraphics(f, file, Resolution=200);
end
