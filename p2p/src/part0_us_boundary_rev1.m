function [in_us, sha256] = part0_us_boundary_rev1(file)
%PART0_US_BOUNDARY_REV1 A test for points inside the United States.
%   [in_us, sha256] = PART0_US_BOUNDARY_REV1() returns in_us, a function
%   handle, and the SHA-256 of the boundary file. in_us(lat, lon) is true for
%   each point inside the boundary or on it. Longitudes are -180 to 180.
%   PART0_US_BOUNDARY_REV1(file) reads another file with the same layout.
%
%   Source. The FCC's Partial Economic Areas, which cover the 50 states, DC,
%   Puerto Rico, the US Virgin Islands, Guam, the Northern Mariana Islands,
%   and American Samoa: cell_pea_census_data_2020_2023.mat in
%   census_2020_dataset (data/tiger2023), which matlab_single_entry pins and
%   its setup puts on the path. PEA 416, the Gulf of Mexico, is water and is
%   left out. us_cont.mat holds the lower 48 states only, so it isn't used.
%
%   Accuracy. The FCC file names no scale. Its line was compared with the
%   Census Bureau's 1:500,000 state file of 2023, along Canada and Mexico
%   (December 2026). On most of the border the two are the same line. The
%   difference is 0.4 km or less at 95% of the points along the
%   49th parallel, in Maine, and west of the Rio Grande, and 0.1 km at
%   most between Alaska and Yukon. It is larger on the rivers: 0.7 km at 95%
%   and 2.6 km at most on the Rio Grande, and 1.2 km and 2.0 km around the St.
%   Lawrence.
%
%   Water. The line follows the shoreline. Open water of the Great Lakes,
%   the oceans, and large bays is outside. Lakes and rivers inland, such as
%   Lake Champlain, Lake Okeechobee, and the Great Salt Lake, are inside.
%
%   Errors: agg:UeGrid (no file). Nothing is downloaded.
%
%   Library: file_sha256_rev1. Built-ins: polyshape, intersect, and
%   isinterior, on latitude and longitude. geopolyshape and inpolygon gave the
%   same answer for 51,429 points, more slowly.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    file (1, 1) string = ""
end
name = "cell_pea_census_data_2020_2023.mat";
if file == ""
    file = string(which(name));
    if file == ""
        error("agg:UeGrid", "The handset grid needs the US boundary, %s, to leave out Canada and Mexico. It is in census_2020_dataset, data/tiger2023, which setup_p2p_rev1 (matlab_single_entry) puts on the path.", name);
    end
elseif ~isfile(file)
    error("agg:UeGrid", "The handset grid needs the US boundary, to leave out Canada and Mexico. There is no file %s.", file);
end
sha256 = file_sha256_rev1(file);
pea = load(file, "cell_pea_census_data_2020").cell_pea_census_data_2020;
% SOURCE: the outlines of the Partial Economic Areas in census_2020_dataset. 416 is the Gulf of Mexico
line = pea([pea{:, 2}] ~= 416, 3);                 % [latitude longitude], NaN rows between parts
box = cell2mat(cellfun(@(x) [min(x), max(x)], line, UniformOutput=false));     % south, west, north, east
in_us = @(lat, lon) inside(line, box, lat, lon);
end

function tf = inside(line, box, lat, lon)
% isinterior holds an array of points by corners, about 10 GB for 51,000
% points on a detailed coast. So the points go in blocks of 3,000 from south
% to north, each against the part of the boundary around it. The answer is the
% same, in a tenth of the time.
tf = false(size(lat));
[~, order] = sort(lat);
for first = 1:3000:numel(order)
    block = order(first:min(first + 2999, end));
    y = lat(block);
    x = lon(block);
    around = [min(y), max(y), min(x), max(x)] + 0.01*[-1, 1, -1, 1];
    around = polyshape(around([3 4 4 3]), around([1 1 2 2]));
    for k = 1:numel(line)
        at = find(~tf(block) & y >= box(k, 1) & x >= box(k, 2) & y <= box(k, 3) & x <= box(k, 4));
        if ~isempty(at)
            area = intersect(polyshape(line{k}(:, 2), line{k}(:, 1), Simplify=false), around);
            if area.NumRegions > 0
                tf(block(at)) = isinterior(area, x(at), y(at));
            end
        end
    end
end
end
