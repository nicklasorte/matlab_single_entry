function cell_sim_data = build_cell_sim_data_rev1(app, locations, run)
%BUILD_CELL_SIM_DATA_REV1 Build cell_sim_data from a table of locations and the run values.
%   cell_sim_data = BUILD_CELL_SIM_DATA_REV1(app, locations, run) returns
%   the cell array the Generic_Bugsplat wrappers load from
%   cell_sim_data.mat: a header row with the column names of
%   cell_sim_data_columns_rev1, then one row per location.
%
%   locations  table, one row per location. Variable names are
%              cell_sim_data column names; any subset. Required:
%              data_label1, latitude, longitude, rx_height. A variable
%              that is not a cell_sim_data column is appended after the
%              standard columns, under its own name, in table order. A
%              blank cell (NaN, "", missing, or []) takes the column's
%              default or run value.
%   run        struct of run values. Required fields: FreqMHz,
%              reliability, confidence, Tpol, tx_height_m,
%              bs_eirp_reductions, mitigation_dB, grid_spacing,
%              sim_scale_factor, tf_clutter, max_itm_dist_km. Optional:
%              any aggregate column name (margin, mc_size, ...), which
%              replaces that column's default.
%
%   Filled per row:
%     rx_lat, rx_lon         latitude, longitude
%     base_protection_pts    [latitude longitude rx_height]
%     base_polygon           [latitude longitude]
%     location_name          data_label1
%     freq_mhz               run FreqMHz
%     columns 53 to 62       the run value of the same name
%     agg_check_reliability, move_list_reliability   the row's reliability
%     input_hash             hash of the row's inputs (stable_hash_rev1), so a rerun
%                            can skip locations whose inputs didn't change
%
%   Threshold (dBm in rx_if_bw_mhz), unless the row gives dpa_threshold:
%     dpa_threshold = -138.7 + 10*log10(rx_if_bw_mhz) + 10*log10(Noise_TempK)
%                     + in_ratio + X_POL_dB + fdr_dB - G
%   G is rx_ant_gain_mb, because part0_grid_pts_azi_pathloss_folders_rev10_custant
%   normalizes the antenna pattern to 0 dB at its peak before it adds it to
%   required_pathloss. For Antenna_Pattern_Str
%   "itu_antenna_appendix8_annex3", part 0 keeps the absolute gain, so G is
%   0 (as FSS_Neighborhood rev25 does).
%   dpa_second_threshold uses second_in_ratio in place of in_ratio; NaN
%   when second_in_ratio is blank.
%     required_pathloss        = ceil(bs_eirp_reductions - dpa_threshold)
%     second_required_pathloss = ceil(bs_eirp_reductions - dpa_second_threshold)
%
%   limit_rule exact (an optional column, 2026-12-30): the two limits come
%   from rx_limit_rev1, and the two required path losses aren't rounded. A
%   row that also gives dpa_threshold or dpa_second_threshold stops.
%
%   Text values are stored as char, numbers as double, as the Generic_Bugsplat
%   init scripts store them.
%
%   Errors: single_entry:CellSimData (missing run field or column, blank or
%   repeated data_label1, a label that can't be a folder name, coordinates
%   out of range, threshold inputs missing or not finite).
%
%   Built-ins: isfield, matches; stable_hash_rev1 for input_hash (keyHash
%   changes between MATLAB sessions).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    locations table
    run (1, 1) struct
end

run_names = ["FreqMHz", "reliability", "confidence", "Tpol", "tx_height_m", "bs_eirp_reductions", ...
    "mitigation_dB", "grid_spacing", "sim_scale_factor", "tf_clutter", "max_itm_dist_km"];
miss = run_names(~isfield(run, run_names));
if ~isempty(miss)
    error("single_entry:CellSimData", "run has no field %s.", strjoin(miss, ", "));
end
n = height(locations);
if n == 0
    error("single_entry:CellSimData", "locations is empty.");
end

cols = cell_sim_data_columns_rev1(app);
loc_names = string(locations.Properties.VariableNames);
need = cols.name(cols.source == "required");
miss = need(~ismember(need, loc_names));
if ~isempty(miss)
    error("single_entry:CellSimData", "locations has no column %s.", strjoin(miss, ", "));
end
extra = loc_names(~ismember(loc_names, cols.name));
names = [cols.name; extra(:)];
check_option_names_rev1(app, names.');

% Start every row from the defaults, then copy the non-blank location values.
vals = repmat(cols.default.', n, 1);
vals(:, end + 1:numel(names)) = {[]};
for j = 1:numel(names)
    if ~ismember(names(j), loc_names)
        continue
    end
    v = column_cells(locations.(names(j)));
    keep = ~cellfun(@is_blank, v);
    vals(keep, j) = v(keep);
end
col = @(name) find(names == name, 1);

% Labels: present, unique, usable as a folder name
labels = string(vals(:, col("data_label1")));
if any(cellfun(@is_blank, vals(:, col("data_label1"))))
    error("single_entry:CellSimData", "Row %d: data_label1 is blank.", find(cellfun(@is_blank, vals(:, col("data_label1"))), 1));
end
bad = ~matches(labels, regexpPattern("[A-Za-z0-9_\-]+"));
if any(bad)
    error("single_entry:CellSimData", "data_label1 ""%s"" can't be a folder name (letters, digits, - and _ only).", labels(find(bad, 1)));
end
[~, first] = unique(labels, "stable");
if numel(first) < n
    error("single_entry:CellSimData", "data_label1 is repeated: %s.", strjoin(unique(labels(setdiff(1:n, first))), ", "));
end

% Run values, then the aggregate values the run replaces
for name = run_names(2:end)
    j = col(name);
    blank = cellfun(@is_blank, vals(:, j));
    vals(blank, j) = {run.(name)};
end
for name = cols.name(63:end).'
    if isfield(run, name)
        j = col(name);
        if cols.source(j) == "default"
            vals(cellfun(@(x) isequal(x, cols.default{j}), vals(:, j)), j) = {run.(name)};
        end
    end
end

for k = 1:n
    lab = labels(k);
    lat = number(vals{k, col("latitude")}, lab, "latitude");
    lon = number(vals{k, col("longitude")}, lab, "longitude");
    h = number(vals{k, col("rx_height")}, lab, "rx_height");
    if abs(lat) > 90 || abs(lon) > 180
        error("single_entry:CellSimData", "%s: latitude or longitude out of range.", lab);
    end
    vals{k, col("rx_lat")} = lat;
    vals{k, col("rx_lon")} = lon;
    vals{k, col("base_protection_pts")} = [lat, lon, h];
    vals{k, col("base_polygon")} = [lat, lon];
    if is_blank(vals{k, col("location_name")})
        vals{k, col("location_name")} = char(lab);
    end
    if is_blank(vals{k, col("freq_mhz")})
        vals{k, col("freq_mhz")} = run.FreqMHz;
    end
    rel = vals{k, col("reliability")};
    for name = ["agg_check_reliability", "move_list_reliability"]
        if is_blank(vals{k, col(name)}) || isequal(vals{k, col(name)}, run_or_nan(run, name))
            vals{k, col(name)} = rel;
        end
    end

    % Thresholds and required path loss
    eirp = vals{k, col("bs_eirp_reductions")};
    if ~(isnumeric(eirp) && isscalar(eirp) && isfinite(eirp))
        error("single_entry:CellSimData", "%s: bs_eirp_reductions must be one finite number.", lab);
    end
    thr = vals{k, col("dpa_threshold")};
    thr2 = vals{k, col("dpa_second_threshold")};
    in2 = vals{k, col("second_in_ratio")};
    exact = rx_limit_rev1(app, names.', vals(k, :));      % [] unless limit_rule is exact
    if ~isempty(exact)
        if ~is_blank(thr) || ~is_blank(thr2)
            error("single_entry:CellSimData", "%s: dpa_threshold or dpa_second_threshold is typed in, and limit_rule is exact. Use one of them.", lab);
        end
        thr = exact;
        if ~is_blank(in2)
            thr2 = rx_limit_rev1(app, names.', vals(k, :), "second_in_ratio");
        end
    elseif is_blank(thr)
        bw = number(vals{k, col("rx_if_bw_mhz")}, lab, "rx_if_bw_mhz");
        temp_k = number(vals{k, col("Noise_TempK")}, lab, "Noise_TempK");
        in = number(vals{k, col("in_ratio")}, lab, "in_ratio");
        xpol = number(vals{k, col("X_POL_dB")}, lab, "X_POL_dB");
        fdr = number(vals{k, col("fdr_dB")}, lab, "fdr_dB");
        if strcmp(vals{k, col("Antenna_Pattern_Str")}, 'itu_antenna_appendix8_annex3')
            g = 0;   % part 0 keeps this pattern's absolute gain
        else
            g = number(vals{k, col("rx_ant_gain_mb")}, lab, "rx_ant_gain_mb");
        end
        if bw <= 0 || temp_k <= 0
            error("single_entry:CellSimData", "%s: rx_if_bw_mhz and Noise_TempK must be positive.", lab);
        end
        base = -138.7 + 10*log10(bw) + 10*log10(temp_k) + xpol + fdr - g;
        thr = base + in;
        if is_blank(thr2) && ~is_blank(in2)
            thr2 = base + number(in2, lab, "second_in_ratio");
        end
    else
        thr = number(thr, lab, "dpa_threshold");
    end
    if is_blank(thr2)
        thr2 = NaN;
    end
    vals{k, col("dpa_threshold")} = thr;
    vals{k, col("dpa_second_threshold")} = thr2;
    vals{k, col("required_pathloss")} = ceil(eirp - thr);
    vals{k, col("second_required_pathloss")} = ceil(eirp - thr2);
    if ~isempty(exact)
        vals{k, col("required_pathloss")} = eirp - thr;
        vals{k, col("second_required_pathloss")} = eirp - thr2;
    end

    % Hash of the inputs: every column but the hash itself
    hashed = vals(k, :);
    hashed{col("input_hash")} = '';
    vals{k, col("input_hash")} = stable_hash_rev1(hashed);   % same in every session (keyHash isn't)
end

cell_sim_data = [cellstr(names).'; vals];
end

function c = column_cells(v)
% A table column as an n-by-1 cell of scalars, text as char.
if iscell(v)
    c = v;
elseif isstring(v)
    c = cellstr(v);
    c(ismissing(v)) = {''};
elseif iscategorical(v)
    c = cellstr(string(v));
elseif size(v, 2) > 1
    c = num2cell(v, 2);
else
    c = num2cell(v);
end
for i = 1:numel(c)
    if isstring(c{i}) && isscalar(c{i})
        c{i} = char(c{i});
    end
end
end

function tf = is_blank(x)
tf = isempty(x) || (isscalar(x) && ((isnumeric(x) && isnan(x)) || ismissing(x))) ...
    || ((ischar(x) || isstring(x)) && strlength(string(x)) == 0);
end

function x = number(x, lab, name)
if ~(isnumeric(x) && isscalar(x) && isfinite(x))
    error("single_entry:CellSimData", "%s: %s must be one finite number.", lab, name);
end
x = double(x);
end

function v = run_or_nan(run, name)
v = NaN;
if isfield(run, name)
    v = run.(name);
end
end
