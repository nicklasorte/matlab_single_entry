function probes = p2p_probe_points_rev1(app, wider_keyhole, base_protection_pts, opts)
%P2P_PROBE_POINTS_REV1 A sparse ring of probe points past part 0's reach.
%   probes = P2P_PROBE_POINTS_REV1(app, wider_keyhole, base_protection_pts)
%   returns base station points just outside the simulation area, so part 1
%   computes their path loss and part 2's boundary check
%   (p2_boundary_check_rev1, its probe option) can see a zone that
%   continues past the search. Red team RT-07 (2026-12-21): on a real site
%   searched to a smaller reach, the zone lay 80 to 131 km out with nothing
%   exceeding inside the 65 km reach, so no test of the points inside could
%   see it; probes every 5 degrees at 1.1, 1.25, and 1.5 times the reach
%   would have.
%
%   For each receive point, on azimuths 0:opts.step_deg:360 (plus the
%   boresight opts.anchor_deg and 1 and 2 degrees either side, when given),
%   probes sit at opts.factors times that azimuth's reach, read as the grid
%   reads it (hybrid_radial_reach_rev1: the nearest wider_keyhole row, ties
%   to the larger reach; computed by p2_nearest_reach_rev1), placed on
%   WGS84 (reckon) as the grid is. Probes
%   are left out where the reach is 0, past opts.max_dist_km (ITM's
%   limit), and outside the US + 50 km clip when the receive point is
%   inside it (the grid clips there; sites outside the lower 48 aren't
%   clipped, as the grid's rule leaves them).
%
%   Inputs
%     wider_keyhole        part 0's table: column 1 azimuth (degrees),
%                          column 3 reach (km)
%     base_protection_pts  P by 2 or more: receive points [lat lon ...]
%   Options
%     factors      [1.1 1.25 1.5], times the reach
%     step_deg     5
%     anchor_deg   [] (no boresight extras); one receive point's boresight
%     max_dist_km  Inf
%     tx_height_m  25, the third column
%     clip_poly    [] loads ds_poly_us_cont_50km; "none" for no clip
%
%   Output: probes, M by 3 [lat lon tx_height_m], receive point by receive
%   point, azimuth by azimuth, inner factor first.
%
%   Built-ins: reckon and wgs84Ellipsoid (one call for every receive
%   point), isinterior (on hybrid_crop_poly_rev1's crop, as the grid tests
%   the clip; one call), uniquetol, repelem, repmat, kron. The reach comes
%   from p2_nearest_reach_rev1 (the grid's rule).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    wider_keyhole (:, :) double
    base_protection_pts (:, :) double {mustBeNonempty}
    opts.factors (1, :) double {mustBePositive, mustBeFinite} = [1.1 1.25 1.5]
    opts.step_deg (1, 1) double {mustBePositive, mustBeFinite} = 5
    opts.anchor_deg double {mustBeScalarOrEmpty} = []
    opts.max_dist_km (1, 1) double {mustBePositive} = Inf
    opts.tx_height_m (1, 1) double {mustBeFinite} = 25
    opts.clip_poly = []
end
az = (0:opts.step_deg:360 - opts.step_deg).';
if ~isempty(opts.anchor_deg) && isfinite(opts.anchor_deg)
    az = [az; mod(opts.anchor_deg + (-2:2).', 360)];
end
az = uniquetol(mod(az, 360), 1e-9, DataScale=1);
reach = p2_nearest_reach_rev1(wider_keyhole, az);
use = reach > 0;
az = az(use);
reach = reach(use);
dist = kron(opts.factors(:), reach);             % inner factor first, all azimuths
azr = repmat(az, numel(opts.factors), 1);
near = dist <= opts.max_dist_km;
dist = dist(near);
azr = azr(near);

clip = opts.clip_poly;
if isempty(clip)
    clip = load("ds_poly_us_cont_50km.mat", "ds_poly_us_cont_50km").ds_poly_us_cont_50km;
end
% Every receive point's ring in one reckon call, receive point by receive point
P = size(base_protection_pts, 1);
M = numel(dist);
owner = repelem((1:P).', M, 1);
[lat, lon] = reckon(base_protection_pts(owner, 1), base_protection_pts(owner, 2), ...
    repmat(dist, P, 1), repmat(azr, P, 1), wgs84Ellipsoid("km"));
if ~(isstring(clip) && clip == "none") && M > 0
    % The grid's rule: clip where the receive point is inside the clip polygon
    rx_in = isinterior(hybrid_crop_poly_rev1(clip, base_protection_pts(:, 1), base_protection_pts(:, 2)), ...
        base_protection_pts(:, 2), base_protection_pts(:, 1));
    test = rx_in(owner);
    keep = true(numel(lat), 1);
    if any(test)
        keep(test) = isinterior(hybrid_crop_poly_rev1(clip, lat(test), lon(test)), lon(test), lat(test));
    end
    lat = lat(keep);
    lon = lon(keep);
end
probes = [lat, lon, repmat(opts.tx_height_m, numel(lat), 1)];
end
