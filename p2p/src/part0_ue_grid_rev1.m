function [t, info] = part0_ue_grid_rev1(app, pts, ue_grid_km, radius_km, ue_height_m, opts)
%PART0_UE_GRID_REV1 An even grid of handsets around a site, with none on the sea or outside the United States.
%   [t, info] = PART0_UE_GRID_REV1(app, pts, ue_grid_km, radius_km,
%       ue_height_m)
%   returns one row per handset, with the columns of read_base_stations_rev1:
%   latitude, longitude, height_m, azimuth_deg (0), id, and area_code (1,
%   urban, so clutter applies).
%
%   Inputs
%     pts          the site's antennas, one per row: latitude, longitude,
%                  (height)
%     ue_grid_km   distance between neighbors, east-west and north-south
%     radius_km    a handset stays when it is this far or less from any
%                  antenna, on the WGS84 ellipsoid, as for towers
%     ue_height_m  height above ground of every handset
%
%   Name-value options
%     drop          true (default). false keeps the sea and other countries,
%                   and reads no terrain and no boundary, to count handsets
%                   before a run
%     elevation_fn  @(lat, lon) returning [elevation_m, info], for tests.
%                   By default, matlab_itm's itm_terrain_elevation_rev1 with
%                   the tiles in MATLAB_ITM_TERRAIN_DIR and downloads off
%     boundary_file   the US boundary, for part0_us_boundary_rev1. By
%                   default, the file on the path
%
%   The grid. Whole multiples of ue_grid_km on a Lambert azimuthal
%   equal-area plane centered on the first antenna, so one handset is at that
%   antenna, and each handset stands for ue_grid_km squared. No flat grid is
%   exact on a round earth. Measured spacing is within 0.01% at 128 km from
%   the first antenna, 0.03% at 256 km, 0.09% at 512 km, and 0.34% at 1,024
%   km: a little short along the circle and a little long outward.
%
%   The ID. A handset's row in the full grid, before any is dropped, from
%   west to east and south to north in each column. Its random draws follow
%   it, so another coast or border doesn't move the other handsets' draws. Another
%   radius, spacing, or site moves them all. Part 2 takes IDs up to
%   1,000,000, and a larger grid stops here.
%
%   The sea. As in ras_land_filter_rev1 (matlab_single_entry), a point is
%   in the sea when no source has data there (source code 0) or its
%   elevation is exactly 0 m. What that rule can't see, from the tiles in
%   December 2026:
%     - Land at exactly 0 m counts as sea. Nothing in the tiles tells the two
%       apart
%     - Bays and tidal rivers that USGS stores a little under 0 m stay as
%       land. info.n_below_zero counts every kept point under 0 m, dry land
%       included
%     - Lakes and rivers with an elevation stay
%   A tile that isn't in the folder stops the call. It never counts as sea,
%   and nothing is downloaded. That holds for tiles in Canada and Mexico too.
%
%   Outside the United States. Of the points that aren't in the sea, those
%   outside the boundary of part0_us_boundary_rev1 are dropped (
%   2026-12-29). See its help for the source and accuracy. The boundary stops
%   at the shoreline, so this also drops the open water of the Great Lakes,
%   which has an elevation, and a third to a half of the bay and tidal river
%   points that the sea rule can't see (at two sites on the mid-Atlantic
%   coast). The rest of those, and lakes and rivers inside the boundary, stay.
%   Against the Census Bureau's 1:500,000 state file, within 128 km of a site
%   on the mid-Atlantic coast, 2.7% of the kept handsets are on water, and 1%
%   of the land has none. Its zone was the same with Census land only.
%
%   info: n_full (handsets before any is dropped), n_sea (dropped as sea),
%   n_no_data (of n_sea, those with no data), n_outside_us (dropped as
%   outside the boundary, and not in n_sea), n_below_zero,
%   us_boundary_sha256, and sha256, a hash of the kept rows of t and the
%   boundary file. Part 0 saves them, and computes the site again when sha256
%   changes. With drop false, the counts of what was dropped are NaN.
%
%   Errors: agg:UeGrid (over 1,000,000 handsets, a spacing of more than
%   half the radius, which leaves too few handsets to add up, no terrain folder, a tile
%   or the boundary file that isn't there, or no handset left).
%
%   Library: part0_towers_in_range_rev1, part0_us_boundary_rev1, and
%   part0_on_the_sea_rev1. Built-ins: projcrs and projinv (Mapping Toolbox). Azimuthal
%   equidistant was considered: 0.11% off at 512 km. enu2geodetic: a flat
%   plane that touches the earth, 0.3% off there.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    pts (:, :) double {mustBeFinite, mustBeNonempty}
    ue_grid_km (1, 1) double {mustBePositive, mustBeFinite}
    radius_km (1, 1) double {mustBePositive, mustBeFinite}
    ue_height_m (1, 1) double {mustBePositive, mustBeFinite}
    opts.drop (1, 1) logical = true
    opts.elevation_fn function_handle {mustBeScalarOrEmpty} = function_handle.empty
    opts.boundary_file (1, 1) string = ""
end
most = 1e6;                                        % mc_draw_uniform_rev1 draws by ID, up to this one
if ue_grid_km > radius_km/2                        % a sanity limit: about 12 handsets
    error("agg:UeGrid", "ue_grid_km is %g and ue_sim_radius_km is %g. The spacing can be half the radius at most, or too few handsets are left to add up.", ...
        ue_grid_km, radius_km);
end
about = pi*(radius_km/ue_grid_km)^2;               % one circle
if about > 1.05*most                               % the count differs from the area by far less than 5%
    too_many(about);
end
wkt = sprintf(['PROJCS["site",GEOGCS["WGS 84",DATUM["WGS_1984",SPHEROID["WGS 84",6378137,298.257223563]],' ...
    'PRIMEM["Greenwich",0],UNIT["degree",0.0174532925199433]],PROJECTION["Lambert_Azimuthal_Equal_Area"],' ...
    'PARAMETER["latitude_of_center",%.17g],PARAMETER["longitude_of_center",%.17g],' ...
    'PARAMETER["false_easting",0],PARAMETER["false_northing",0],UNIT["metre",1]]'], pts(1, 1), pts(1, 2));
plane = projcrs(wkt);

% The circles, on the plane. A distance from its center is never more than on
% the ground, so the square holds every point in range
away_km = distance(pts(1, 1), pts(1, 2), pts(:, 1), pts(:, 2), wgs84Ellipsoid("km"));
steps = ceil((radius_km + max(away_km))/ue_grid_km);
[x, y] = meshgrid((-steps:steps)*ue_grid_km);
[px, py] = projfwd(plane, pts(:, 1), pts(:, 2));
near = false(size(x));
loose = 1 + ((radius_km + max(away_km))/6300)^2/4;     % twice what the plane stretches a distance out there
for k = 1:height(pts)                              % drops the corners. The exact test is below
    near = near | hypot(x - px(k)/1000, y - py(k)/1000) <= loose*radius_km;
end
x = x(near);
y = y(near);
[lat, lon] = projinv(plane, 1000*x, 1000*y);
center = x == 0 & y == 0;
lat(center) = pts(1, 1);                           % without the last digits of projinv
lon(center) = pts(1, 2);
t = table(lat, mod(lon + 180, 360) - 180, VariableNames=["latitude", "longitude"]);
t = part0_towers_in_range_rev1(app, t, pts, radius_km);
n = height(t);
if n > most
    too_many(n);
end
t.height_m = repmat(ue_height_m, n, 1);
t.azimuth_deg = zeros(n, 1);
t.id = (1:n).';
t.area_code = ones(n, 1);

info = struct(n_full=n, n_sea=NaN, n_no_data=NaN, n_outside_us=NaN, n_below_zero=NaN, us_boundary_sha256="", sha256="");
if opts.drop
    [in_us, info.us_boundary_sha256] = part0_us_boundary_rev1(opts.boundary_file);
    [sea, no_data, below] = part0_on_the_sea_rev1(app, t.latitude, t.longitude, opts.elevation_fn);
    keep = ~sea;
    keep(keep) = in_us(t.latitude(keep), t.longitude(keep));
    info.n_sea = nnz(sea);
    info.n_no_data = nnz(no_data);
    info.n_outside_us = n - info.n_sea - nnz(keep);
    info.n_below_zero = nnz(below & keep);
    if ~any(keep)
        error("agg:UeGrid", "No handset is left: %d are in the sea and %d outside the United States. Check the site's coordinates.", info.n_sea, info.n_outside_us);
    end
    t = t(keep, :);
end
md = java.security.MessageDigest.getInstance("SHA-256");
md.update([typecast(reshape(t{:, :}, 1, []), "uint8"), unicode2native(char(info.us_boundary_sha256), "UTF-8")]);
info.sha256 = string(lower(reshape(dec2hex(typecast(md.digest(), "uint8"), 2).', 1, [])));

    function too_many(count)
        % Stop with the count and the two settings that lower it
        error("agg:UeGrid", "The grid has about %.3g million handsets, and Part 2 takes 1,000,000 at most. Use a larger ue_grid_km (it is %g) or a smaller ue_sim_radius_km (%g).", ...
            count/1e6, ue_grid_km, radius_km);
    end
end
