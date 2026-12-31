function [bound_km, info] = reach_bound_rev1(app, azi_required_pathloss, base_protection_pts, sim_inputs, n0_radius_km)
%REACH_BOUND_REV1 Simulation limit by azimuth: smooth earth, raised heights, plus a margin.
%   [bound_km, info] = REACH_BOUND_REV1(app, azi_required_pathloss,
%       base_protection_pts, sim_inputs, n0_radius_km)
%   returns, for each azimuth, the distance where part 0 stops making grid
%   points (PLAN_sim_size.md, Nick 2026-12-19). It's the first distance
%   where ITM area-mode loss on smooth earth reaches that azimuth's
%   required path loss plus bound_margin_db, with the base station at
%   bound_height_factor x tx_height_m and the receiver at
%   bound_height_factor x its antenna height. It isn't a physical bound:
%   terrain can reach farther, and part 2's insufficient-buffer check is
%   the production check.
%
%   ITM settings (the lowest loss part 1's point-to-point run could see):
%     delta_h 0; time, location, and confidence percentages all equal to the
%     lowest of reliability and confidence; FreqMHz; polarization Tpol;
%     epsilon 25, sigma 0.02 S/m, mdvar 13 (as itm_p2p_mechanism_rev1);
%     careful siting at both ends; climate at the site (ITU-R P.617); N_0 the
%     highest of the site's and of points every 10 degrees and 10 km out to
%     n0_radius_km (ITU-R P.452 map), because a higher N_0 lengthens the
%     horizon.
%
%   Inputs
%     azi_required_pathloss  columns 1 azimuth (degrees), 2 required path loss (dB)
%     base_protection_pts    rows of [lat lon height_m]; the first row is the
%                            site, the tallest antenna sets the receive height
%     sim_inputs             struct from location_sim_inputs_rev2 (FreqMHz,
%                            Tpol, reliability, confidence, tx_height_m,
%                            max_itm_dist_km, bound_margin_db,
%                            bound_height_factor)
%     n0_radius_km           radius for the N_0 samples (km)
%
%   Outputs
%     bound_km  one bound per row of azi_required_pathloss (km)
%     info      struct: heights_m, percentage, climate, N_0, dist_km,
%               loss_db, bound_margin_db, bound_height_factor
%
%   Errors: p2p:ReachBound (a requirement plus margin isn't reached by
%   max_itm_dist_km).
%
%   Built-ins: reckon, wgs84Ellipsoid, max. Library: itm_area_rev1,
%   itm_radio_climate_rev1, itm_surface_refractivity_rev1 (matlab_itm).

arguments
    app %#ok<INUSA> app keeps the shared call signature
    azi_required_pathloss (:, :) double
    base_protection_pts (:, :) double
    sim_inputs (1, 1) struct
    n0_radius_km (1, 1) double {mustBeNonnegative, mustBeFinite}
end
if size(azi_required_pathloss, 2) < 2 || size(base_protection_pts, 2) < 3
    error("p2p:ReachBound", "azi_required_pathloss needs [azimuth, loss] and base_protection_pts [lat lon height].");
end
s = sim_inputs;
% ASSUMPTION: raised antennas on smooth earth stand in for terrain that raises either end
heights_m = s.bound_height_factor * [s.tx_height_m, max(base_protection_pts(:, 3))];
percentage = min([s.reliability(:); s.confidence(:)]);
site = base_protection_pts(1, 1:2);
climate = itm_radio_climate_rev1(site(1), site(2));

% N_0: highest of the receive points and a polar sample out to n0_radius_km
n0 = itm_surface_refractivity_rev1(base_protection_pts(:, 1), base_protection_pts(:, 2));
radius_km = min(n0_radius_km, s.max_itm_dist_km);
if radius_km > 0
    [az, r] = meshgrid(0:10:350, unique([10:10:radius_km, radius_km]));
    [lat, lon] = reckon(site(1), site(2), r(:), az(:), wgs84Ellipsoid("km"));
    n0 = [n0(:); itm_surface_refractivity_rev1(lat, lon)];
end
N_0 = max(n0);

% Smooth-earth table, on the distances itm_area_dist_array_rev1 uses
dist_km = unique([0.01:0.005:0.1, 0.1:0.01:1, 1:0.1:s.max_itm_dist_km, s.max_itm_dist_km]).';
loss_db = itm_area_rev1(heights_m(1), heights_m(2), dist_km, 0, s.FreqMHz, percentage, ...
    confidence=percentage, location=percentage, climate=climate, N_0=N_0, ...
    polarization=s.Tpol, epsilon=25, sigma=0.02, mdvar=13, tx_siting=1, rx_siting=1, validity="off");
% OUTPUT: the search limit at each azimuth (km). It is an estimate, not a physical bound
bound_km = reach_bound_lookup_rev1(dist_km, loss_db, azi_required_pathloss(:, 2), s.bound_margin_db);

info = struct(heights_m=heights_m, percentage=percentage, climate=climate, N_0=N_0, ...
    dist_km=dist_km, loss_db=loss_db, bound_margin_db=s.bound_margin_db, ...
    bound_height_factor=s.bound_height_factor);
end
