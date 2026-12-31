function t = p5_link_check_rev1(app, workbook, opts)
%P5_LINK_CHECK_REV1 Does the workbook's data for each receiver fit its own link?
%   t = P5_LINK_CHECK_REV1(app, workbook) checks each receive site against the
%   link it belongs to. The link is in use, so its path should be nearly
%   clear. It needs the workbook and terrain only, not a finished run.
%
%   Name-value options
%     labels       data_label1 values to check (default: every link end)
%     sheet        workbook sheet ("Revised Table for FCC")
%     freq_mhz     7125, as the pipeline uses for path loss
%     blocked_db   20: excess loss that gets the shift test
%     loss_fn      loss_dB = f(far, receiver), each N by 3 [lat lon height_m]
%                  (default: matlab_itm, 50% reliability, as part 1)
%     ground_fn    height_m = f(lat, lon) (default: matlab_itm's terrain)
%
%   Output: one row per receive site
%     data_label1, link_km
%     link_status             "tested", "under 1 km" (ITM's lower limit), "no antenna
%                             height", or "failed" (no terrain, or a loss that
%                             isn't finite; a warning gives the count and the
%                             first reason)
%     link_excess_db          loss over free space from the far end, at the
%                             far antenna's height
%     link_excess_shifted_db  for a link over blocked_db: the smallest excess
%                             when either end moves 30 or 100 m in eight
%                             directions, or both ends go up 10 m. A link that
%                             clears may sit beside terrain that a 30 m grid
%                             can't place. Otherwise the same as link_excess_db
%     ground_diff_m           workbook ground height minus terrain
%     azimuth_diff_deg        workbook azimuth minus the azimuth to the far
%                             end, -180 to 180 (NaN with no AZI column)
%     length_diff_km          workbook length minus the distance (NaN with no
%                             LENGTH column)
%   The loss is the same in both directions, so both ends of a blocked link
%   show the same excess; that isn't a second confirmation.
%
%   One link that fails doesn't stop the others. Error: p2p:Part5Inputs (a
%   label that isn't in the workbook). Warning: p2p:LinkCheckFailed.
%
%   Built-ins: distance, reckon (wgs84Ellipsoid), ismember, wrapTo180. fspl
%   needs a toolbox the runner doesn't ask for, so free space is written out.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    workbook (1, 1) string {mustBeFile}
    opts.labels (:, 1) string = strings(0, 1)
    opts.sheet (1, 1) string = "Revised Table for FCC"
    opts.freq_mhz (1, 1) double {mustBePositive} = 7125
    opts.blocked_db (1, 1) double = 20
    opts.loss_fn (1, 1) function_handle = @(far, rx) itm_loss(far, rx, 7125)
    opts.ground_fn (1, 1) function_handle = @(la, lo) itm_terrain_elevation_rev1(la, lo)
end
if opts.freq_mhz ~= 7125 && startsWith(func2str(opts.loss_fn), "@(far,rx)itm_loss")
    opts.loss_fn = @(far, rx) itm_loss(far, rx, opts.freq_mhz);
end
links = read_p2p_links_rev1(app, workbook, sheet=opts.sheet);
E = [link_end(links, "A", "B"); link_end(links, "B", "A")];
if ~isempty(opts.labels)
    [found, row] = ismember(opts.labels, E.data_label1);
    if ~all(found)
        error("p2p:Part5Inputs", "%d of %d receivers aren't in the workbook.", nnz(~found), numel(found));
    end
    E = E(row, :);
end
ell = wgs84Ellipsoid("km");
[link_km, az] = distance(E.lat, E.lon, E.far_lat, E.far_lon, ell);

% Loss on each link from the far end
n = height(E);
ok = link_km >= 1 & isfinite(E.ht) & isfinite(E.far_ht);
link_status = repmat("tested", n, 1);
link_status(link_km < 1) = "under 1 km";
link_status(link_km >= 1 & ~ok) = "no antenna height";
rx = [E.lat, E.lon, E.ht];
far = [E.far_lat, E.far_lon, E.far_ht];
link_excess_db = NaN(n, 1);
link_excess_db(ok) = excess(opts, far(ok, :), rx(ok, :));
link_status(ok & isnan(link_excess_db)) = "failed";

% Blocked links: the smallest excess after a small shift
link_excess_shifted_db = link_excess_db;
b = find(link_excess_db > opts.blocked_db);
if ~isempty(b)
    % ASSUMPTION: small shifts stand in for errors in the coordinates. Each end moves 30 and 100 m in 8
    % directions
    [move_az, move_km] = meshgrid(0:45:315, [0.03 0.1]);
    moves = numel(move_az);
    k = repelem(b, moves, 1);                                 % a column, also for one blocked link
    [la, lo] = reckon(rx(k, 1), rx(k, 2), repmat(move_km(:), numel(b), 1), repmat(move_az(:), numel(b), 1), ell);
    [fla, flo] = reckon(far(k, 1), far(k, 2), repmat(move_km(:), numel(b), 1), repmat(move_az(:), numel(b), 1), ell);
    tx_all = [far(k, :); [fla, flo, far(k, 3)]; far(b, :) + [0 0 10]];
    rx_all = [[la, lo, rx(k, 3)]; rx(k, :); rx(b, :) + [0 0 10]];
    x = excess(opts, tx_all, rx_all);
    x(isnan(x)) = Inf;                                        % a shift with no result doesn't clear the link
    best = accumarray([k; k; b], x, [n 1], @min, Inf);
    link_excess_shifted_db(b) = min(link_excess_db(b), best(b));
end

ground = one_by_one(@(i) opts.ground_fn(E.lat(i), E.lon(i)), n, "ground heights");
t = table(E.data_label1, link_km, link_status, link_excess_db, link_excess_shifted_db, ...
    E.ground_m - ground, wrapTo180(E.azimuth - az), E.length_km - link_km, ...
    VariableNames=["data_label1", "link_km", "link_status", "link_excess_db", "link_excess_shifted_db", ...
    "ground_diff_m", "azimuth_diff_deg", "length_diff_km"]);
end

function x = excess(opts, far, rx)
% Loss over free space (dB), NaN where a link fails
d = distance(far(:, 1), far(:, 2), rx(:, 1), rx(:, 2), wgs84Ellipsoid("km"));
L = one_by_one(@(i) opts.loss_fn(far(i, :), rx(i, :)), numel(d), "links");
% EQ: excess loss (dB) = path loss - (20*log10(km) + 20*log10(MHz) + 32.4478)
x = L - (20*log10(d) + 20*log10(opts.freq_mhz) + 32.4478);   % ITU-R P.525, km and MHz
end

function v = one_by_one(fcn, n, what)
% All rows in one call; if that fails, row by row, so one bad row costs only itself
v = NaN(n, 1);
if n == 0
    return
end
why = "";
try
    v = reshape(feval(fcn, (1:n).'), n, 1);
catch
    for i = 1:n                                               % only after a failure
        try
            v(i) = feval(fcn, i);
        catch err
            if why == ""
                why = string(err.identifier);                 % the message can hold a location
            end
        end
    end
end
v(~isfinite(v)) = NaN;
if any(isnan(v))
    warning("p2p:LinkCheckFailed", "The link check has no value for %d of %d %s. %s", nnz(isnan(v)), n, what, why);
end
end

function L = itm_loss(far, rx, f_mhz)
% As part 1: 50% reliability and confidence, vertical, climate from both ends
L = itm_pathloss_rev1(far, rx, f_mhz, 50, confidence=50, polarization=1, climate_rule="endpoints", validity="warn");
end

function e = link_end(links, s, o)
% One end of every link, with the antenna at the other end
g = @(name) optional_number(links, name);
e = table(string(links.("Study LINK ID")) + "_" + s, links.(s + "_LAT_WGS84"), links.(s + "_LON_WGS84"), ...
    links.(s + "_ANT_HT"), links.(o + "_LAT_WGS84"), links.(o + "_LON_WGS84"), links.(o + "_ANT_HT"), ...
    links.(s + "_SITE_GND_HT"), g(s + "_AZI"), g("LENGTH"), VariableNames= ...
    ["data_label1", "lat", "lon", "ht", "far_lat", "far_lon", "far_ht", "ground_m", "azimuth", "length_km"]);
end

function v = optional_number(links, name)
% A numeric column of the links table, or NaN when it has none
v = NaN(height(links), 1);
if ismember(name, string(links.Properties.VariableNames))
    v = links.(name);
    if ~isnumeric(v)
        v = str2double(string(v));                            % one text cell makes the column text
    end
end
end
