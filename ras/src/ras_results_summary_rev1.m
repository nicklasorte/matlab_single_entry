function T = ras_results_summary_rev1(rev_folder)
%RAS_RESULTS_SUMMARY_REV1 One row per site, level, EIRP case, mitigation, and time percentage.
%   T = RAS_RESULTS_SUMMARY_REV1(rev_folder) reads each site's zones file
%   from part 2 and names each row's protection level, EIRP, and mitigation:
%     data_label1, location_name, level_name, spfd_dbw_m2_hz,
%     offset_below_dB, protect_dbw_m2_hz, eirp_case, eirp_density_dbm_mhz,
%     toward_horizon_dbm_mhz, eirp_dbm, mitigation_dB, reliability, n_kept,
%     max_knn_km, max_margin_db, pop_convex, reached_radius_limit,
%     grid_spacing_km, max_radius_km
%   eirp_case is "fixed" for the workbook's EIRP (or the site's own), and
%   "average" or "peak" for imt-matlab's (ras_bs_eirp_rev1).
%   Zone population is for the convex zone only: part 2's radial outline is
%   too small wherever the radials are thinned.
%   grid_spacing_km is the spacing used, which part 0 can make finer than
%   the workbook's (p2p_site_grid_spacing_rev1).
%   n_kept counts the grid points whose tower exceeds the level.
%   reached_radius_limit is true when a kept point is within one grid step
%   of max_radius_km or past 90% of it: the zone may go farther than shown.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folder (1, 1) string {mustBeFolder}
end
[labels, names, sim_number, cases, in] = ras_rev_info_rev1(rev_folder);
parts = cell(numel(labels), 1);
keep = ["n_kept", "max_knn_km", "max_margin_db", "pop_convex"];
for k = 1:numel(labels)
    z = load(fullfile(rev_folder, labels(k), labels(k) + "_ITM_" + sim_number + "_zones.mat"), "zones").zones;
    rel = unique(z.reliability).';
    [c, r] = ndgrid(1:height(cases), 1:numel(rel));
    t = cases(c(:), ["level_name", "spfd_dbw_m2_hz", "offset_below_dB", "protect_dbw_m2_hz", ...
        "eirp_case", "eirp_density_dbm_mhz", "toward_horizon_dbm_mhz", "eirp_dbm", "mitigation_dB"]);
    own = in.Locations.bs_eirp_dbm(in.Locations.data_label1 == labels(k));
    if ~isnan(own)                              % the site's own EIRP (tower_model fixed only)
        t.eirp_dbm(:) = own;
        t{:, ["eirp_density_dbm_mhz", "toward_horizon_dbm_mhz"]} = round(own - 10*log10(in.Run.bs_bw_mhz), 6);
    end
    t.reliability = reshape(rel(r(:)), [], 1);
    [found, row] = ismember([cases.offset_dB(c(:)), t.reliability], [z.mitigation_dB, z.reliability], "rows");
    if ~all(found)
        error("ras:Results", "%s: part 2's zones don't cover every level and mitigation.", labels(k));
    end
    t = [t, z(row, keep)]; %#ok<AGROW> a table per site
    t.reached_radius_limit = z.boundary_status(row) == "insufficient";
    t.grid_spacing_km(:) = load(fullfile(rev_folder, labels(k), labels(k) + "_site_spacing.mat")).site_spacing.spacing_km;
    t.max_radius_km(:) = in.Run.max_radius_km;
    site = table(repmat(labels(k), height(t), 1), repmat(names(k), height(t), 1), VariableNames=["data_label1", "location_name"]);
    parts{k} = [site, t];
end
T = sortrows(vertcat(parts{:}), ["data_label1", "reliability", "protect_dbw_m2_hz", "eirp_case", "eirp_density_dbm_mhz", "mitigation_dB"]);
end
