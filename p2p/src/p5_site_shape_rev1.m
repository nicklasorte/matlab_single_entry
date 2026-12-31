function m = p5_site_shape_rev1(rx, bs, margin_db, azi_table, boresight_deg)
%P5_SITE_SHAPE_REV1 One receiver's zone, turned so its main beam points north.
%   m = P5_SITE_SHAPE_REV1(rx, bs, margin_db, azi_table, boresight_deg)
%     rx             [lat lon ...] of the receiver
%     bs             N by 2 or more: sim points [lat lon ...]
%     margin_db      N by 1: margin minus mitigation (dB); 0 or more exceeds
%     azi_table      part 0's azimuth table (column 1 azimuth, column 3 reach, km)
%     boresight_deg  the antenna's azimuth (gs_azimuth)
%   Returns a struct:
%     by_deg_km      1 by 360: farthest exceeding point at 0, 1, ..., 359
%                    degrees clockwise from the main beam (km); 0 where the
%                    points don't exceed, NaN where there are no points
%                    Part 0 thins its lines near the receiver
%                    (hybrid_thin_radials_rev1): outside the main beam, one
%                    line in 72, 24, 8, ... degrees starts close in, and most
%                    start at 57 grid steps. So a 0 means no simulated point
%                    exceeds, not that nothing does.
%     by_step_km     1 by 36: the largest in 10-degree windows centered 0, 10,
%                    ..., 350 degrees from the main beam (5 below to 4 above)
%     front_km       the largest within 3 degrees of the main beam
%     back_km        the largest within 3 degrees of straight behind, the same
%                    width. A wider window finds longer distances by itself
%                    (red team ZV-01, 2026-12-23), so don't compare
%                    back_wide_km with front_km.
%     front_first_km, back_first_km  the nearest simulated point in the same
%                    windows. When back_km is 0, the zone behind ends somewhere
%                    under back_first_km (about 15 km at 1 km spacing; red team
%                    M1, 2026-12-23: 35 of 50 such receivers did exceed there).
%     back_wide_km   the largest from 140 to 220 degrees
%     state          one value per grid cell: 1 exceeds, 0 doesn't, NaN not
%                    simulated. A cell takes the nearest sim point within 6 km.
%                    A cell past the reach on its azimuth is 0: part 0 stops
%                    where nothing farther is expected to exceed.
%     area_km2       cells that exceed, times 16 km2
%   g = P5_SITE_SHAPE_REV1() returns the grid: x (km, right of the main beam),
%   y (km, along the main beam), n (cells on a side), and cell_km. Cells are
%   4 km wide, centered on multiples of 4, out to 400 km.
%
%   Errors: p2p:Part5Inputs.
%
%   Built-ins: distance (wgs84Ellipsoid), accumarray, knnsearch. mapping
%   functions that rotate (rotatem) work on a sphere, so the turn is a
%   subtraction of azimuths.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rx {mustBeNumeric, mustHoldLatLon(rx)} = zeros(0, 2)         % degrees
    bs {mustBeNumeric, mustHoldLatLon(bs)} = zeros(0, 2)         % degrees
    margin_db {mustBeNumericOrLogical} = []                      % dB
    azi_table {mustBeNumeric} = []
    boresight_deg {mustBeNumeric} = []                           % degrees
end
persistent g
if isempty(g)
    [x, y] = meshgrid(-400:4:400);
    g = struct(x=x(:), y=y(:), n=size(x, 1), cell_km=4);
end
if nargin == 0
    m = g;
    return
end
max_gap_km = 1.5 * g.cell_km;
margin_db = double(margin_db(:));
if numel(margin_db) ~= size(bs, 1) || any(isnan(margin_db)) || ~isfinite(boresight_deg)
    error("p2p:Part5Inputs", "Each of the %d sim points needs a margin that isn't NaN (%d given), and the boresight must be finite.", ...
        size(bs, 1), numel(margin_db));
end
% EQ: a grid point exceeds the threshold when its margin (dB) is 0 or more
exceeds = margin_db >= 0;
[d, az] = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
off = mod(az - boresight_deg, 360);

m.by_deg_km = accumarray(mod(round(off), 360) + 1, d .* exceeds, [360 1], @max, NaN).';
m.by_step_km = max(reshape(circshift(m.by_deg_km, 5), 10, 36), [], 1);
m.front_km = window_max(m.by_deg_km, 0, 3);
m.back_km = window_max(m.by_deg_km, 180, 3);
first = accumarray(mod(round(off), 360) + 1, d, [360 1], @min, NaN).';
m.front_first_km = -window_max(-first, 0, 3);
m.back_first_km = -window_max(-first, 180, 3);
m.back_wide_km = window_max(m.by_deg_km, 180, 40);

cell_d = hypot(g.x, g.y);
cell_az = mod(atan2d(g.x, g.y) + boresight_deg, 360);
m.state = NaN(numel(g.x), 1);
if ~isempty(d)
    [k, gap] = knnsearch([d.*sind(off), d.*cosd(off)], [g.x, g.y]);
    near = gap <= max_gap_km;
    m.state(near) = exceeds(k(near));
end
% ASSUMPTION: past the search reach, nothing exceeds
m.state(cell_d > p2_nearest_reach_rev1(azi_table, cell_az)) = 0;
% OUTPUT: exceeding area (square km), a count of 4 km cells
m.area_km2 = nnz(m.state == 1) * g.cell_km^2;
end

function v = window_max(by_deg, center, half)
% max leaves out NaN (azimuths with no points) and gives NaN when all are
v = max(by_deg(mod(center + (-half:half), 360) + 1));
end

function mustHoldLatLon(p)
if ~isempty(p) && (size(p, 2) < 2 || any(~isfinite(p(:, 1:2)), "all") || any(abs(p(:, 1)) > 90))
    error("p2p:Part5Inputs", "Expected rows of [lat lon] in degrees, latitude first.");
end
end
