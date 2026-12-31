function out = part0_base_stations_rev3(app, rev_folder, cell_sim_data, label, towers, norm_aas_zero_elevation_data, ue_grid, opts)
%PART0_BASE_STATIONS_REV3 Part 0 for one aggregate case: towers or handsets in range, dish pointing, and fixed gains.
%   out = PART0_BASE_STATIONS_REV3(app, rev_folder, cell_sim_data, label,
%       towers, norm_aas_zero_elevation_data)
%   computes one case (one row of cell_sim_data) and writes, in
%   <rev_folder>/<label>, the files of part0_site_files_rev1:
%     _sim_inputs            part0_row (the row), part0_rev, site_label,
%                            tower_file_sha256, part0_code_sha256,
%                            part0_header (the column names), and
%                            part0_inputs_sha256 (the inputs_sha option: a
%                            hash of the tower table and pattern)
%     _base_protection_pts, _base_polygon
%     _sim_array_list_bs     part0_sim_array_rev1: 9 columns, all finite
%     _custom_antenna_pattern   [azimuth, gain in dBi] of the site: the
%                            highest gain of all its dishes at each azimuth,
%                            pointing included. The old Part 2 reads it
%     _dpa_threshold, _ant_beamwidth, _min_ant_loss, _min_azimuth, _max_azimuth
%     _rx_pointing           satellites; dish azimuth and elevation (P-by-S,
%                            NaN where antenna p doesn't point at satellite
%                            s); peak gain (P-by-1); and by azimuth, toward
%                            the horizon: off_axis_deg and dish_gain_dbi
%                            (N-by-P-by-S), and gain_dbi, the higher gain of
%                            each antenna's satellites (N-by-P)
%     _tx_geometry           part0_tx_geometry_rev1: dist_km,
%                            az_site_to_tx_deg, rx_gain_dbi, tx_gain_db,
%                            each N-by-P
%     _file_<sim>_grid_points_status   completion marker, written last
%   Call it through part0_sim_points_rev15, which skips a finished site and
%   keeps two servers off one site. This function always recomputes: it
%   deletes the marker, then the site's old Part 2 results
%   (part0_reset_part2_rev1), then writes every file.
%
%   Receive gain (Antenna_Pattern_Str in the row)
%     flat_gain, or blank in older rows   rx_ant_gain_mb at every azimuth, for
%            every antenna
%     itu_antenna_aperec015v01   each antenna is aimed at each of its
%            satellites, by the row's gs_azimuth and gs_elevation.
%            rx_horizon_gain_rev3 gives the gain toward the horizon, 0
%            degrees elevation, every 0.1 degrees of azimuth. The higher gain
%            at each azimuth is used (2026-12-28)
%   Each pattern is already turned to true azimuth, and the row's beamwidth
%   of 360 makes the old Part 2 evaluate one pointing, so it isn't turned
%   again.
%
%   Changes from rev2: one case holds every satellite of the site, and its
%   gain is the highest of its dishes. rev2 took one satellite per case.
%
%   norm_aas_zero_elevation_data is the Rev folder's tower pattern. Left
%   out, it is loaded from <rev_folder>/norm_aas_zero_elevation_data.mat.
%
%   Handsets (tx_source ue_grid). towers is then the site's own table from
%   part0_ue_grid_rev1, already inside the radius, and ue_grid is that
%   function's info, which _sim_inputs.mat holds too. A handset has the same
%   gain in every direction, so a transmit pattern that isn't 0 dB stops the
%   site.
%
%   Errors: agg:Part0 (no tower in range, a label that isn't one row, a
%   tx_source that isn't base_stations or ue_grid, or a transmit pattern
%   that isn't 0 dB for handsets).
%
%   Library: part0_towers_in_range_rev1, part0_sim_array_rev1,
%   part0_tx_geometry_rev1, part0_reset_part2_rev1,
%   rx_horizon_gain_rev3, save_atomic_rev1.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string {mustBeFolder}
    cell_sim_data cell
    label (1, 1) string
    towers table
    norm_aas_zero_elevation_data double = []
    ue_grid struct {mustBeScalarOrEmpty} = struct([])
    opts.inputs_sha (1, 1) string = ""
end
rev_folder = strip(rev_folder, "right", filesep);
cell_sim_data = drop_mitigation_column_rev1(app, cell_sim_data);
header = string(cell_sim_data(1, :));
k = find(string(cell_sim_data(2:end, 1)) == label) + 1;
if ~isscalar(k)
    error("agg:Part0", "%s has %d rows in cell_sim_data.", label, numel(k));
end
row = cell_sim_data(k, :);
get = @(name) row{matches(header, name)};
if ~any(header == "tx_source") || ~ismember(string(get("tx_source")), ["base_stations", "ue_grid"])
    error("agg:Part0", "%s: part0_base_stations_rev3 runs tx_source base_stations and ue_grid only.", label);
end
handsets = string(get("tx_source")) == "ue_grid";
if handsets == isempty(ue_grid)
    error("agg:Part0", "%s: ue_grid (part0_ue_grid_rev1's info) goes with tx_source ue_grid, and only with it.", label);
end
if isempty(norm_aas_zero_elevation_data)
    norm_aas_zero_elevation_data = load(fullfile(rev_folder, "norm_aas_zero_elevation_data.mat"), "norm_aas_zero_elevation_data").norm_aas_zero_elevation_data;
end
[~, leaf] = fileparts(rev_folder);
sim_number = extractAfter(string(leaf), "Rev");
folder = part0_site_folder_rev1(rev_folder, label);
if ~isfolder(folder)
    mkdir(folder);
end
path_of = @(name) fullfile(folder, label + "_" + name + ".mat");
marker = path_of("file_" + sim_number + "_grid_points_status");
if isfile(marker)
    delete(marker);                            % a run that stops part way isn't taken for finished
end
part0_reset_part2_rev1(app, rev_folder, label);

% Towers in range of any antenna, as the 9-column list
pts = double(get("base_protection_pts"));
near = towers;                                 % handsets: the grid is already the circle
% BRANCH: tx_source base_stations takes the towers in range. ue_grid takes every handset of the grid
if ~handsets
    near = part0_towers_in_range_rev1(app, towers, pts, get("sim_radius_km"));
end
if height(near) == 0
    error("agg:Part0", "%s: no tower within %g km.", label, get("sim_radius_km"));
end
bs = part0_sim_array_rev1(app, near, get("bs_eirp_reductions"));

% Receive gain by azimuth, one pattern per antenna
az = (0:0.1:359.9).';
p = size(pts, 1);
flat = get("rx_ant_gain_mb");
pointing = struct(sat_id="", sat_lon_deg=NaN, gs_azimuth=NaN(p, 1), gs_elevation=NaN(p, 1), gmax_dbi=repmat(flat, p, 1), ...
    azimuth_deg=az, off_axis_deg=NaN(numel(az), p), dish_gain_dbi=repmat(flat, numel(az), p), gain_dbi=repmat(flat, numel(az), p));
name = get("Antenna_Pattern_Str");
if isempty(name) || all(ismissing(string(name)))
    name = "";
end
if ~ismember(string(name), ["", "flat_gain", "itu_antenna_aperec015v01"])
    error("agg:Part0", "%s: Antenna_Pattern_Str %s isn't a pattern for towers or handsets. Use flat_gain or itu_antenna_aperec015v01.", label, string(name));
end
% BRANCH: a dish pattern, or one flat gain (rx_ant_gain_mb, dBi) in every direction
if string(name) == "itu_antenna_aperec015v01"
    if any(header == "TF_Custom_Ant_Pattern") && ~isequal(double(get("TF_Custom_Ant_Pattern")), 1)
        error("agg:Part0", "%s: Antenna_Pattern_Str is a dish, but TF_Custom_Ant_Pattern isn't 1. For a flat gain, use flat_gain.", label);
    end
    pointing.sat_id = split(string(get("Sat_ID"))).';
    pointing.sat_lon_deg = get("sat_lon_deg");
    pointing.pointing_method = string(get("pointing_method"));
    pointing.gs_azimuth = get("gs_azimuth");
    pointing.gs_elevation = get("gs_elevation");
    aim = ~isnan(pointing.gs_azimuth);        % antenna by satellite
    [pointing.off_axis_deg, pointing.dish_gain_dbi] = deal(NaN([numel(az), size(aim)]));
    [pointing.dish_gain_dbi(:, aim), pointing.off_axis_deg(:, aim), gmax_dbi] = rx_horizon_gain_rev3(app, az, ...
        pointing.gs_azimuth(aim), pointing.gs_elevation(aim), get("ant_diamter_m"), get("FreqMHz"), get("ant_efficiency"));
    pointing.gmax_dbi = repmat(gmax_dbi(1), p, 1);
    % ASSUMPTION: an antenna that tracks several satellites has, at each azimuth, the highest gain of its
    % pointings (dBi)
    pointing.gain_dbi = max(pointing.dish_gain_dbi, [], 3);        % max skips the NaN of a satellite the antenna doesn't use
end
patterns = reshape(num2cell(reshape([repmat(az, 1, p); pointing.gain_dbi], numel(az), 2, p), [1 2]), 1, p);
% OUTPUT: the highest gain of the antennas at each azimuth (dBi). The path calculation uses each
% antenna's own pattern
site_pattern = [az, max(pointing.gain_dbi, [], 2)];
geometry = part0_tx_geometry_rev1(app, bs, pts, patterns, norm_aas_zero_elevation_data);
if handsets && any(geometry.tx_gain_db ~= 0, "all")
    error("agg:Part0", "%s: norm_aas_zero_elevation_data isn't 0 dB in every direction, and handsets have no pattern.", label);
end

tower_sha = "";
if any(header == "tower_file_sha256")
    tower_sha = string(get("tower_file_sha256"));
end
inputs = struct(part0_row={row}, part0_header=header, part0_inputs_sha256=opts.inputs_sha, part0_rev='part0_base_stations_rev3', ...
    site_label=label, tower_file_sha256=tower_sha, part0_code_sha256=part0_code_sha256_rev1(string(get("tx_source"))));
if handsets
    inputs.ue_grid = ue_grid;                  % counts, and the hashes of the points and the boundary
end
save_atomic_rev1(path_of("sim_inputs"), inputs);
save_atomic_rev1(path_of("base_protection_pts"), struct(base_protection_pts=pts));
save_atomic_rev1(path_of("base_polygon"), struct(base_polygon=get("base_polygon")));
save_atomic_rev1(path_of("rx_pointing"), struct(rx_pointing=pointing));
save_atomic_rev1(path_of("custom_antenna_pattern"), struct(custom_antenna_pattern=site_pattern));
save_atomic_rev1(path_of("dpa_threshold"), struct(dpa_threshold=get("dpa_threshold")));
save_atomic_rev1(path_of("ant_beamwidth"), struct(ant_beamwidth=get("ant_hor_beamwidth")));
save_atomic_rev1(path_of("min_ant_loss"), struct(min_ant_loss=get("min_ant_loss")));
save_atomic_rev1(path_of("min_azimuth"), struct(min_azimuth=get("min_azimuth")));
save_atomic_rev1(path_of("max_azimuth"), struct(max_azimuth=get("max_azimuth")));
save_atomic_rev1(path_of("sim_array_list_bs"), struct(sim_array_list_bs=bs));
save_atomic_rev1(path_of("tx_geometry"), struct(tx_geometry=geometry));
save_atomic_rev1(marker, struct(comp_list=NaN));
out = struct(sim_array_list_bs=bs, custom_antenna_pattern=site_pattern, pointing=pointing, tx_geometry=geometry);
end
