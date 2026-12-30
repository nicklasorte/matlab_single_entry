function results = backward_compat_run_rev1(work_folder)
%BACKWARD_COMPAT_RUN_REV1 Run the frozen cases with the code on the path, and return every number they give.
%   results = BACKWARD_COMPAT_RUN_REV1(work_folder) runs Parts 0, 1, and 2 on
%   made-up Kansas sites in <work_folder>/Rev1 and Rev2, and returns a struct:
%     rows   cell_sim_data of each run, input_hash included
%     Rev1   every site's saved variables, by site and then by file: antenna
%            patterns, sizing modes, clutter, several receive points, and
%            optional columns, each with 2 reliabilities and 2 mitigations
%     Rev2   the same for two radio astronomy sites (ras_cell_sim_data_rev1)
%   A folder that is already there is used again, so an old Rev folder can be
%   opened with new code.
%
%   What changes with the code and not with the answer is left out: code and
%   settings hashes, and the path loss cache.
%   test_backward_compat_rev1 compares two of these structs.
%
%   Rows with a second I/N and with a typed limit are in, and so is Part 2's
%   summary table. Not frozen here: figures, Parts 4 to 7, the handset and base_stations grids, and
%   tf_itm_dll 1.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    work_folder (1, 1) string
end
if ~isfolder(work_folder)
    mkdir(work_folder);
end
results = struct();
[csd, run, table_km] = pattern_sites();
results.rows.Rev1 = csd;
results.Rev1 = run_parts(fullfile(work_folder, "Rev1"), csd, run, table_km);
[csd, run] = astronomy_sites(work_folder);
results.rows.Rev2 = csd;
results.Rev2 = run_parts(fullfile(work_folder, "Rev2"), csd, run, run.array_dist_pl);
end

% ------------------------------------------------------------------------
function [csd, run, table_km] = pattern_sites()
run = struct(FreqMHz=7200, reliability=[10 50], confidence=50, Tpol=1, tx_height_m=25, bs_eirp_reductions=25, mitigation_dB=[0 10], ...
    grid_spacing=2, sim_scale_factor=1, tf_clutter=0, max_itm_dist_km=20, tf_itm_dll=0);
table_km = [(0.5:0.5:50).', 100 + 5*(0.5:0.5:50).'*[1 1.1]];         % made up: distance (km), loss (dB)
dish = struct(TF_Custom_Ant_Pattern=1, rx_ant_gain_mb=30, gs_azimuth=45, ant_diamter_m=1.2);
s = struct();
s.flat = struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str="flat_gain");
s.old_flat = struct(ant_hor_beamwidth=360);
s.unused = struct(ant_hor_beamwidth=360, rx_nf=5, array_ant_pattern=[0 9; 360 9]);
s.beamwidth = struct(ant_hor_beamwidth=40, min_ant_loss=20);
s.f1245 = with(dish, Antenna_Pattern_Str="itu_antenna_f1245");
s.f699 = with(dish, Antenna_Pattern_Str="itu_antenna_f699", gs_azimuth=45.35);
s.fcc = with(dish, Antenna_Pattern_Str="fcc_101_115_cat_a", rx_ant_gain_mb=40, ant_diamter_m=2.4, FreqMHz=7000);
s.ntia = with(dish, Antenna_Pattern_Str="ntia_5_3_5");
s.maker = with(dish, Antenna_Pattern_Str="manufacturer_fb", ant_fb_db=50);
s.appendix8 = with(dish, Antenna_Pattern_Str="itu_antenna_appendix8_annex3", gs_elevation=5);
s.two_satellites = with(dish, Antenna_Pattern_Str="itu_antenna_aperec015v01", gs_azimuth=[120 240], gs_elevation=[30 20], ant_efficiency=0.6);
s.array = with(s.flat);                                           % several receive points, set below
s.table_reach = with(s.flat, sizing_mode=0, sim_scale_factor=2);
s.bound_reach = with(s.flat, sizing_mode=1, bound_margin_db=0, bs_eirp_reductions=15);
s.free_space_cut = with(s.flat, tf_fspl_cut=1, sim_radius_km=40);
s.close_in = with(s.flat, min_dist_km=0.1, min_spacing_km=0.1, grid_spacing=0.25, sim_radius_km=3, bs_eirp_reductions=2);
s.clutter_1 = with(s.flat, tf_clutter=1, bs_eirp_reductions=55);
s.clutter_3_urban = with(s.flat, tf_clutter=3, tx_height_m=20, bs_eirp_reductions=55);
s.clutter_3_rural = with(s.flat, tf_clutter=3, tx_height_m=35);
s.horizontal = with(s.flat, Tpol=0);
s.typed_limit = with(s.flat, dpa_threshold=-110, second_in_ratio=0);
s.second_ratio = with(s.flat, second_in_ratio=0);
s.empty = with(s.flat, sim_radius_km=0.5);                       % the whole area is inside 1 km

labels = string(fieldnames(s));
n = numel(labels);
base = struct(latitude=38.5, longitude=-98.5, rx_height=10, rx_if_bw_mhz=10, Noise_TempK=290, in_ratio=-6, X_POL_dB=0, fdr_dB=0, ...
    rx_ant_gain_mb=0, sizing_mode=2, sim_radius_km=20, steps_per_distance=10, FreqMHz=7200);
names = string(fieldnames(base));
for k = 1:n
    names = union(names, string(fieldnames(s.(labels(k)))), "stable");
end
loc = table(labels, VariableNames="data_label1");
for name = names.'
    v = cell(n, 1);
    for k = 1:n
        if isfield(s.(labels(k)), name)
            v{k} = s.(labels(k)).(name);
        elseif isfield(base, name)
            v{k} = base.(name);
        end
    end
    loc.(name) = v;
end
csd = build_cell_sim_data_rev1(1, loc, run);
k = find(labels == "array") + 1;
points = [38.5 -98.5 10; 38.53 -98.46 12];
csd{k, string(csd(1, :)) == "base_protection_pts"} = points;
csd{k, string(csd(1, :)) == "base_polygon"} = points(:, 1:2);
end

function s = with(s, varargin)
for k = 1:2:numel(varargin)
    s.(varargin{k}) = varargin{k + 1};
end
end

function [csd, run] = astronomy_sites(work_folder)
% The two made-up sites of test_ras_units_rev1, one an array
v = struct();
v.Run = struct(FreqMHz=2695, bs_bw_mhz=10, rx_temp_k=100, bs_eirp_dbm=40, tx_height_m=35, reliability=[10 50], grid_spacing_km=4, ...
    max_radius_km=20, mitigation_dB=[0 5]);
v.Locations = table(["K1"; "K2"], ["Made-up one"; "Made-up two"], [1; 1], [38.5; 38.9], [-98.5; -99.5], [12; 12], [0; 3], [NaN; 45], ...
    VariableNames=["data_label1", "location_name", "run", "latitude", "longitude", "rx_height_m", "rx_ant_gain_dbi", "bs_eirp_dbm"]);
v.Points = table(["K2"; "K2"], [38.9; 38.95], [-99.5; -99.45], [12; 15], VariableNames=["data_label1", "latitude", "longitude", "rx_height_m"]);
v.Levels = table(["high"; "low"], [-150; -180], VariableNames=["level_name", "spfd_dbw_m2_hz"]);
v.Places = table(strings(0, 1), strings(0, 1), zeros(0, 1), zeros(0, 1), VariableNames=["data_label1", "place_name", "latitude", "longitude"]);
file = fullfile(work_folder, "ras.xlsx");
if ~isfile(file)
    make_ras_template_rev1(file, v);
end
[csd, run] = ras_cell_sim_data_rev1(1, read_ras_workbook_rev1(1, file));
end

% ------------------------------------------------------------------------
function r = run_parts(rev, csd, run, array_dist_pl)
if ~isfolder(rev)
    write_rev_folder_rev1(1, rev, csd, run);
end
inputs = rmfield(run, intersect(fieldnames(run), {'array_dist_pl', 'tf_itm_dll'}));
here = pwd;
back = onCleanup(@() cd(here));
part0_sim_points_rev15(1, rev, csd, table(), array_dist_pl=array_dist_pl, rev_inputs=inputs);
part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 0, 0, 0)
part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(1, rev, csd, 0, 0)
r = struct();
for label = string(csd(2:end, 1)).'
    d = dir(fullfile(rev, label, "*.mat"));
    site = struct();
    for f = sort(string({d.name}))
        if endsWith(f, "_part1_inputs.mat") || contains(f, "_base_buffer_") || contains(f, "_grid_points_" + digitsPattern)
            continue                                          % settings hashes, and Part 0's own caches
        end
        x = load(fullfile(rev, label, f));
        for gone = ["part0_code_sha256", "grid_inputs_sha256", "part1_digest", "part2_digest"]
            if isfield(x, gone)
                x = rmfield(x, gone);
            end
        end
        site.(matlab.lang.makeValidName(erase(f, ".mat"))) = x;
    end
    r.(label) = site;
end
[~, leaf] = fileparts(rev);
r.summary.table = removevars(readtable(fullfile(rev, "part2_summary_ITM_" + extractAfter(leaf, "Rev") + ".csv"), TextType="string"), "status");
end
