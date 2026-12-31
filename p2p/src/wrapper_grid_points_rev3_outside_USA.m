function grid_points = wrapper_grid_points_rev3_outside_USA(app, data_label1, sim_radius_km, grid_spacing, base_buffer, base_polygon, bs_height)
%WRAPPER_GRID_POINTS_REV3_OUTSIDE_USA Square base station grid inside the buffer, vectorized.
%   grid_points = WRAPPER_GRID_POINTS_REV3_OUTSIDE_USA(app, data_label1,
%       sim_radius_km, grid_spacing, base_buffer, base_polygon, bs_height)
%   returns [lat lon height] rows, the same points as
%   wrapper_grid_points_rev2_outside_USA (matlab_single_entry lib/ at
%   0e2928f). Its cache file in the current folder is
%   <data_label1>_grid_points_<sim_radius_km>km<grid_spacing>km_<key>.mat,
%   where key is a hash of base_buffer and bs_height (red team RT-02,
%   2026-12-21: named by label, radius, and spacing only, the cache came
%   back for a moved buffer).
%   Changes from rev2:
%     - grid_points_app_rev2 (vectorized) builds the grid;
%     - one isinterior call tests every point against the lower-48 clip
%       polygon (rev2 called it once per point, with a wait bar);
%     - loads and saves retry 10 times, then stop with p2p:GridPoints,
%       instead of retrying forever; the save is atomic (temporary file,
%       then java.nio.file.Files.move).
%   As in rev2, when no point is inside the clip polygon every point is
%   kept, and base_polygon isn't used.
%
%   Built-ins: polyshape, rmholes, intersect, convhull, isinterior. Cache
%   check: persistent_var_exist_with_corruption, as rev2.

arguments
    app
    data_label1
    sim_radius_km (1, 1) double
    grid_spacing (1, 1) double {mustBePositive}
    base_buffer (:, 2) double
    base_polygon %#ok<INUSA> kept for rev2's call signature
    bs_height (1, 1) double
end
gridpoints_filename = strcat(data_label1, '_grid_points_', num2str(sim_radius_km), 'km', num2str(grid_spacing), ...
    'km_', input_key(base_buffer, bs_height), '.mat');
% CACHE: the file name holds a hash of the buffer and the height. Part 0 deletes the files before it
% computes a site
if persistent_var_exist_with_corruption(app, gridpoints_filename) == 2   % as rev2: a corrupt cache is redone
    grid_points = load_retry(gridpoints_filename, "grid_points");
    return
end
% SOURCE: ds_poly_us_cont_50km.mat, the outline of the lower 48 states with a 50 km buffer
clip = load_retry("ds_poly_us_cont_50km.mat", "ds_poly_us_cont_50km");

circle_poly = rmholes(polyshape(base_buffer(:, 2), base_buffer(:, 1)));
polyout = rmholes(intersect(circle_poly, clip));
if polyout.NumRegions > 1
    polyout = convhull(polyout);
end
if polyout.NumRegions >= 1
    border_bound = fliplr(polyout.Vertices);
    border_bound = [border_bound; border_bound(1, :)];
else
    border_bound = base_buffer;
end

raw_grid_points = grid_points_app_rev2(app, border_bound, grid_spacing);
tf_inside = isinterior(clip, raw_grid_points(:, 2), raw_grid_points(:, 1));
raw_grid_points2 = raw_grid_points(tf_inside, :);
if isempty(raw_grid_points2)               % outside the lower 48: keep every point, as rev2
    raw_grid_points2 = raw_grid_points;
end
grid_points = [raw_grid_points2, repmat(bs_height, size(raw_grid_points2, 1), 1)];
save_atomic(gridpoints_filename, grid_points);
end

function v = load_retry(file, var)
% Load one variable, with up to 10 tries, because another server can hold the file
for k = 1:10
    try
        v = load(file, var).(var);
        return
    catch err
        if k == 10
            error("p2p:GridPoints", "Couldn't load %s from %s: %s", var, file, err.message);
        end
        pause(1)
    end
end
end

function save_atomic(file, grid_points)
% Write a temporary file and rename it, so no server reads a partial file
tmp = [char(file) '.' char(java.util.UUID.randomUUID()) '.part.mat'];
for k = 1:10
    try
        save(tmp, "grid_points");
        java.nio.file.Files.move(java.io.File(tmp).toPath(), java.io.File(char(file)).toPath(), ...
            [java.nio.file.StandardCopyOption.REPLACE_EXISTING, java.nio.file.StandardCopyOption.ATOMIC_MOVE]);
        return
    catch err
        if k == 10
            if isfile(tmp), delete(tmp); end
            error("p2p:GridPoints", "Couldn't save %s: %s", file, err.message);
        end
        pause(1)
    end
end
end

function key = input_key(varargin)
% First 12 hex digits of the SHA-256 of the inputs' bytes (red team RT-02):
% a cache file is reused only for the same inputs
md = java.security.MessageDigest.getInstance("SHA-256");
for k = 1:numel(varargin)
    v = double(varargin{k});
    md.update(typecast([size(v), v(:).'], "uint8"));
end
h = lower(string(reshape(dec2hex(typecast(md.digest(), "uint8")).', 1, [])));
key = extractBefore(h, 13);
end
