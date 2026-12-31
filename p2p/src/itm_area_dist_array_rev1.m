function array_dist_pl = itm_area_dist_array_rev1(app, reliability, tx_height_m, rx_height_m, max_itm_dist_km, FreqMHz, opts)
%ITM_AREA_DIST_ARRAY_REV1 ITM area-mode loss versus distance, with matlab_itm.
%   array_dist_pl = ITM_AREA_DIST_ARRAY_REV1(app, reliability, tx_height_m,
%       rx_height_m, max_itm_dist_km, FreqMHz)
%   returns the table part 0 of the Generic_Bugsplat wrapper uses to size
%   the grid: column 1 distance (km), column 2 basic transmission loss (dB),
%   from ITM v1.4 area mode in matlab_itm (itm_area_rev1). It takes the
%   inputs of itm_area_dist_array_sea_rev2 (SEADLib) and, with the default
%   options, the same ITM settings, so the two tables can be compared
%   directly:
%     distances      0.01:0.005:0.1, 0.1:0.01:1, 1:0.1:max_itm_dist_km (km)
%     mdvar          2 (mobile)
%     delta_h_m      0 (smooth earth)
%     tx_siting      1 (careful), rx_siting 0 (random)
%     epsilon 15, sigma 0.005 S/m, N_0 301 N-units
%     climate        7 (maritime temperate over sea)
%     polarization   1 (vertical)
%     time, location, and confidence percentages all equal to
%     min(reliability), as SEADLib's call sets them
%   ITM's validity checks are off, as in SEADLib: distances under 1 km are
%   outside ITM's range and are only there to start the table.
%
%   Name-value options (to change the area-mode assumptions): delta_h_m,
%   climate, tx_siting, rx_siting, epsilon, sigma, N_0, polarization, mdvar,
%   and confidence and location (percentages; NaN, the default, takes
%   min(reliability)).
%
%   Errors: p2p:AreaTable (a loss is not finite). matlab_itm raises its own
%   itm: errors for inputs outside ITM's hard limits.
%
%   Library: itm_area_rev1 (matlab_itm, through matlab_single_entry ext/).

arguments
    app %#ok<INUSA> app keeps the shared call signature
    reliability double {mustBeNonempty}
    tx_height_m (1, 1) double {mustBePositive}
    rx_height_m (1, 1) double {mustBePositive}
    max_itm_dist_km (1, 1) double {mustBeGreaterThan(max_itm_dist_km, 1)}
    FreqMHz (1, 1) double {mustBePositive}
    opts.delta_h_m (1, 1) double = 0   % Terrain irregularity (m), 0 for smooth earth
    opts.climate (1, 1) double = 7   % 7 is maritime temperate over sea
    opts.tx_siting (1, 1) double = 1   % 1 is careful siting
    opts.rx_siting (1, 1) double = 0   % 0 is random siting
    opts.epsilon (1, 1) double = 15   % Relative permittivity of the ground
    opts.sigma (1, 1) double = 0.005   % Ground conductivity (S/m)
    opts.N_0 (1, 1) double = 301   % Surface refractivity (N-units)
    opts.polarization (1, 1) double = 1
    opts.mdvar (1, 1) double = 2   % ITM mode of variability, 2 is mobile
    opts.confidence (1, 1) double = NaN
    opts.location (1, 1) double = NaN
end

d_km = unique([0.01:0.005:0.1, 0.1:0.01:1, 1:0.1:max_itm_dist_km]).';
p = min(reliability);
if isnan(opts.confidence)
    opts.confidence = p;
end
if isnan(opts.location)
    opts.location = p;
end
% ASSUMPTION: smooth earth and one climate for every site. The table only sizes the grid, and Part 1
% calculates the path loss that sets a zone
loss = itm_area_rev1(tx_height_m, rx_height_m, d_km, opts.delta_h_m, FreqMHz, p, ...
    confidence=opts.confidence, location=opts.location, climate=opts.climate, tx_siting=opts.tx_siting, ...
    rx_siting=opts.rx_siting, epsilon=opts.epsilon, sigma=opts.sigma, N_0=opts.N_0, ...
    polarization=opts.polarization, mdvar=opts.mdvar, validity="off");
if any(~isfinite(loss))
    error("p2p:AreaTable", "Area-mode loss is not finite at %g km.", d_km(find(~isfinite(loss), 1)));
end
% OUTPUT: distance (km) and basic transmission loss (dB) at the lowest reliability of the run
array_dist_pl = [d_km, loss(:)];
end
