function sim_inputs = location_sim_inputs_rev2(app, temp_single_cell_sim_data, data_header, rev_inputs)
%LOCATION_SIM_INPUTS_REV2 One location's run inputs from its cell_sim_data row, with sizing inputs.
%   sim_inputs = LOCATION_SIM_INPUTS_REV2(app, temp_single_cell_sim_data,
%       data_header, rev_inputs)
%   returns a struct with the run inputs that the wrapper loads from the Rev
%   folder before part 0, taken from the location's cell_sim_data row so
%   each location can have its own values:
%     reliability, confidence, FreqMHz, Tpol, grid_spacing, mitigation_dB,
%     tx_height_m, bs_eirp_reductions, sim_scale_factor, tf_clutter,
%     max_itm_dist_km
%   and, new in rev2 (PLAN_sim_size.md), the simulation-limit inputs:
%     sizing_mode          0 = factor (reach x sim_scale_factor), 1 = bound
%                          (reach_bound_rev1), 2 = the row's sim_radius_km in
%                          every direction (part0_grid_site_rev1); default 0
%     bound_margin_db      dB added to the requirement for the bound; default 20
%     bound_height_factor  multiplier on both antenna heights; default 2
%   and the site grid spacing inputs (2026-12-22; p2p_site_grid_spacing_rev1):
%     steps_per_distance   grid steps across the largest area-mode
%                          distance; default 15
%     min_spacing_km       floor on a site's spacing (km); default 0.25
%   and the main beam sector of the radial grid (part0_grid_points_rev2):
%     main_beam_halfwidth_deg  every radial point within this angle of the
%                          boresight is kept; default 3, 0 for no sector
%   and the free-space cut of the reach (part0_free_space_reach_rev1):
%     tf_fspl_cut          1 stops each azimuth at the free-space distance;
%                          default 0
%     fspl_allowance_db    how far below free space path loss may be (dB);
%                          default 1
%   A missing column, or a blank or NaN cell, takes the value from
%   rev_inputs (the Rev folder's file), so older Rev folders still run. The
%   sizing and spacing inputs then fall back to the defaults above.
%   FreqMHz is the location's one frequency: ITM, P.2108, the area-mode
%   table, and the antenna pattern all use it.
%
%   Inputs
%     temp_single_cell_sim_data  one row of cell_sim_data (1-by-N cell)
%     data_header                cell_sim_data(1,:)' (column names)
%     rev_inputs                 struct with the Rev folder's values; a field
%                                left out has no fallback
%
%   Output: sim_inputs, one field per name above.
%
%   Errors: p2p:SimInputs (a value missing from both the row and
%   rev_inputs, a repeated column, a non-numeric or non-finite value, or
%   grid_spacing, sim_scale_factor, FreqMHz, steps_per_distance, or
%   min_spacing_km not positive; sizing_mode not
%   0, 1, or 2; bound_margin_db negative; bound_height_factor below 1;
%   main_beam_halfwidth_deg not one value from 0 to 180; tf_fspl_cut not 0
%   or 1; fspl_allowance_db negative).
%
%   Built-ins: matches, isfield, ismember.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    temp_single_cell_sim_data cell
    data_header cell
    rev_inputs (1, 1) struct
end

names = ["reliability", "confidence", "FreqMHz", "Tpol", "grid_spacing", "mitigation_dB", ...
    "tx_height_m", "bs_eirp_reductions", "sim_scale_factor", "tf_clutter", "max_itm_dist_km", ...
    "sizing_mode", "bound_margin_db", "bound_height_factor", "steps_per_distance", "min_spacing_km", ...
    "main_beam_halfwidth_deg", "tf_fspl_cut", "fspl_allowance_db"];
defaults = struct(sizing_mode=0, bound_margin_db=20, bound_height_factor=2, ...   % Nick, 2026-12-19
    steps_per_distance=15, min_spacing_km=0.25, main_beam_halfwidth_deg=3, ...    % Nick, 2026-12-22
    tf_fspl_cut=0, fspl_allowance_db=1);                                          % Nick, 2026-12-23; P2P sets the cut on
positive = ["FreqMHz", "grid_spacing", "sim_scale_factor", "max_itm_dist_km", "steps_per_distance", "min_spacing_km"];
header = string(data_header);
sim_inputs = struct();
for name = names
    idx = find(matches(header, name));
    if numel(idx) > 1
        error("p2p:SimInputs", "cell_sim_data has %d %s columns.", numel(idx), name);
    end
    v = [];
    if ~isempty(idx)
        v = temp_single_cell_sim_data{idx};
        if isnumeric(v) && ~isempty(v) && all(isnan(v(:)))
            v = [];
        end
    end
    if isempty(v)
        if ~isfield(rev_inputs, name) && isfield(defaults, name)
            rev_inputs.(name) = defaults.(name);
        end
        if ~isfield(rev_inputs, name)
            error("p2p:SimInputs", "%s is in neither cell_sim_data nor the Rev folder.", name);
        end
        v = rev_inputs.(name);
    end
    if ~(isnumeric(v) || islogical(v)) || isempty(v) || ~all(isfinite(v(:)))
        error("p2p:SimInputs", "%s must be finite numbers.", name);
    end
    if any(name == positive) && any(v(:) <= 0)
        error("p2p:SimInputs", "%s must be positive.", name);
    end
    if name == "sizing_mode" && ~(isscalar(v) && ismember(v, [0 1 2]))
        error("p2p:SimInputs", "sizing_mode must be 0 (factor), 1 (bound), or 2 (sim_radius_km).");
    end
    if name == "bound_margin_db" && any(v(:) < 0)
        error("p2p:SimInputs", "bound_margin_db must be 0 or more.");
    end
    if name == "bound_height_factor" && any(v(:) < 1)
        error("p2p:SimInputs", "bound_height_factor must be 1 or more.");
    end
    if name == "main_beam_halfwidth_deg" && ~(isscalar(v) && v >= 0 && v <= 180)
        error("p2p:SimInputs", "main_beam_halfwidth_deg must be one value from 0 to 180.");
    end
    if name == "tf_fspl_cut" && ~(isscalar(v) && ismember(v, [0 1]))
        error("p2p:SimInputs", "tf_fspl_cut must be 0 (off) or 1 (on).");
    end
    if name == "fspl_allowance_db" && ~(isscalar(v) && v >= 0)
        error("p2p:SimInputs", "fspl_allowance_db must be one value of 0 or more.");
    end
    sim_inputs.(name) = double(v);
end
end
