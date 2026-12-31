function base_buffer = base_buffer_azi_multi_rev5(app, azi_required_pathloss, data_label1, base_protection_pts, tf_plot)
%BASE_BUFFER_AZI_MULTI_REV5 Simulation buffer from the reach on each azimuth, vectorized.
%   base_buffer = BASE_BUFFER_AZI_MULTI_REV5(app, azi_required_pathloss,
%       data_label1, base_protection_pts, tf_plot)
%   returns the [lat lon] boundary of the simulation area: the point at
%   azi_required_pathloss(:,3) km on each azimuth azi_required_pathloss(:,1)
%   from each receive point (spherical, track1 in degrees), closed for one
%   receive point and the convex hull for more. Same results and plot
%   (Sim_Area_<data_label1>.png, saved only when tf_plot is true; default
%   false, Nick 2026-12-21) as base_buffer_azi_multi_rev4
%   (matlab_single_entry lib/ at 0e2928f). Fixes from the 2026-12-21 red
%   team review:
%     - RT-02: the cache file in the current folder is
%       <data_label1>_base_buffer_<km>km_<key>.mat, where key is a hash of
%       azi_required_pathloss and base_protection_pts, so a moved receive
%       point or a new reach builds a new buffer (rev4 and the first rev5
%       reused the old one, named by label and reach only);
%     - RT-05: longitudes are taken relative to the first receive point
%       (lon0 + wrapTo180(lon - lon0)) before the convex hull, so a buffer
%       across the antimeridian stays a small polygon; its longitudes can
%       run past 180 or below -180 there (part0_grid_points_rev2 handles it).
%   Changes from rev4:
%     - one track1 call covers every receive point (rev4 looped over them),
%       in the same point order, so convhull returns the same vertices;
%     - loads and saves retry 10 times, then stop with p2p:BaseBuffer,
%       instead of retrying forever.
%
%   Built-ins: track1, km2deg, convhull, wrapTo180, geoplot, saveas;
%   java.security.MessageDigest for the cache key.

arguments
    app
    azi_required_pathloss (:, :) double {mustBeNonempty}
    data_label1
    base_protection_pts (:, :) double {mustBeNonempty}
    tf_plot (1, 1) logical = false
end
buffer_km = ceil(max(azi_required_pathloss(:, 3)));
buffer_filename = strcat(data_label1, '_base_buffer_', num2str(buffer_km), 'km_', ...
    input_key(azi_required_pathloss, base_protection_pts(:, 1:2)), '.mat');
var_exist_buffer = persistent_var_exist_with_corruption(app, buffer_filename);
% CACHE: the file name holds a hash of the azimuth table and the receive points, so another input
% makes another file. Part 0 deletes the files before it computes a site
if var_exist_buffer == 2
    base_buffer = retry_io(@() load(buffer_filename, 'base_buffer').base_buffer, "load " + buffer_filename);
    return
end

az = azi_required_pathloss(:, 1);
arc_deg = km2deg(azi_required_pathloss(:, 3));
num_pp_pts = size(base_protection_pts, 1);
if num_pp_pts > 1
    % rev4 order: receive point varies fastest (reshape of a points-by-azimuths array)
    num_az = numel(az);
    lat0 = repmat(base_protection_pts(:, 1), num_az, 1);
    lon0 = repmat(base_protection_pts(:, 2), num_az, 1);
    az_all = kron(az, ones(num_pp_pts, 1));
    arc_all = kron(arc_deg, ones(num_pp_pts, 1));
    [lat, lon] = track1(lat0, lon0, az_all, arc_all, [], 'degrees', 1);
    lat = lat(:); lon = lon(:);
    lon = unwrap_lon(lon, base_protection_pts(1, 2));   % RT-05: continuous across 180
    % ASSUMPTION: with several receive points, the simulation area is the convex hull of the reach of
    % all of them
    hull = convhull(lon, lat);
    base_buffer = [lat(hull), lon(hull)];
else
    [lat, lon] = track1(base_protection_pts(1), base_protection_pts(2), az, arc_deg, [], 'degrees', 1);
    lon = unwrap_lon(lon, base_protection_pts(1, 2));   % RT-05: continuous across 180
    base_buffer = [lat(:), lon(:)];
    base_buffer = [base_buffer; base_buffer(1, :)];   % close it, as rev4
end

if tf_plot
    f1 = figure;
    geoplot(base_buffer(:, 1), base_buffer(:, 2), '-r', 'Linewidth', 3)
    hold on;
    geoplot(base_protection_pts(:, 1), base_protection_pts(:, 2), 'xb', 'LineWidth', 3)
    grid on;
    geobasemap streets-light
    saveas(f1, char(strcat('Sim_Area_', data_label1, '.png')))
    close(f1)
end
retry_io(@() save_buffer(buffer_filename, base_buffer), "save " + buffer_filename);
end

function out = retry_io(fcn, what)
% Bounded retry for a load or save another server may be touching
for k = 1:10
    try
        if nargout > 0
            out = fcn();
        else
            fcn();
        end
        return
    catch err
        if k == 10
            error("p2p:BaseBuffer", "Couldn't %s: %s", what, err.message);
        end
        pause(1)
    end
end
end

function save_buffer(file, base_buffer)   % saved by name
save(file, 'base_buffer')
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

function lon = unwrap_lon(lon, lon0)
% Longitudes relative to lon0 when they straddle the antimeridian; else
% untouched, so every other site's buffer is bit for bit the same as before
d = lon - lon0;
if any(abs(d) > 180)
    lon = lon0 + wrapTo180(d);
end
end
