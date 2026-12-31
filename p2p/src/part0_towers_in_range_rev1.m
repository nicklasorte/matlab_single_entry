function [near, idx, dist_km] = part0_towers_in_range_rev1(app, towers, pts, sim_radius_km)
%PART0_TOWERS_IN_RANGE_REV1 Towers within the search radius of any antenna at a site.
%   [near, idx, dist_km] = PART0_TOWERS_IN_RANGE_REV1(app, towers, pts,
%       sim_radius_km)
%   keeps a tower when its distance to at least one antenna is
%   sim_radius_km or less. Distance is on the WGS84 ellipsoid. The towers
%   keep the order of the tower file, so the rows of every N-row file line
%   up through all parts.
%
%   Inputs
%     towers         table with latitude and longitude (read_base_stations_rev1)
%     pts            antennas, one per row: latitude, longitude, (height)
%     sim_radius_km  search radius in km
%
%   Outputs
%     near     the rows of towers in range
%     idx      their row numbers in towers (column, rising)
%     dist_km  distance from each kept tower to each antenna, N-by-P
%
%   Built-ins: distance with wgs84Ellipsoid, on tower-by-antenna matrices.
%   Only towers inside the latitude band of an antenna are measured. The
%   smallest meridian radius of WGS84 is a(1 - e^2) = 6335.4 km, at the
%   equator, so no path is shorter than that times the latitude difference
%   in radians. 6300 leaves a margin.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    towers table
    pts (:, :) double {mustBeFinite, mustBeNonempty}
    sim_radius_km (1, 1) double {mustBePositive, mustBeFinite}
end
if size(pts, 2) < 2
    error("agg:Part0", "pts needs rows of [latitude longitude].");
end
p = size(pts, 1);
in = any(6300*pi/180*abs(towers.latitude - pts(:, 1).') <= sim_radius_km, 2);
n = nnz(in);
d = distance(repmat(pts(:, 1).', n, 1), repmat(pts(:, 2).', n, 1), repmat(towers.latitude(in), 1, p), repmat(towers.longitude(in), 1, p), wgs84Ellipsoid("km"));
% OUTPUT: towers within the radius of at least one antenna (km, WGS84 ellipsoid)
close = min(d, [], 2) <= sim_radius_km;
in(in) = close;
idx = find(in);
near = towers(idx, :);
dist_km = d(close, :);
end
