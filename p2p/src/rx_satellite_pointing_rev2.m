function [az_deg, el_deg] = rx_satellite_pointing_rev2(app, lat, lon, height_m, sat_lon_deg, method)
%RX_SATELLITE_POINTING_REV2 Azimuth and elevation from dishes to a geostationary satellite.
%   [az_deg, el_deg] = RX_SATELLITE_POINTING_REV2(app, lat, lon, height_m,
%       sat_lon_deg) returns the pointing of each dish, azimuth clockwise
%       from north, for a satellite over the equator at sat_lon_deg (one
%       value, east positive). lat, lon, and height_m have one value per dish.
%   [...] = RX_SATELLITE_POINTING_REV2(..., method) picks the calculation:
%     geometry            (default) geodetic2aer, Mapping Toolbox. The same
%                         numbers as rev1
%     satellite_toolbox   satelliteScenario and aer, Satellite Communications
%                         Toolbox
%   Both put the satellite at its assigned longitude, so they agree within
%   0.01 degree (the tests check that), and a run gives the same answer on
%   any day. Neither one reads a TLE. A satellite that drifts 0.1 degree in
%   its station-keeping box moves the pointing about 0.1 degree.
%
%   Errors: agg:Pointing (the satellite is below the horizon, or the
%   toolbox isn't there).
%
%   Built-ins: geodetic2aer; or geodetic2ecef, satelliteScenario, satellite,
%   groundStation, and aer.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    lat (:, 1) double {mustBeInRange(lat, -90, 90)}
    lon (:, 1) double {mustBeInRange(lon, -180, 180)}
    height_m (:, 1) double {mustBeFinite}
    sat_lon_deg (1, 1) double {mustBeInRange(sat_lon_deg, -180, 180)}
    method (1, 1) string {mustBeMember(method, ["geometry", "satellite_toolbox"])} = "geometry"
end
if method == "geometry"
    [az_deg, el_deg] = rx_satellite_pointing_rev1(app, lat, lon, height_m, sat_lon_deg);
    return
end
if isempty(which("satelliteScenario"))
    error("agg:Pointing", "pointing_method satellite_toolbox needs Satellite Communications Toolbox. Use geometry.");
end
geo_height_m = 42164.17e3 - 6378.137e3;     % geostationary radius less the WGS84 equatorial radius, as rev1
[x, y, z] = geodetic2ecef(wgs84Ellipsoid("m"), 0, sat_lon_deg, geo_height_m);
t0 = datetime(2026, 1, 1, TimeZone="UTC");  % any time: the satellite is fixed over the ground
span = [t0; t0 + minutes(1)];
sc = satelliteScenario(span(1), span(2), 60);
sat = satellite(sc, timetable(span, repmat([x, y, z], 2, 1)), CoordinateFrame="ecef");
gs = groundStation(sc, lat, lon, Altitude=height_m);
[az_deg, el_deg] = aer(gs, sat, t0);
az_deg = az_deg(:);
el_deg = el_deg(:);
if any(el_deg <= 0)
    error("agg:Pointing", "The satellite is below the horizon (lowest elevation %.1f degrees).", min(el_deg));
end
end
