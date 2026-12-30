function part0_grid_site_rev1(app, rev_folder, cell_sim_data, label, array_dist_pl, rev_inputs, opts)
%PART0_GRID_SITE_REV1 Part 0 for one single-entry site: a grid of possible transmitters around the receiver.
%   PART0_GRID_SITE_REV1(app, rev_folder, cell_sim_data, label,
%       array_dist_pl, rev_inputs) writes one site's Part 0 files. Call it
%   through part0_sim_points_rev15, which skips finished sites and holds
%   the site's claim. The calculation is the one in
%   part0_grid_pts_azi_pathloss_folders_rev13_custant, with every number
%   the same:
%     1. The run inputs from the site's row (location_sim_inputs_rev2)
%     2. The threshold and the required path loss (part0_dpa_threshold_rev1)
%     3. The receive gain by azimuth, and with it the required path loss on
%        each azimuth
%     4. The reach on each azimuth. sizing_mode 0: the area-mode distance
%        times sim_scale_factor. 1: reach_bound_rev1's limit. 2 (new): the
%        row's sim_radius_km in every direction, with no area-mode table.
%        tf_fspl_cut 1 also stops each azimuth at the free-space distance
%     5. The site's grid spacing, the buffer, and the grid points
%
%   Inputs
%     cell_sim_data  the header row and the site's row, or more rows
%     array_dist_pl  the Rev folder's area-mode table: distance (km), loss
%                    (dB). [] is enough for sizing_mode 1 and 2
%     rev_inputs     struct with the Rev folder's run inputs, the fallback
%                    for a blank cell. struct() for none. FreqMHz,
%                    reliability, tx_height_m, and max_itm_dist_km made the
%                    table, so with sizing_mode 0 and 1 a site can't differ
%                    from them. With sizing_mode 2 each site can have its
%                    own, tx_height_m included
%   Name-value options
%     part0_rev, code_sha, inputs_sha  saved in _sim_inputs.mat
%     tf_plot          1 saves the antenna, buffer, and grid figures
%     point_filter_fn  fn(app, sim_array_list_bs, info) returns the list to
%                      save, for example without the points in the sea. info
%                      has label, base_protection_pts, and spacing_km
%     elevation_fn     passed to part0_land_filter_rev1, for tests
%
%   Land (optional columns land_rule and land_min_elev_m, 2026-12-30)
%     part0_land_filter_rev1 drops points in the sea, or outside the United
%     States too, and the rest are numbered from 1. <label>_land_filter.mat
%     keeps the whole grid and which points stayed: Part 2 needs to know where
%     each direction's points began before the water was taken out
%
%   Antenna (TF_Custom_Ant_Pattern 1, Antenna_Pattern_Str)
%     itu_antenna_f1245, itu_antenna_f699, fcc_101_115_cat_a, ntia_5_3_5,
%     manufacturer_fb   part0_rx_pattern_rev1. The peak gain is in the
%                       threshold, and the pattern is relative to it
%     itu_antenna_appendix8_annex3   true gain toward each azimuth, and
%                       0 dBi in the threshold
%     itu_antenna_aperec015v01 (new)   a dish aimed at one satellite or
%                       more: the aggregate's gain (rx_horizon_gain_rev3), the
%                       highest over the satellites. True gain, as above. The
%                       radials start on the azimuth with the highest gain
%     flat_gain         rx_ant_gain_mb toward every azimuth, such as -10 dBi
%                       (Nick, 2026-12-30)
%     sector_sweep      (2026-12-30) a beam that can point anywhere from
%                       sector_start_deg, clockwise through sector_width_deg
%                       (sector_gain_rev1). array_ant_pattern holds the
%                       off-axis angle (0 to 180) and the gain (dBi), and its
%                       peak must be rx_ant_gain_mb. The radials start on the
%                       sector's start, or on gs_azimuth for a full sweep
%     tabulated         (2026-12-30) array_ant_pattern holds the azimuth
%                       clockwise from gs_azimuth (0 to 360, the same gain at
%                       both) and the gain. Its peak must be rx_ant_gain_mb. A blank
%                       gs_azimuth is 0, north (cell_sim_data_columns_rev1).
%                       The radials start on the peak, and none is thinned
%                       near the receiver, whatever main_beam_halfwidth_deg says
%     TF_Custom_Ant_Pattern 0 (older rows): flat (ant_hor_beamwidth 360) or a
%     beamwidth. The same numbers as flat_gain. A row that also names one of
%     the two true-gain patterns above stops
%
%   It works in the site's folder, because the buffer and the square grid
%   keep a cache in the current folder, and it comes back at the end.
%
%   Errors: p2p:Part0Data, p2p:AreaTable, p2p:ReachBound, p2p:Part0Pattern, p2p:Part0Land,
%   and the ones of the functions it calls.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string {mustBeFolder}
    cell_sim_data cell
    label (1, 1) string
    array_dist_pl double
    rev_inputs (1, 1) struct
    opts.part0_rev (1, :) char = 'part0_grid_site_rev1'
    opts.code_sha (1, 1) string = ""
    opts.inputs_sha (1, 1) string = ""
    opts.tf_plot (1, 1) double {mustBeMember(opts.tf_plot, [0 1])} = 0
    opts.point_filter_fn function_handle {mustBeScalarOrEmpty} = function_handle.empty
    opts.elevation_fn function_handle {mustBeScalarOrEmpty} = function_handle.empty
end
header = string(cell_sim_data(1, :));
data_header = cell_sim_data(1, :).';
k = find(string(cell_sim_data(2:end, header == "data_label1")) == label) + 1;
if ~isscalar(k)
    error("p2p:Part0Data", "Part 0: %s has %d rows in cell_sim_data.", label, numel(k));
end
row = cell_sim_data(k, :);
get = @(name) column_value(label, header, row, name);
data_label1 = char(label);
folder = part0_site_folder_rev1(rev_folder, label);
[~, leaf] = fileparts(strip(rev_folder, "right", filesep));
path_of = @(name) fullfile(folder, label + "_" + name + ".mat");
marker = path_of("file_" + extractAfter(string(leaf), "Rev") + "_grid_points_status");
old_folder = cd(folder);                       % the caches are in the current folder
restore = onCleanup(@() cd(old_folder));

% The old marker and points go first, so that a run that stops part way isn't
% taken for finished. The next two are the aggregate's, and the two after that
% aren't written for every input. The caches hold older code's geometry
old = [marker, path_of(["sim_array_list_bs", "rx_pointing", "tx_geometry", "reach_bound", "rx_pattern", "land_filter"])];
d = [dir(label + "_grid_points_*.mat"); dir(label + "_base_buffer_*.mat")];
old = [old, string(fullfile({d.folder}, {d.name}))];
for file = old(isfile(old))
    delete(file);
    if isfile(file)
        error("p2p:Part0Data", "Part 0 couldn't delete the old file %s.", file);
    end
end

% 1. Inputs
base_protection_pts = get("base_protection_pts");
base_polygon = get("base_polygon");
save_atomic_rev1(path_of("base_protection_pts"), struct(base_protection_pts=base_protection_pts));
save_atomic_rev1(path_of("base_polygon"), struct(base_polygon=base_polygon));
sim_inputs = location_sim_inputs_rev2(app, row, data_header, rev_inputs);
FreqMHz = sim_inputs.FreqMHz;
if sim_inputs.sizing_mode ~= 2                 % one area-mode table for the Rev folder
    for name = ["FreqMHz", "reliability", "tx_height_m", "max_itm_dist_km"]
        if isfield(rev_inputs, name) && ~isequal(sim_inputs.(name), rev_inputs.(name))
            error("p2p:AreaTable", "%s: %s is %s in cell_sim_data but the Rev folder's area-mode table uses %s.", ...
                label, name, mat2str(sim_inputs.(name)), mat2str(rev_inputs.(name)));
        end
    end
end
record = struct(sim_inputs=sim_inputs, part0_row={row}, part0_header=header, part0_rev=opts.part0_rev, ...
    part0_code_sha256=opts.code_sha, grid_inputs_sha256=opts.inputs_sha);
save_atomic_rev1(path_of("sim_inputs"), record);

% 2. Threshold
[dpa_threshold, required_pathloss] = part0_dpa_threshold_rev1(app, row, data_header, sim_inputs.bs_eirp_reductions);
save_atomic_rev1(path_of("dpa_threshold"), struct(dpa_threshold=dpa_threshold, required_pathloss=required_pathloss, ...
    bs_eirp_reductions=sim_inputs.bs_eirp_reductions));

% 3. Gain by azimuth, and the required path loss
[custom_antenna_pattern, tf_true_gain, gs_azimuth] = gain_by_azimuth(app, label, get, header, row, data_header, base_protection_pts, FreqMHz, path_of, opts.tf_plot);
save_atomic_rev1(path_of("custom_antenna_pattern"), struct(custom_antenna_pattern=custom_antenna_pattern));
relative = custom_antenna_pattern;
if ~tf_true_gain                               % the peak gain is already in the required path loss
    relative(:, 2) = custom_antenna_pattern(:, 2) - max(custom_antenna_pattern(:, 2));
end
azi_required_pathloss = relative;
azi_required_pathloss(:, 2) = required_pathloss + relative(:, 2);

% 4. Reach on each azimuth
need = azi_required_pathloss(:, 2);
tf_table_reaches = ~isempty(array_dist_pl) && max(array_dist_pl(:, 2)) >= max(need);     % the loss column only
switch sim_inputs.sizing_mode
    case 0
        if ~tf_table_reaches
            error("p2p:ReachBound", "%s: the Rev folder's area-mode table tops out at %.1f dB, below the %.1f dB required; raise max_itm_dist_km.", ...
                label, max([array_dist_pl(:, 2:end); NaN]), max(need));
        end
        nn_idx = nearestpoint_app(app, need, array_dist_pl(:, 2), 'next');
        azi_required_pathloss(:, 3) = array_dist_pl(nn_idx, 1)*sim_inputs.sim_scale_factor;
    case 1
        if tf_table_reaches                    % N_0 samples out to five times the area-mode reach
            nn_idx = nearestpoint_app(app, need, array_dist_pl(:, 2), 'next');
            n0_radius_km = 5*max(array_dist_pl(nn_idx, 1));
        else
            n0_radius_km = sim_inputs.max_itm_dist_km;
        end
        [bound_km, reach_bound] = reach_bound_rev1(app, azi_required_pathloss, base_protection_pts, sim_inputs, n0_radius_km);
        azi_required_pathloss(:, 3) = bound_km;
        reach_bound.azimuth_deg = azi_required_pathloss(:, 1);
        reach_bound.required_pathloss_db = need;
        reach_bound.bound_km = bound_km;
        reach_bound.n0_radius_km = n0_radius_km;
        save_atomic_rev1(path_of("reach_bound"), struct(reach_bound=reach_bound));
    case 2
        radius_km = get("sim_radius_km");
        if ~(isnumeric(radius_km) && isscalar(radius_km) && isfinite(radius_km) && radius_km > 0)
            error("p2p:SimInputs", "%s: sizing_mode 2 needs sim_radius_km, one positive number.", label);
        end
        azi_required_pathloss(:, 3) = double(radius_km);
end

% 5. Spacing, from the largest reach before sim_scale_factor and before the
% free-space cut, so that the steps are the same with and without the cut
if tf_table_reaches && sim_inputs.sizing_mode ~= 2
    nn_idx = nearestpoint_app(app, need, array_dist_pl(:, 2), 'next');
    d_max_km = max(array_dist_pl(nn_idx, 1));
else
    d_max_km = max(azi_required_pathloss(:, 3));
end
if sim_inputs.tf_fspl_cut == 1
    azi_required_pathloss = part0_free_space_reach_rev1(azi_required_pathloss, FreqMHz, sim_inputs.fspl_allowance_db);
end
site_spacing = struct(spacing_km=p2p_site_grid_spacing_rev1(sim_inputs.grid_spacing, d_max_km, ...
    steps_per_distance=sim_inputs.steps_per_distance, min_spacing_km=sim_inputs.min_spacing_km), ...
    run_spacing_km=sim_inputs.grid_spacing, d_max_km=d_max_km, ...
    steps_per_distance=sim_inputs.steps_per_distance, min_spacing_km=sim_inputs.min_spacing_km);
save_atomic_rev1(path_of("azi_required_pathloss"), struct(azi_required_pathloss=azi_required_pathloss));   % azimuth, loss (dB), reach (km)
save_atomic_rev1(path_of("wider_keyhole"), struct(wider_keyhole=azi_required_pathloss));

% 6. Buffer and grid
base_buffer = base_buffer_azi_multi_rev5(app, azi_required_pathloss, data_label1, base_protection_pts, opts.tf_plot == 1);
halfwidth_deg = sim_inputs.main_beam_halfwidth_deg;
if new_pattern_name_rev1(app, header, row) == "tabulated"
    halfwidth_deg = 180;                       % a table can have a narrow lobe anywhere: thin no line
end
[grid_points, layout] = part0_grid_points_rev2(app, data_label1, azi_required_pathloss, base_protection_pts, site_spacing.spacing_km, ...
    base_buffer, base_polygon, sim_inputs.tx_height_m, gs_azimuth, main_beam_halfwidth_deg=halfwidth_deg, min_dist_km=part0_min_dist_rev1(header, row));
n = size(grid_points, 1);
sim_array_list_bs = [grid_points, repmat(sim_inputs.bs_eirp_reductions, n, 1), (1:n).'];    % lat, lon, height, EIRP, ID
[on_land, land_filter] = part0_land_filter_rev1(app, header, row, label, sim_array_list_bs(:, 1), sim_array_list_bs(:, 2), elevation_fn=opts.elevation_fn);
if land_filter.rule ~= ""
    land_filter.lat = sim_array_list_bs(:, 1);
    land_filter.lon = sim_array_list_bs(:, 2);
    land_filter.keep = on_land;
    save_atomic_rev1(path_of("land_filter"), struct(land_filter=land_filter));
    sim_array_list_bs = sim_array_list_bs(on_land, :);
    sim_array_list_bs(:, 5) = (1:size(sim_array_list_bs, 1)).';
    p2p_trace_rev1(app, label + ": " + land_filter.n_sea + " points in the sea, " + land_filter.n_outside_us + " outside the US, and " ...
        + land_filter.n_low + " too low dropped, " + size(sim_array_list_bs, 1) + " left");
end
if ~isempty(opts.point_filter_fn)
    sim_array_list_bs = feval(opts.point_filter_fn, app, sim_array_list_bs, ...
        struct(label=label, base_protection_pts=base_protection_pts, spacing_km=site_spacing.spacing_km));
end
if opts.tf_plot == 1 && site_spacing.spacing_km >= 10
    plot_grid(label, grid_points, base_protection_pts, base_buffer, site_spacing.spacing_km);
end
save_atomic_rev1(path_of("site_spacing"), struct(site_spacing=site_spacing));
save_atomic_rev1(path_of("sim_array_list_bs"), struct(sim_array_list_bs=sim_array_list_bs));
save_atomic_rev1(marker, struct(comp_list=NaN));
p2p_trace_rev1(app, label + ": part 0, " + size(sim_array_list_bs, 1) + " points, " + layout + ", " + site_spacing.spacing_km + " km apart");
end

% ------------------------------------------------------------------------
function [pattern, tf_true_gain, gs_azimuth] = gain_by_azimuth(app, label, get, header, row, data_header, pts, FreqMHz, path_of, tf_plot)
% [azimuth, dBi]. tf_true_gain: the gain isn't in the threshold. gs_azimuth
% is where the radials of a one-receiver grid start
tf_true_gain = false;
gs_azimuth = [];
if any(header == "gs_azimuth")
    gs_azimuth = get("gs_azimuth");
end
azimuth = (0:1:360).';
named = new_pattern_name_rev1(app, header, row);
if named ~= "" && ~isequal(double(get("TF_Custom_Ant_Pattern")), 1)
    error("p2p:Part0Pattern", "%s: Antenna_Pattern_Str is %s, so TF_Custom_Ant_Pattern must be 1.", label, named);
end
sector = {cell_option_rev1(app, header, row, "sector_start_deg"), cell_option_rev1(app, header, row, "sector_width_deg")};
if named ~= "sector_sweep" && ~all(cellfun(@isempty, sector))
    error("p2p:Part0Pattern", "%s: sector_start_deg and sector_width_deg do nothing unless Antenna_Pattern_Str is sector_sweep.", label);
end
name = "";
if get("TF_Custom_Ant_Pattern") == 1
    name = string(get("Antenna_Pattern_Str"));
end
if get("TF_Custom_Ant_Pattern") == 0
    beamwidth = get("ant_hor_beamwidth");
    if beamwidth ~= 360 && any(header == "Antenna_Pattern_Str") && isequal(string(get("Antenna_Pattern_Str")), "flat_gain")
        error("p2p:Part0Pattern", "%s: Antenna_Pattern_Str is flat_gain, but ant_hor_beamwidth is %g. For a flat gain, set TF_Custom_Ant_Pattern to 1.", label, beamwidth);
    end
    if beamwidth == 360
        pattern = [azimuth, repmat(get("rx_ant_gain_mb"), numel(azimuth), 1)];
    else
        pattern = beamwidth_pattern(app, label, beamwidth, get("min_ant_loss"), azimuth);
    end
elseif name == "flat_gain"
    pattern = [azimuth, repmat(get("rx_ant_gain_mb"), numel(azimuth), 1)];
elseif ismember(name, ["itu_antenna_f1245", "itu_antenna_f699", "fcc_101_115_cat_a", "ntia_5_3_5", "manufacturer_fb"])
    [pattern, rx_pattern] = part0_rx_pattern_rev1(app, row, data_header, FreqMHz);
    save_atomic_rev1(path_of("rx_pattern"), struct(rx_pattern=rx_pattern));
    if abs(max(pattern(:, 2)) - get("rx_ant_gain_mb")) > 1e-9
        error("p2p:Part0Pattern", "%s: %s peak %.4f dBi is not rx_ant_gain_mb %.4f dBi.", label, name, max(pattern(:, 2)), get("rx_ant_gain_mb"));
    end
    plot_gain(tf_plot, label, rx_pattern.phi_deg, rx_pattern.gain_phi_dbi, "Off-axis angle (degrees)", name);
elseif name == "itu_antenna_appendix8_annex3"
    tf_true_gain = true;
    off_axis = part0_appendix8_pattern_rev1(FreqMHz, get("ant_diamter_m"), get("rx_ant_gain_mb"), 0:0.1:180);
    plot_gain(tf_plot, label, off_axis(:, 1), off_axis(:, 2), "Off-axis angle (degrees)", name);
    pattern = [azimuth, part0_appendix8_azi_gain_rev2(app, off_axis, gs_azimuth, get("gs_elevation"), get("tf_ant_square"))];
elseif name == "itu_antenna_aperec015v01"
    tf_true_gain = true;
    if size(pts, 1) ~= 1
        error("p2p:Part0Pattern", "%s: %s in a grid needs one receive point, not %d.", label, name, size(pts, 1));
    end
    aim = isfinite(gs_azimuth);                % one column for each satellite
    elevation = get("gs_elevation");
    if ~any(aim)
        error("p2p:Part0Pattern", "%s: %s needs gs_azimuth and gs_elevation.", label, name);
    end
    gain = rx_horizon_gain_rev3(app, azimuth, gs_azimuth(aim), elevation(aim), get("ant_diamter_m"), FreqMHz, get("ant_efficiency"));
    pattern = [azimuth, max(gain, [], 2)];
    [~, best] = max(pattern(:, 2));
    gs_azimuth = azimuth(best);
elseif name == "sector_sweep"
    if ~all(cellfun(@(v) isnumeric(v) && isscalar(v), sector))
        error("p2p:Part0Pattern", "%s: sector_sweep needs sector_start_deg and sector_width_deg, one number each.", label);
    end
    table_in = pattern_table(app, label, header, row, get, 180);
    start_deg = double(sector{1});
    width_deg = double(sector{2});
    if width_deg < 360                          % the radials, the edges, and the pattern's angles past each edge
        gs_azimuth = start_deg;
        azimuth = azimuths_with([start_deg + (0:359).'; start_deg - table_in(:, 1); start_deg + width_deg + table_in(:, 1)]);
    end
    pattern = [azimuth, sector_gain_rev1(app, azimuth, start_deg, width_deg, table_in(:, 1), table_in(:, 2))];
elseif name == "tabulated"
    table_in = pattern_table(app, label, header, row, get, 360);
    if table_in(1, 2) ~= table_in(end, 2)
        error("p2p:Part0Pattern", "%s: array_ant_pattern has %g dBi at 0 degrees and %g dBi at 360.", label, table_in(1, 2), table_in(end, 2));
    end
    if ~(isnumeric(gs_azimuth) && isreal(gs_azimuth) && isscalar(gs_azimuth) && isfinite(gs_azimuth))
        error("p2p:Part0Pattern", "%s: tabulated needs gs_azimuth, one number.", label);
    end
    azimuth = azimuths_with(gs_azimuth + [(0:359).'; table_in(:, 1)]);
    from_aim = mod(azimuth - gs_azimuth, 360);
    [off, at] = min(abs(from_aim - table_in(:, 1).'), [], 2);
    from_aim(off < 1e-9) = table_in(at(off < 1e-9), 1);     % a typed angle keeps its typed gain
    pattern = [azimuth, interp1(table_in(:, 1), table_in(:, 2), from_aim, "linear")];
    [~, best] = max(pattern(:, 2));             % the peak can be anywhere in the table
    gs_azimuth = azimuth(best);
else
    error("p2p:Part0Pattern", "Part 0: %s needs a custom antenna pattern type that part 0 does not handle.", label);
end
plot_gain(tf_plot, label, pattern(:, 1), pattern(:, 2), "Azimuth (degrees)", "custom_ant_gain");
end

function t = pattern_table(app, label, header, row, get, last_deg)
% array_ant_pattern, checked: angles from 0 to last_deg, and gains whose peak
% is rx_ant_gain_mb, because the limit already holds that gain
t = cell_option_rev1(app, header, row, "array_ant_pattern");
if ~(isnumeric(t) && isreal(t) && size(t, 1) >= 2 && size(t, 2) == 2 && all(isfinite(t), "all"))
    error("p2p:Part0Pattern", "%s: this pattern needs array_ant_pattern, two columns of numbers: angle and gain.", label);
end
t = double(t);
if t(1, 1) ~= 0 || t(end, 1) ~= last_deg || any(diff(t(:, 1)) <= 0)
    error("p2p:Part0Pattern", "%s: the angles in array_ant_pattern must go up from 0 to %d degrees.", label, last_deg);
end
if ~(abs(max(t(:, 2)) - get("rx_ant_gain_mb")) <= 1e-9)
    error("p2p:Part0Pattern", "%s: the peak of array_ant_pattern is %.4f dBi, but rx_ant_gain_mb is %.4f dBi.", label, max(t(:, 2)), get("rx_ant_gain_mb"));
end
end

function az = azimuths_with(extra_deg)
% 0 to 360 every 0.1 degree, plus these azimuths, so that a table looked up by
% its nearest row holds the exact edges and the peak
extra_deg = mod(extra_deg(:), 360);
extra_deg(extra_deg > 360 - 1e-9) = 0;
az = [uniquetol([extra_deg; (0:3599).'/10], 1e-9, DataScale=1); 360];
end

function pattern = beamwidth_pattern(app, label, beamwidth, min_ant_loss, azimuth)
% Loss relative to the main beam, from the beamwidth (not STATGAIN)
right = horizontal_antenna_loss_app(app, beamwidth, min_ant_loss);
left = flipud(right(2:end, :));
left(:, 1) = mod(-left(:, 1), 360);
last = nearestpoint_app(app, min(left(:, 1)), azimuth.', 'previous');
first = nearestpoint_app(app, max(right(:, 1)), azimuth.', 'next');
if last < first
    error("p2p:Part0Pattern", "Part 0: the antenna pattern for %s has its negative null after its positive null.", label);
end
middle = azimuth(first:last);
pattern = [right; middle, repmat(-min_ant_loss, numel(middle), 1); left];
end

function v = column_value(label, header, row, name)
k = find(header == name);
if ~isscalar(k)
    error("p2p:Part0Data", "%s: cell_sim_data has %d %s columns, not 1.", label, numel(k), name);
end
v = row{k};
end

function plot_gain(tf_plot, label, x, y, x_label, name)
if tf_plot ~= 1
    return
end
f = figure;
tidy = onCleanup(@() close(f));
plot(x, y, "-b")
xlabel(x_label)
ylabel("Antenna gain (dBi)")
grid on
title(label + ": " + name, Interpreter="none")
saveas(f, char(label + "_" + name + ".png"))
end

function plot_grid(label, grid_points, pts, buffer, spacing_km)
f = figure;
tidy = onCleanup(@() close(f));
geoscatter(grid_points(:, 1), grid_points(:, 2), 5, "r", "filled", DisplayName="Grid points")
hold on
geoplot(pts(:, 1), pts(:, 2), "xk", LineWidth=3, DisplayName="Federal system")
geoplot(buffer(:, 1), buffer(:, 2), "-b", LineWidth=3, DisplayName="Simulation area")
legend
title("Simulation area")
geobasemap landcover
drawnow
saveas(f, char("Sim_Area_Grid_" + label + "_" + spacing_km + "km.png"))
end
