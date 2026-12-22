function tf = ras_crosses_180_rev1(latitude, longitude, radius_km)
%RAS_CROSSES_180_REV1 Whether a search circle reaches 180 degrees longitude.
%   tf = RAS_CROSSES_180_REV1(latitude, longitude, radius_km) is true when
%   the circle around any of the antennas crosses 180 degrees longitude or
%   covers a pole. The zones can't handle that.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    latitude (:, 1) double {mustBeFinite}
    longitude (:, 1) double {mustBeFinite}
    radius_km (1, 1) double {mustBePositive}
end
r = km2deg(radius_km);
half = asind(min(1, sind(r) ./ cosd(latitude)));    % widest longitude of the circle
tf = any(abs(longitude) + half >= 180 | abs(latitude) + r >= 90);
end
