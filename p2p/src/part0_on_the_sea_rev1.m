function [sea, no_data, below] = part0_on_the_sea_rev1(app, lat, lon, elevation_fn) %#ok<INUSD> app first, as in every function here
%PART0_ON_THE_SEA_REV1 Which points are in the sea, from the terrain tiles.
%   [sea, no_data, below] = PART0_ON_THE_SEA_REV1(app, lat, lon, elevation_fn)
%   returns three logical columns: sea (no source has data there, or the
%   elevation is exactly 0 m), no_data (the first of those), and below (kept,
%   and under 0 m). elevation_fn is @(lat, lon) returning [elevation_m,
%   info]. Leave it out, or empty, for matlab_itm's
%   itm_terrain_elevation_rev1 with the tiles in MATLAB_ITM_TERRAIN_DIR and
%   downloads off. A missing tile stops the call.
%
%   See part0_ue_grid_rev1 for what this rule can't see.
%
%   Error: agg:UeGrid. Library: itm_terrain_elevation_rev1 (matlab_itm).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA>
    lat (:, 1) double
    lon (:, 1) double
    elevation_fn function_handle {mustBeScalarOrEmpty} = function_handle.empty
end
if isempty(elevation_fn)
    folder = string(getenv("MATLAB_ITM_TERRAIN_DIR"));
    if folder == "" || ~isfolder(folder)
        error("agg:UeGrid", "The handset grid needs terrain tiles, to leave out the sea. Set terrain_folder in the runner, or the MATLAB_ITM_TERRAIN_DIR environment variable, to their folder. It is """ + folder + """.");
    end
    elevation_fn = @(a, b) itm_terrain_elevation_rev1(a, b, terrain_dir=folder, download=false);
end
try
    [z, tile] = feval(elevation_fn, lat, lon);
catch e
    if startsWith(e.identifier, "itm:terrain:")
        error("agg:UeGrid", "The handset grid needs terrain tiles, to leave out the sea, and Part 0 doesn't download them. To get them, run itm_setup_rev1(region=[%d %d %d %d]). %s", ...
            floor(min(lat)), ceil(max(lat)), floor(min(lon)), ceil(max(lon)), e.message);
    end
    rethrow(e);
end
if ~isequal(size(z), size(lat)) || any(~isfinite(z))
    error("agg:UeGrid", "The terrain has no elevation for %d handset(s), so they can't be told from the sea.", nnz(~isfinite(z)));
end
no_data = tile.source_code(:) == 0;
% ASSUMPTION: a point with no elevation data, or at exactly 0 m, is in the sea
sea = no_data | z == 0;
below = z < 0 & ~sea;
end
