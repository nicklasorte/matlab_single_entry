function inside = hybrid_inside_area_rev1(sim_poly, tol_deg, lat, lon)
%HYBRID_INSIDE_AREA_REV1 Points inside the simulation area grown by a tolerance.
%   inside = HYBRID_INSIDE_AREA_REV1(sim_poly, tol_deg, lat, lon) returns
%   true for each point inside polybuffer(sim_poly, tol_deg), the same as
%   isinterior(polybuffer(sim_poly, tol_deg), lon, lat).
%
%   The buffered polygon contains sim_poly, so a point inside sim_poly is
%   inside the buffer. Only the points outside sim_poly are tested against
%   the buffer, which has more than twice the vertices. On the 2026-12-21
%   profile (two made-up sites, 5,400 points each) this took 0.23 s instead
%   of 0.59 s a site, with the same result.
%
%   Built-ins considered: isinterior on the buffer alone (the old call,
%   slower), and inpolygon on sim_poly's vertices (slower than isinterior
%   here, 0.26 s against 0.21 s).

arguments
    sim_poly (1, 1) polyshape
    tol_deg (1, 1) double {mustBeNonnegative, mustBeFinite}
    lat (:, 1) double
    lon (:, 1) double
end
if isempty(lat)
    inside = false(0, 1);              % isinterior errors on no query points
    return
end
inside = isinterior(sim_poly, lon, lat);
rest = find(~inside);
if ~isempty(rest)
    inside(rest) = isinterior(polybuffer(sim_poly, tol_deg), lon(rest), lat(rest));
end
end
