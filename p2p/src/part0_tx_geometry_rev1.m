function g = part0_tx_geometry_rev1(app, bs, pts, rx_pattern, norm_aas_zero_elevation_data)
%PART0_TX_GEOMETRY_REV1 Distance, azimuth, and the two fixed gains for every transmitter and antenna.
%   g = PART0_TX_GEOMETRY_REV1(app, bs, pts, rx_pattern,
%       norm_aas_zero_elevation_data)
%   returns a struct of N-by-P arrays, N transmitters by P antennas:
%     dist_km            distance on the WGS84 ellipsoid
%     az_site_to_tx_deg  azimuth from the antenna to the transmitter,
%                        clockwise from north, 0 to 360
%     rx_gain_dbi        receive gain toward the transmitter
%     tx_gain_db         transmitter gain toward the antenna, relative to
%                        the EIRP in column 4
%   Power at the receiver is then
%     EIRP (column 4) + tx_gain_db + rx_gain_dbi - path loss - clutter
%   Path loss and clutter are drawn at random in Part 2. These terms are
%   fixed, so Part 0 saves them.
%
%   Inputs
%     bs          sim_array_list_bs (part0_sim_array_rev1)
%     pts         antennas, one per row: latitude, longitude, (height)
%     rx_pattern  1-by-P cell. Each holds [azimuth_deg, gain_dbi] with the
%                 dish pointing already included (true azimuth). One cell
%                 is used for every antenna
%     norm_aas_zero_elevation_data  the Rev folder's tower pattern: column
%                 1 is the angle off the sector azimuth, -180 to 180, and
%                 column 1 + k is the gain of EIRP pattern k (column 6 of bs)
%
%   The azimuths and both gain lookups follow the old Part 2, so the saved
%   values equal what it computes: azimuth on a sphere (near_opt_sort_idx_man_azi_rev6
%   and off_axis_gain_bs2fed_rev1), and the nearest table row for each gain
%   (vector_pr_watts_azi_rev1 and off_axis_gain_bs2fed_rev1). Only the
%   distance differs: the old Part 2 uses a sphere (deg2km), which is up to
%   about 0.5 percent from the ellipsoid.
%
%   Errors: agg:Part0.
%
%   Built-ins: distance with wgs84Ellipsoid, azimuth, interp1 with "nearest"
%   for the table lookups (griddedInterpolant considered; interp1 is one
%   call and keeps the table's own values).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    bs (:, 9) double {mustBeFinite}
    pts (:, :) double {mustBeFinite, mustBeNonempty}
    rx_pattern (1, :) cell
    norm_aas_zero_elevation_data (:, :) double {mustBeFinite}
end
p = size(pts, 1);
n = size(bs, 1);
if isscalar(rx_pattern)
    rx_pattern = repmat(rx_pattern, 1, p);
end
if numel(rx_pattern) ~= p
    error("agg:Part0", "rx_pattern needs one pattern, or one for each of the %d antennas.", p);
end
aas = norm_aas_zero_elevation_data;
pattern_number = bs(:, 6);
if size(aas, 2) < 2 || any(pattern_number < 1 | pattern_number ~= round(pattern_number) | pattern_number > size(aas, 2) - 1)
    error("agg:Part0", "Column 6 of the transmitter list must name a gain column of norm_aas_zero_elevation_data (1 to %d).", size(aas, 2) - 1);
end
lat = repmat(pts(:, 1).', n, 1);              % N-by-P, antennas across
lon = repmat(pts(:, 2).', n, 1);
tx_lat = repmat(bs(:, 1), 1, p);
tx_lon = repmat(bs(:, 2), 1, p);
g.dist_km = distance(lat, lon, tx_lat, tx_lon, wgs84Ellipsoid("km"));
% ASSUMPTION: azimuths are on a sphere, and distances are on the WGS84 ellipsoid
g.az_site_to_tx_deg = azimuth(lat, lon, tx_lat, tx_lon);

% Receive gain: the nearest row of each antenna's pattern. Antennas whose
% patterns have the same azimuths are looked up together (Part 0's all do)
bad = find(~cellfun(@(q) isnumeric(q) && size(q, 2) == 2 && size(q, 1) >= 2 && all(isfinite(q), "all"), rx_pattern), 1);
if ~isempty(bad)
    error("agg:Part0", "Antenna %d: the pattern needs rows of [azimuth gain], all finite.", bad);
end
g.rx_gain_dbi = NaN(n, p);
todo = true(1, p);
while any(todo)
    pat_az = rx_pattern{find(todo, 1)}(:, 1);
    same = todo & cellfun(@(q) isequal(q(:, 1), pat_az), rx_pattern);
    pat = cat(3, rx_pattern{same});
    [pat_az, first] = unique(mod(pat_az, 360), "stable");
    pat_gain = reshape(pat(first, 2, :), numel(first), []);        % one column per antenna
    [pat_az, order] = sort(pat_az);
    row = interp1([pat_az(end) - 360; pat_az; pat_az(1) + 360], order([end, 1:end, 1]), ...
        mod(g.az_site_to_tx_deg(:, same), 360), "nearest");       % the circle closes: 359.97 is nearer to 0 than to 359.9
    g.rx_gain_dbi(:, same) = pat_gain(reshape(row, n, []) + (0:nnz(same) - 1)*numel(first));
    todo(same) = false;
end

% Transmitter gain: the angle between the sector azimuth and the bearing to
% the antenna, kept inside -180 to 180
az_tx_to_site = azimuth(tx_lat, tx_lon, lat, lon);
% EQ: angle off the sector azimuth (deg) = bearing to the receiver - sector azimuth (column 7),
% folded to -180 to 180
off_deg = mod(az_tx_to_site - bs(:, 7) + 180, 360) - 180;
[aas_az, order] = sort(aas(:, 1));
row = interp1(aas_az, order, off_deg, "nearest", "extrap");
row = reshape(row, n, p);
g.tx_gain_db = aas(sub2ind(size(aas), row, repmat(pattern_number + 1, 1, p)));
if any(~isfinite(g.dist_km), "all") || any(~isfinite(g.az_site_to_tx_deg), "all") || any(~isfinite(g.tx_gain_db), "all")
    error("agg:Part0", "A distance, azimuth, or gain isn't finite.");
end
end
