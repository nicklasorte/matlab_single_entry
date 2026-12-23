function T = ras_places_rev1(rev_folder)
%RAS_PLACES_REV1 Allowed power of one tower at each place in the workbook.
%   T = RAS_PLACES_REV1(rev_folder) computes ITM path loss from a tower at
%   each row of the Places sheet to the row's site (the antenna with the
%   least loss), with part 1's settings, and returns one row per place and
%   time percentage: data_label1, place_name, latitude, longitude,
%   distance_km, reliability, pathloss_dB, and the allowed EIRP and ERP for
%   each protection level (ras_allowed_columns_rev1). Places of a site that
%   isn't in this run are left out. Places can be farther than
%   max_radius_km. Clutter is added when the run uses it.
%
%   This is one exact spot: moving a tower a few hundred meters in rough
%   terrain can change the allowed power by tens of dB.
%
%   Errors: ras:Places (a place within 1 km of an antenna, below ITM's range).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folder (1, 1) string {mustBeFolder}
end
[labels, ~, ~, ~, in] = ras_rev_info_rev1(rev_folder);
pl = in.Places(ismember(in.Places.data_label1, labels), :);
r = in.Run;
parts = cell(numel(labels), 1);
for k = 1:numel(labels)
    p = pl(pl.data_label1 == labels(k), :);
    if height(p) == 0
        continue
    end
    rx = load(fullfile(rev_folder, labels(k), labels(k) + "_base_protection_pts.mat")).base_protection_pts;
    bs = [p.latitude, p.longitude, repmat(r.tx_height_m, height(p), 1)];
    L = Inf(height(p), numel(r.reliability));
    d_km = Inf(height(p), 1);
    for m = 1:size(rx, 1)
        d = distance(rx(m, 1), rx(m, 2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
        if any(d < 1)
            error("ras:Places", "%s is within 1 km of %s; ITM starts at 1 km.", p.place_name(find(d < 1, 1)), labels(k));
        end
        one = itm_p2p_mechanism_rev1(bs, rx(m, 1:3), r.reliability, r.confidence, r.FreqMHz, r.Tpol, validity="warn");
        if r.tf_clutter == 1
            one = one + p2108_terrestrial_rev1(r.FreqMHz/1000, d, r.reliability);
        end
        L = min(L, one);
        d_km = min(d_km, d);
    end
    gain = in.Locations.rx_ant_gain_dbi(in.Locations.data_label1 == labels(k));
    rows = cell(numel(r.reliability), 1);
    for q = 1:numel(r.reliability)
        t = p(:, ["data_label1", "place_name", "latitude", "longitude"]);
        t.distance_km = d_km;
        t.reliability = repmat(r.reliability(q), height(p), 1);
        t.pathloss_dB = L(:, q);
        rows{q} = [t, ras_allowed_columns_rev1(in, gain, L(:, q))];
    end
    parts{k} = vertcat(rows{:});
end
T = vertcat(table(), parts{:});
end
