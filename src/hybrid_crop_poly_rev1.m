function local = hybrid_crop_poly_rev1(poly, lat, lon, margin_deg)
%HYBRID_CROP_POLY_REV1 Crop a polygon to the box around some points, to speed up isinterior.
%   local = HYBRID_CROP_POLY_REV1(poly, lat, lon, margin_deg)
%   returns poly intersected with the latitude/longitude box around the
%   points, widened by margin_deg (default 1) on each side. isinterior
%   gives the same answer for those points with local as with poly (the box
%   edge is margin_deg from every point), but checks far fewer vertices:
%   the CONUS clip has about 13,000.
%
%   Inputs
%     poly      polyshape (x = longitude, y = latitude)
%     lat, lon  the points that will be tested (degrees)
%
%   Built-ins: polyshape, intersect.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    poly (1, 1) polyshape
    lat double {mustBeFinite}
    lon double {mustBeFinite}
    margin_deg (1, 1) double {mustBePositive, mustBeFinite} = 1
end

if isempty(lat)
    local = poly;
    return
end
x = [min(lon(:)) - margin_deg, max(lon(:)) + margin_deg];
y = [min(lat(:)) - margin_deg, max(lat(:)) + margin_deg];
local = intersect(poly, polyshape(x([1 2 2 1]), y([1 1 2 2])));
end
