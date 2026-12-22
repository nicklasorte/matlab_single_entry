function in = ras_resolve_inputs_rev1(app, in)
%RAS_RESOLVE_INPUTS_REV1 Fill in the tower and search radius the workbook leaves to the models.
%   in = RAS_RESOLVE_INPUTS_REV1(app, in) takes the struct from
%   read_ras_workbook_rev1 and returns it with
%     Towers             table, one row per EIRP case: eirp_case,
%                        eirp_density_dbm_mhz, toward_horizon_dbm_mhz,
%                        eirp_dbm. tower_model fixed has one row, "fixed".
%     Run.bs_eirp_dbm    the highest EIRP case, which sizes the run
%     Run.tx_height_m    from imt-matlab where it was blank
%     Run.max_radius_km  from ITM area mode where it was blank
%     Run.radius_from    "workbook" or "area mode"
%     BsByAzimuth        imt-matlab's mean EIRP by azimuth (empty for fixed)
%
%   Area mode radius: the smooth earth distance (itm_area_dist_array_rev1)
%   where the loss first reaches what the strictest level needs at the lowest
%   time percentage, with the run's confidence, times 1.2, up to 1900 km. The 1.2 is margin for towers on high ground, which
%   can reach past smooth earth; reached_radius_limit in the results shows
%   when it wasn't enough. The run uses the largest distance of its sites.
%   Clutter isn't counted.
%
%   Errors: ras:Radius (the search area would cross 180 degrees longitude).
%
%   Library: ras_bs_eirp_rev1, itm_area_dist_array_rev1.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    in (1, 1) struct
end
r = in.Run;
in.BsByAzimuth = table();
if r.tower_model == "imt_matlab"
    fprintf("Base station EIRP from imt-matlab (%s, %d draws); this takes a few minutes\n", r.bs_environment, r.num_mc);
    [in.Towers, in.BsByAzimuth, height_m] = ras_bs_eirp_rev1(r.bs_environment, r.eirp_density_dbm_mhz, r.bs_bw_mhz, ...
        activity_factor=r.activity_factor, num_mc=r.num_mc, seed=r.seed);
    r.bs_eirp_dbm = max(in.Towers.eirp_dbm);
    if isnan(r.tx_height_m)
        r.tx_height_m = height_m;
    end
else
    density = round(r.bs_eirp_dbm - 10*log10(r.bs_bw_mhz), 6);      % 1e-6 dB: reads back the same from a CSV file
    in.Towers = table("fixed", density, density, r.bs_eirp_dbm, ...
        VariableNames=["eirp_case", "eirp_density_dbm_mhz", "toward_horizon_dbm_mhz", "eirp_dbm"]);
end

r.radius_from = "workbook";
if isnan(r.max_radius_km)
    r.radius_from = "area mode";
    r.max_radius_km = area_mode_radius(app, in, r);
    fprintf("Search radius from ITM area mode: %g km\n", r.max_radius_km);
end
in.Run = r;
end

% ------------------------------------------------------------------------
function km = area_mode_radius(app, in, r)
limit_km = 1900;                          % ITM's range ends at 2000 km
factor = 1.2;
pol = r.Tpol;
sites = in.Locations(in.Locations.run == 1, :);
km = 2;                                   % the workbook's own minimum
for k = 1:height(sites)                   % a few sites
    antennas = in.Points(in.Points.data_label1 == sites.data_label1(k), :);
    if height(antennas) == 0
        antennas = sites(k, :);
    end
    eirp = sites.bs_eirp_dbm(k);
    if isnan(eirp)
        eirp = r.bs_eirp_dbm;
    end
    threshold = ras_threshold_rev1(min(in.Levels.protect_dbw_m2_hz), r.FreqMHz, r.bs_bw_mhz) - sites.rx_ant_gain_dbi(k);
    need = ceil(eirp - threshold) - min(r.mitigation_dB);
    t = itm_area_dist_array_rev1(app, r.reliability, r.tx_height_m, max(antennas.rx_height_m), limit_km, r.FreqMHz, ...
        confidence=r.confidence, location=50, polarization=pol);
    row = find(t(:, 2) >= need, 1);
    if isempty(row)
        site_km = limit_km;
    else
        site_km = min(limit_km, ceil(factor*t(row, 1)));
    end
    km = max(km, site_km);
end
for k = 1:height(sites)                   % every site is searched to the largest distance
    antennas = [sites(k, ["latitude", "longitude"]); ...
        in.Points(in.Points.data_label1 == sites.data_label1(k), ["latitude", "longitude"])];
    if ras_crosses_180_rev1(antennas.latitude, antennas.longitude, km)
        error("ras:Radius", "%s: area mode gives a %g km search radius, which crosses 180 degrees longitude; type a shorter max_radius_km.", ...
            sites.data_label1(k), km);
    end
end
end
