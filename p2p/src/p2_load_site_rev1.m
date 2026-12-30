function L = p2_load_site_rev1(app, folder, label, sim_number, csd_rows)
%P2_LOAD_SITE_REV1 One location's points and path loss from parts 0 and 1, checked.
%   L = P2_LOAD_SITE_REV1(app, folder, label, sim_number, csd_rows)
%     folder    the location's folder in the Rev folder
%     csd_rows  cell_sim_data's header and the location's row
%   Parts 2 and 6 both read a location through this function (moved here from part 2
%   rev16 on 2026-12-25, with no change), so they use the same path loss:
%     - part 1's marker and inputs record must exist
%     - the row must equal the one that part 0 used
%     - every part 1 file must carry the record's part1_digest
%     - with tf_clutter 1 (every point) or 3 (urban and suburban points only),
%       part 1's P.2108 clutter is added to the path loss. With 3, part 1 has
%       written 0 dB for the other points
%   Fields: rx_pts (P by 2 or 3), bs (N by 3), azi, grid_km, pathloss (N by P
%   by K), prop_mode (N by P), reliability (1 by K), mitigation_dB, tf_clutter,
%   part1_files, part1_record, min_dist_km (1, or the row's own), whole_grid
%   (0 by 2, or for a row with a land_rule [lat lon] of the grid before points
%   were dropped), tf_ellipsoid (p2_margin_rev1's, true for sector_sweep and
%   tabulated).
%
%   Errors: p2p:Part2Inputs, p2p:Part2Load.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    folder (1, 1) string
    label (1, 1) string
    sim_number (1, 1) double
    csd_rows (2, :) cell
end
tag = label + "_ITM_" + sim_number;
p1_marker = fullfile(folder, tag + "_dll_status.mat");
p1_record_file = fullfile(folder, tag + "_part1_inputs.mat");
csd_rows = drop_mitigation_column_rev1(app, csd_rows);     % the aggregate's, which part 0 leaves out of part0_row
row = csd_rows(2, :);

% 1. Part 1 must be finished; the row must be part 0's
if ~isfile(p1_marker) || ~isfile(p1_record_file)
    error("p2p:Part2Inputs", "%s: part 1's marker or inputs record is missing; run part 1.", label);
end
p1_record = load_bounded(p1_record_file, "part1_inputs");
sim_inputs_file = fullfile(folder, label + "_sim_inputs.mat");
if ~isfile(sim_inputs_file)
    error("p2p:Part2Inputs", "%s: part 0's _sim_inputs.mat is missing; run part 0.", label);
end
if ~isequaln(load_bounded(sim_inputs_file, "part0_row"), row)
    error("p2p:Part2Inputs", "%s: the cell_sim_data row changed after part 0; run parts 0 and 1 again.", label);
end
row_inputs = location_sim_inputs_rev2(app, row, csd_rows(1, :).', struct());
for n = ["reliability", "mitigation_dB", "tf_clutter", "grid_spacing"]
    if ~isfield(row_inputs, n) || isempty(row_inputs.(n))
        error("p2p:Part2Inputs", "%s: the row has no %s.", label, n);
    end
end
rels = double(row_inputs.reliability(:).');
mitis = double(row_inputs.mitigation_dB(:).');
grid_km = double(row_inputs.grid_spacing);
tf_clutter = double(row_inputs.tf_clutter);
if ~isscalar(tf_clutter) || ~ismember(tf_clutter, [0 1 3])
    error("p2p:Part2Inputs", "%s: tf_clutter must be 0, 1, or 3.", label);
end

% 2. Part 0's points and table, part 1's files
rx_pts = double(load_bounded(fullfile(folder, label + "_base_protection_pts.mat"), "base_protection_pts"));
bs = double(load_bounded(fullfile(folder, label + "_sim_array_list_bs.mat"), "sim_array_list_bs"));
azi = double(load_bounded(fullfile(folder, label + "_azi_required_pathloss.mat"), "azi_required_pathloss"));
% Part 0's site grid spacing (2026-12-22, PLAN_sim_size.md): the boundary
% check's one-step rule uses the spacing the grid used. Rev folders built
% before it have no file and keep the row's grid_spacing.
spacing_file = fullfile(folder, label + "_site_spacing.mat");
if isfile(spacing_file)
    ss = load_bounded(spacing_file, "site_spacing");
    grid_km = double(ss.spacing_km);
end
whole_grid = zeros(0, 2);
if ~isempty(cell_option_rev1(app, string(csd_rows(1, :)), row, "land_rule"))
    f = load_bounded(fullfile(folder, label + "_land_filter.mat"), "land_filter");
    whole_grid = [f.lat, f.lon];
    if ~isequal(whole_grid(f.keep, :), bs(:, 1:2))
        error("p2p:Part2Inputs", "%s: part 0's _land_filter.mat doesn't match its points; run part 0 again.", label);
    end
end
rx_pts = rx_pts(:, 1:min(3, end));
bs = bs(:, 1:3);
P = size(rx_pts, 1);
N = size(bs, 1);
K = numel(rels);
p1_files = part1_files(folder, label, sim_number, P, tf_clutter);
p2p_trace_rev1(app, label + ": reading path loss for " + P + " receive points");
pathloss = NaN(N, P, K);
prop_mode = NaN(N, P);
for k = 1:P                      % P receive points, each its own files
    pl = load_digest(p1_files(k, 1), "pathloss", p1_record.digest, label);
    pm = load_digest(p1_files(k, 2), "prop_mode", p1_record.digest, label);
    if ~isequal(size(pl), [N K]) || size(pm, 1) ~= N
        error("p2p:Part2Inputs", "%s: receive point %d's path loss is %s, expected %d by %d.", label, k, mat2str(size(pl)), N, K);
    end
    if tf_clutter ~= 0
        cl = load_digest(p1_files(k, 3), "clutter_loss", p1_record.digest, label);
        if ~isequal(size(cl), [N K])
            error("p2p:Part2Inputs", "%s: receive point %d's clutter is %s, expected %d by %d.", label, k, mat2str(size(cl)), N, K);
        end
        pl = pl + cl;            % P.2108 clutter, column by column (Nick, 2026-12-19)
    end
    pathloss(:, k, :) = reshape(pl, N, 1, K);
    prop_mode(:, k) = pm(:, 1);
end
L = struct(rx_pts=rx_pts, bs=bs, azi=azi, grid_km=grid_km, pathloss=pathloss, prop_mode=prop_mode, reliability=rels, ...
    mitigation_dB=mitis, tf_clutter=tf_clutter, part1_files=p1_files, part1_record=p1_record, min_dist_km=part0_min_dist_rev1(string(csd_rows(1, :)), row), ...
    whole_grid=whole_grid, tf_ellipsoid=new_pattern_name_rev1(app, string(csd_rows(1, :)), row) ~= "");
end

% ------------------------------------------------------------------------
function files = part1_files(folder, label, sim_number, P, tf_clutter)
% P by 3: path loss, mode, clutter file of each receive point
files = fullfile(folder, ["ITM_pathloss", "ITM_prop_mode", "P2108_clutter_loss"] + "_" + (1:P).' + ...
    "_" + sim_number + "_" + label + ".mat");
need = files(:, 1:2 + (tf_clutter ~= 0));
missing = need(~isfile(need));
if ~isempty(missing)
    [~, n] = fileparts(missing(1));
    error("p2p:Part2Inputs", "%s: part 1's file %s is missing; run part 1.", label, n);
end
end

function v = load_digest(file, var, digest, label)
S = load_struct(file, [var, "part1_digest"]);
if ~isfield(S, "part1_digest") || string(S.part1_digest) ~= string(digest)
    [~, n] = fileparts(file);
    error("p2p:Part2Inputs", "%s: %s isn't from part 1's current run (digest differs); run part 1 again.", label, n);
end
v = S.(var);
end

function v = load_bounded(file, var)
v = load_struct(file, var).(var);
end

function S = load_struct(file, vars)
names = cellstr(vars);
for attempt = 1:10
    try
        S = load(file, names{:});
        if ~isfield(S, names{1})
            error("p2p:Part2Load", "%s has no %s.", file, names{1});
        end
        return
    catch err
        if attempt == 10 || err.identifier == "p2p:Part2Load"
            error("p2p:Part2Load", "Can't load %s from %s: %s", names{1}, file, err.message);
        end
        pause(0.5)
    end
end
end
