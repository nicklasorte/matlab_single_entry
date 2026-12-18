function [square, use_clip] = hybrid_square_points_rev1(app, border_bound, grid_spacing, clip_poly, dedup_deg)
%HYBRID_SQUARE_POINTS_REV1 The square grid inside the simulation area.
%   [square, use_clip] = HYBRID_SQUARE_POINTS_REV1(app, border_bound,
%       grid_spacing, clip_poly, dedup_deg)
%   returns the square grid that wrapper_grid_points_rev2_outside_USA lays
%   (without its file cache): the points of grid_points_app (lib, here the
%   vectorized hybrid_square_lattice_rev1) at grid_spacing inside
%   border_bound, then only the points inside clip_poly. When no point is
%   inside clip_poly, it keeps them all, as the wrapper does, and use_clip
%   is false. Unlike the wrapper, a repeated point (latitude and longitude
%   both within dedup_deg; the edge points repeat their first point) is
%   kept once, so it isn't run through ITM twice.
%
%   Inputs
%     border_bound  [lat, lon], closed, from hybrid_sim_area_rev1
%     grid_spacing  km
%     clip_poly     polyshape (x = longitude, y = latitude)
%     dedup_deg     optional, 1e-5 (about 1 m)
%
%   Outputs
%     square    [lat, lon] of the grid points
%     use_clip  true when the clip was applied
%
%   Built-ins: isinterior (vectorized; the wrapper calls it one point at a
%   time, with the same result). Steps: hybrid_square_lattice_rev1,
%   hybrid_crop_poly_rev1, hybrid_merge_points_rev1 (repeats).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    border_bound (:, 2) double {mustBeFinite}
    grid_spacing (1, 1) double {mustBePositive, mustBeFinite}
    clip_poly (1, 1) polyshape
    dedup_deg (1, 1) double {mustBePositive, mustBeFinite} = 1e-5
end

raw = hybrid_square_lattice_rev1(border_bound, grid_spacing);
in_clip = isinterior(hybrid_crop_poly_rev1(clip_poly, raw(:, 1), raw(:, 2)), raw(:, 2), raw(:, 1));
use_clip = any(in_clip);
if use_clip
    square = raw(in_clip, 1:2);
else
    square = raw(:, 1:2);
end
% The edge points repeat the first point; keep the first copy, in order
% (hybrid_merge_points_rev1 does the repeat rule)
if ~isempty(square)
    square = hybrid_merge_points_rev1(zeros(0, 2), square, 0, dedup_deg);
    square = square(:, 1:2);
end
end
