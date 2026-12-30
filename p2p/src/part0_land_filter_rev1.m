function [keep, info] = part0_land_filter_rev1(app, header, row, label, lat, lon, opts)
%PART0_LAND_FILTER_REV1 Which grid points a row's land_rule keeps.
%   [keep, info] = PART0_LAND_FILTER_REV1(app, header, row, label, lat, lon)
%   reads two optional cell_sim_data columns and returns keep, true for each
%   point that stays. keep is [] when land_rule is blank: every point stays, as
%   in every run before the column existed.
%
%     land_rule        terrain  drops the sea, by the terrain tiles that Part 1
%                               uses (part0_on_the_sea_rev1): no source has data
%                               there, or the elevation is exactly 0 m
%                      us_land  also drops land outside the United States
%                               (part0_us_boundary_rev1). Its line follows the
%                               shoreline, so open bays and the Great Lakes go too
%     land_min_elev_m  also drops points at this elevation (m) or lower. Blank:
%                      no such limit. It needs a land_rule
%   See part0_ue_grid_rev1 for what the terrain rule can't see: bays that USGS
%   stores under 0 m stay, and so do lakes and rivers.
%
%   info has rule, min_elev_m, n_sea, n_outside_us, and n_low, each point
%   counted once, in that order.
%
%   Name-value options
%     elevation_fn   @(lat, lon) returning [elevation_m, info], for tests. By
%                    default, itm_terrain_elevation_rev1, as Part 1 reads it
%     boundary_file  the US boundary, for tests
%
%   Errors: p2p:Part0Land (a value that isn't one of these, or no point left).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    header (1, :) string
    row (1, :) cell
    label (1, 1) string
    lat (:, 1) double = zeros(0, 1)
    lon (:, 1) double = zeros(0, 1)
    opts.elevation_fn function_handle {mustBeScalarOrEmpty} = function_handle.empty
    opts.boundary_file (1, 1) string = ""
end
keep = [];
info = struct(rule="", min_elev_m=NaN, n_sea=0, n_outside_us=0, n_low=0);
rule = cell_option_rev1(app, header, row, "land_rule");
low = cell_option_rev1(app, header, row, "land_min_elev_m");
if isempty(rule)
    if ~isempty(low)
        error("p2p:Part0Land", "%s: land_min_elev_m does nothing without a land_rule.", label);
    end
    return
elseif ~(isequal(rule, "terrain") || isequal(rule, "us_land"))
    error("p2p:Part0Land", "%s: land_rule must be terrain, us_land, or blank.", label);
end
info.rule = rule;
if ~isempty(low)
    if ~(isnumeric(low) && isscalar(low) && isreal(low) && isfinite(low))
        error("p2p:Part0Land", "%s: land_min_elev_m must be one number.", label);
    end
    info.min_elev_m = double(low);
end
if isempty(lat)                                    % the whole area is inside 1 km: nothing to drop
    keep = true(0, 1);
    return
end
if isempty(opts.elevation_fn)
    opts.elevation_fn = @itm_terrain_elevation_rev1;
end
[z, tile] = feval(opts.elevation_fn, lat, lon);
z = z(:);
sea = part0_on_the_sea_rev1(app, lat, lon, @(~, ~) deal(z, tile));    % the same rule, from one read of the tiles
keep = ~sea;
info.n_sea = nnz(sea);
if rule == "us_land" && any(keep)
    in_us = part0_us_boundary_rev1(opts.boundary_file);
    keep(keep) = in_us(lat(keep), lon(keep));
    info.n_outside_us = numel(keep) - info.n_sea - nnz(keep);
end
if ~isempty(low)
    drop = keep & z <= low;
    info.n_low = nnz(drop);
    keep = keep & ~drop;
end
if ~any(keep)
    error("p2p:Part0Land", "%s: no grid point is left. %d are in the sea, %d are outside the United States, and %d are at or below land_min_elev_m. Check the coordinates.", ...
        label, info.n_sea, info.n_outside_us, info.n_low);
end
end
