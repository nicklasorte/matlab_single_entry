function spacing_km = p2p_site_grid_spacing_rev1(grid_spacing, d_max_km, opts)
%P2P_SITE_GRID_SPACING_REV1 A site's grid spacing from its area-mode distance.
%   spacing_km = P2P_SITE_GRID_SPACING_REV1(grid_spacing, d_max_km) returns
%       min(grid_spacing, max(min_spacing_km, d_max_km / steps_per_distance))
%   so a site whose zone can only be small (a short area-mode distance)
%   gets enough grid points across it, and every other site keeps the
%   run's spacing. Part 0 calls it before the grid, so no site needs a
%   second pass after path loss (PLAN_sim_size.md, 2026-12-22).
%
%   Inputs
%     grid_spacing  the run's (the row's) grid spacing, km; never exceeded
%     d_max_km      the site's largest area-mode distance over azimuths, km
%                   (the reach before sim_scale_factor)
%   Name-value options
%     steps_per_distance  grid steps across d_max_km (default 15: small
%                         sites' zones end at 0.67 to 0.79 of it, so about
%                         10 to 12 steps across the zone)
%     min_spacing_km      floor (default 0.25 km); it never makes a site
%                         coarser than grid_spacing
%
%   Errors: p2p:SiteSpacing (an input not finite and positive; d_max_km
%   may be 0).
%
%   Built-ins: min, max. DRAFT//PRE-DECISIONAL.

arguments
    grid_spacing (1, 1) double
    d_max_km (1, 1) double
    opts.steps_per_distance (1, 1) double = 15
    opts.min_spacing_km (1, 1) double = 0.25
end
if ~(isfinite(grid_spacing) && grid_spacing > 0) || ~(isfinite(d_max_km) && d_max_km >= 0) || ...
        ~(isfinite(opts.steps_per_distance) && opts.steps_per_distance > 0) || ...
        ~(isfinite(opts.min_spacing_km) && opts.min_spacing_km > 0)
    error("p2p:SiteSpacing", "grid_spacing, steps_per_distance, and min_spacing_km must be finite and positive, and d_max_km finite and 0 or more.");
end
% EQ: spacing (km) = min(grid_spacing, max(min_spacing_km, d_max_km / steps_per_distance))
spacing_km = min(grid_spacing, max(opts.min_spacing_km, d_max_km / opts.steps_per_distance));
end
