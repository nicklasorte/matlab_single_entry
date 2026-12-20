function base_buffer = base_buffer_azi_multi_rev5(app, azi_required_pathloss, data_label1, base_protection_pts)
%BASE_BUFFER_AZI_MULTI_REV5 Simulation buffer from the reach on each azimuth, vectorized.
%   base_buffer = BASE_BUFFER_AZI_MULTI_REV5(app, azi_required_pathloss,
%       data_label1, base_protection_pts)
%   returns the [lat lon] boundary of the simulation area: the point at
%   azi_required_pathloss(:,3) km on each azimuth azi_required_pathloss(:,1)
%   from each receive point (spherical, track1 in degrees), closed for one
%   receive point and the convex hull for more. Same results, cache file
%   (<data_label1>_base_buffer_<km>km.mat in the current folder), and plot
%   (Sim_Area_<data_label1>.png) as base_buffer_azi_multi_rev4
%   (matlab_single_entry lib/ at 0e2928f). Changes from rev4:
%     - one track1 call covers every receive point (rev4 looped over them),
%       in the same point order, so convhull returns the same vertices;
%     - loads and saves retry 10 times, then stop with p2p:BaseBuffer,
%       instead of retrying forever.
%
%   Built-ins: track1, km2deg, convhull, geoplot, saveas.

arguments
    app
    azi_required_pathloss (:, :) double
    data_label1
    base_protection_pts (:, :) double
end
buffer_km = ceil(max(azi_required_pathloss(:, 3)));
buffer_filename = strcat(data_label1, '_base_buffer_', num2str(buffer_km), 'km.mat');
var_exist_buffer = persistent_var_exist_with_corruption(app, buffer_filename);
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
    hull = convhull(lon, lat);
    base_buffer = [lat(hull), lon(hull)];
else
    [lat, lon] = track1(base_protection_pts(1), base_protection_pts(2), az, arc_deg, [], 'degrees', 1);
    base_buffer = [lat(:), lon(:)];
    base_buffer = [base_buffer; base_buffer(1, :)];   % close it, as rev4
end

f1 = figure;
geoplot(base_buffer(:, 1), base_buffer(:, 2), '-r', 'Linewidth', 3)
hold on;
geoplot(base_protection_pts(:, 1), base_protection_pts(:, 2), 'xb', 'LineWidth', 3)
grid on;
geobasemap streets-light
saveas(f1, char(strcat('Sim_Area_', data_label1, '.png')))
close(f1)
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
