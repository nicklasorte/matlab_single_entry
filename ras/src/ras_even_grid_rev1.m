function n_dropped = ras_even_grid_rev1(app, rev_folder, labels)
%RAS_EVEN_GRID_REV1 Drop part 0's extra points along the antenna boresight.
%   n_dropped = RAS_EVEN_GRID_REV1(app, rev_folder, labels) thins each
%   one-antenna site's grid to the same spacing in every direction and
%   saves <label>_sim_array_list_bs.mat. Run it between parts 0 and 1.
%   Running it again changes nothing.
%
%   Part 0 keeps every point within 3 degrees of the boresight, for the
%   narrow main beam of a point-to-point dish. A radio telescope is
%   modeled with the same gain all the way around, so the stripe would
%   only add weight to one direction (north) in medians and shares. This
%   applies part 0's own thinning rule (hybrid_thin_radials_rev1) with no
%   boresight sector. Array sites use a square grid and are left alone.
%
%   Errors: ras:EvenGrid (no point left).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string {mustBeFolder}
    labels (:, 1) string
end
csd = load(fullfile(rev_folder, "cell_sim_data.mat")).cell_sim_data;
az_col = matches(string(csd(1, :)), "gs_azimuth");
n_dropped = zeros(numel(labels), 1);
for k = 1:numel(labels)
    folder = fullfile(rev_folder, labels(k));
    rx = load(fullfile(folder, labels(k) + "_base_protection_pts.mat")).base_protection_pts;
    if size(rx, 1) > 1
        continue
    end
    file = fullfile(folder, labels(k) + "_sim_array_list_bs.mat");
    sim_array_list_bs = load(file, "sim_array_list_bs").sim_array_list_bs;
    spacing = load(fullfile(folder, labels(k) + "_site_spacing.mat")).site_spacing.spacing_km;
    boresight = csd{find(string(csd(:, 1)) == labels(k), 1), az_col};
    [d, az] = distance(rx(1), rx(2), sim_array_list_bs(:, 1), sim_array_list_bs(:, 2), wgs84Ellipsoid("km"));
    % Whole degrees from the boresight, and whole steps along the radial:
    % the saved coordinates carry rounding that the thinning rule would see
    az = boresight + round(mod(az - boresight, 360));
    d = round(d / spacing, 6) * spacing;
    keep = hybrid_thin_radials_rev1(az, d, boresight, 1, spacing, 0);
    if ~any(keep)
        error("ras:EvenGrid", "%s: no grid point left.", labels(k));
    end
    n_dropped(k) = nnz(~keep);
    if n_dropped(k) > 0
        sim_array_list_bs = sim_array_list_bs(keep, :);
        sim_array_list_bs(:, 5) = 1:size(sim_array_list_bs, 1);
        ras_save_grid_rev1(file, sim_array_list_bs);
    end
    p2p_trace_rev1(app, labels(k) + ": " + n_dropped(k) + " extra boresight points dropped, " + nnz(keep) + " left");
end
end
