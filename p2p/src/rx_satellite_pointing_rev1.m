function [az_deg, el_deg] = rx_satellite_pointing_rev1(app, lat, lon, height_m, sat_lon_deg)
%RX_SATELLITE_POINTING_REV1 Azimuth and elevation from a dish to a geostationary satellite.
%   [az_deg, el_deg] = RX_SATELLITE_POINTING_REV1(app, lat, lon, height_m,
%       sat_lon_deg) returns the pointing, azimuth clockwise from north, for
%   a satellite over the equator at sat_lon_deg (east positive). Inputs
%   follow implicit expansion.
%
%   It uses the satellite's assigned longitude, not a TLE, so a run gives
%   the same answer on any day and needs no download. geo_sat_calc_rev1
%   (Basic_Functions) does the TLE version. A satellite that drifts 0.1
%   degree in its station-keeping box moves the pointing about 0.1 degree.
%
%   Errors: agg:Pointing (the satellite is below the horizon).
%
%   Built-ins: geodetic2aer. satelliteScenario and aer give the same answer
%   (the tests check that) but need an orbit and a start time.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    lat double {mustBeInRange(lat, -90, 90)}
    lon double {mustBeInRange(lon, -180, 180)}
    height_m double {mustBeFinite}
    sat_lon_deg double {mustBeInRange(sat_lon_deg, -180, 180)}
end
% ASSUMPTION: the satellite is over the equator, at its assigned longitude
% TODO: the source of the orbit's radius, 42164.17 km, isn't stated
geo_height_m = 42164.17e3 - 6378.137e3;     % geostationary radius less the WGS84 equatorial radius
[az_deg, el_deg] = geodetic2aer(0, sat_lon_deg, geo_height_m, lat, lon, height_m, wgs84Ellipsoid("m"));
if any(el_deg <= 0, "all")
    error("agg:Pointing", "The satellite is below the horizon (lowest elevation %.1f degrees).", min(el_deg, [], "all"));
end
end
