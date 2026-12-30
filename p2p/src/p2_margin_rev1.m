function r = p2_margin_rev1(azi_table, rx_pts, bs, pathloss, prop_mode, tf_ellipsoid)
%P2_MARGIN_REV1 Margin at each sim point: required path loss minus path loss, largest over receive points.
%   r = P2_MARGIN_REV1(azi_table, rx_pts, bs, pathloss, prop_mode)
%     azi_table  part 0's _azi_required_pathloss: column 1 azimuth (deg),
%                column 2 required path loss (dB)
%     rx_pts     P by 2 or more: receive points [lat lon ...]
%     bs         N by 2 or more: sim points [lat lon ...]
%     pathloss   N by P by K (dB), K reliabilities (clutter already added)
%     prop_mode  N by P propagation mode codes
%     tf_ellipsoid  optional, false: azimuths on a sphere, as in every run
%                before 2026-12-30. True: on WGS84, as part 0 lays its lines. The
%                two differ by up to 0.12 degrees, which on a narrow beam reads
%                the gain beside the peak. p2_load_site_rev1 sets it for
%                sector_sweep and tabulated only, so older results stay
%   r.margin_pp_db  N by P by K: required path loss at the nearest azimuth
%                   from each receive point, minus path loss (part2:271, :283)
%   r.margin_db     N by K: the largest over receive points (part2:285)
%   r.point_idx     N by K: the receive point that gave it (first on a tie)
%   r.mode_code     N by K: the mode at that receive point (sub2ind; rev15
%                   indexed the wrong cells, P2-10)
%
%   Built-ins: azimuth, max (index of the first maximum), sub2ind.

arguments
    azi_table (:, :) double {mustBeNonempty}
    rx_pts (:, :) double {mustBeFinite, mustBeNonempty}
    bs (:, :) double {mustBeFinite}
    pathloss double
    prop_mode double
    tf_ellipsoid (1, 1) logical = false
end
N = size(bs, 1);
P = size(rx_pts, 1);
if size(pathloss, 1) ~= N || size(pathloss, 2) ~= P || ~isequal(size(prop_mode), [N P])
    error("p2p:Part2Inputs", "pathloss must be %d by %d by K and prop_mode %d by %d (sim points by receive points).", N, P, N, P);
end
K = size(pathloss, 3);
az = azimuth(repmat(rx_pts(:, 1).', N, 1), repmat(rx_pts(:, 2).', N, 1), ...
    repmat(bs(:, 1), 1, P), repmat(bs(:, 2), 1, P));    % N by P, every sim point from every receive point
if tf_ellipsoid
    az = azimuth(repmat(rx_pts(:, 1).', N, 1), repmat(rx_pts(:, 2).', N, 1), ...
        repmat(bs(:, 1), 1, P), repmat(bs(:, 2), 1, P), wgs84Ellipsoid("km"));
end
row = p2_nearest_azimuth_rev1(azi_table(:, 1), az);
required = reshape(azi_table(row, 2), N, P);
r.margin_pp_db = required - pathloss;                   % N by P by K
[m, ip] = max(r.margin_pp_db, [], 2);
r.margin_db = reshape(m, N, K);
r.point_idx = reshape(ip, N, K);
r.mode_code = prop_mode(sub2ind([N P], repmat((1:N).', 1, K), r.point_idx));
end
