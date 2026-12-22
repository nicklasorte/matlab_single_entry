function files = ras_allowed_power_rev1(rev_folder, out_folder)
%RAS_ALLOWED_POWER_REV1 Allowed power of one tower at every grid point.
%   files = RAS_ALLOWED_POWER_REV1(rev_folder, out_folder) writes one CSV
%   per site, <data_label1>_allowed_power.csv, a row per grid point and time
%   percentage:
%     latitude, longitude, distance_km (to the nearest antenna),
%     reliability, pathloss_dB (the antenna with the least loss),
%     and for each protection level, allowed_eirp_dbm_<level> and
%     allowed_erp_w_<level>, in the bandwidth bs_bw_mhz
%   Allowed EIRP = threshold - telescope gain + path loss, with the exact
%   threshold (the zones round the required path loss up to a whole dB).
%   ERP = EIRP - 2.15 dB. Mitigation isn't included.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folder (1, 1) string {mustBeFolder}
    out_folder (1, 1) string
end
[labels, ~, sim_number, ~, in] = ras_rev_info_rev1(rev_folder);
if ~isfolder(out_folder)
    mkdir(out_folder);
end
files = strings(numel(labels), 1);
for k = 1:numel(labels)
    folder = fullfile(rev_folder, labels(k));
    bs = load(fullfile(folder, labels(k) + "_sim_array_list_bs.mat")).sim_array_list_bs;
    rx = load(fullfile(folder, labels(k) + "_base_protection_pts.mat")).base_protection_pts;
    L = Inf(size(bs, 1), numel(in.Run.reliability));
    d_km = Inf(size(bs, 1), 1);
    for p = 1:size(rx, 1)                 % each antenna has its own files
        tail = "_" + p + "_" + sim_number + "_" + labels(k) + ".mat";
        one = load(fullfile(folder, "ITM_pathloss" + tail), "pathloss").pathloss;
        if in.Run.tf_clutter == 1
            one = one + load(fullfile(folder, "P2108_clutter_loss" + tail), "clutter_loss").clutter_loss;
        end
        L = min(L, one);
        d_km = min(d_km, distance(rx(p, 1), rx(p, 2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km")));
    end
    gain = in.Locations.rx_ant_gain_dbi(in.Locations.data_label1 == labels(k));
    parts = cell(numel(in.Run.reliability), 1);
    for r = 1:numel(in.Run.reliability)
        t = table(bs(:, 1), bs(:, 2), d_km, repmat(in.Run.reliability(r), size(bs, 1), 1), L(:, r), ...
            VariableNames=["latitude", "longitude", "distance_km", "reliability", "pathloss_dB"]);
        parts{r} = [t, ras_allowed_columns_rev1(in, gain, L(:, r))];
    end
    files(k) = fullfile(out_folder, labels(k) + "_allowed_power.csv");
    writetable(vertcat(parts{:}), files(k));
end
end
