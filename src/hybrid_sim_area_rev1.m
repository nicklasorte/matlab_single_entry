function [sim_poly, border_bound] = hybrid_sim_area_rev1(app, base_buffer, clip_poly)
%HYBRID_SIM_AREA_REV1 Simulation area for the grid: the buffer, clipped.
%   [sim_poly, border_bound] = HYBRID_SIM_AREA_REV1(app, base_buffer, clip_poly)
%   returns the area the base station grid must stay inside, built the way
%   wrapper_grid_points_rev2_outside_USA builds it:
%     - base_buffer intersected with clip_poly, holes removed
%     - the convex hull of that intersection when it has several regions
%     - base_buffer itself when the two don't overlap
%
%   Inputs
%     base_buffer  [lat, lon] of the buffer polygon (degrees, closed or not)
%     clip_poly    polyshape, x = longitude, y = latitude (CONUS plus 50 km)
%
%   Outputs
%     sim_poly      polyshape (x = longitude, y = latitude)
%     border_bound  [lat, lon] of sim_poly's boundary, closed (first point
%                   repeated), the form grid_points_app takes
%
%   Errors: single_entry:HybridGrid (buffer with no area).
%
%   Built-ins: polyshape, rmholes, intersect, convhull, area.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    base_buffer (:, 2) double {mustBeFinite}
    clip_poly (1, 1) polyshape
end

buffer_poly = rmholes(polyshape(base_buffer(:, 2), base_buffer(:, 1)));
if area(buffer_poly) <= 0
    error("single_entry:HybridGrid", "base_buffer has no area.");
end
overlap = rmholes(intersect(buffer_poly, clip_poly));
% BRANCH: the clip cuts the area in pieces: their convex hull. One piece: that piece. No overlap:
% the whole buffer
if overlap.NumRegions > 1
    sim_poly = convhull(overlap);
elseif overlap.NumRegions == 1
    sim_poly = overlap;
else
    sim_poly = buffer_poly;
end
border_bound = fliplr(sim_poly.Vertices);
border_bound = [border_bound; border_bound(1, :)];
end
