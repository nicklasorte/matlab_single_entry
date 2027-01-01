function out = p4_zone_map_rev1(part4_folder, zone_id, opts)
%P4_ZONE_MAP_REV1 Map one receiver's zone over the PEAs and urban areas that it overlaps.
%   out = P4_ZONE_MAP_REV1(part4_folder, zone_id) reads what the pipeline already saved and draws
%   the zone in red, each Partial Economic Area (PEA) in its own tint, and each urban area in
%   blue, with a key that gives the share and the number of each area's people inside the zone
%   (2020 Census), and the people in the whole zone.
%     part4_folder  one of part 4's result folders, for example Rev1_part4/radial_50pct_0dB
%     zone_id       receiver (data_label1), for example "EXAMPLE1_A". "" or "most" picks the
%                   zone over the most urban areas, then the most PEAs, then the first
%   Name-value options
%     out_folder    default part4_folder
%     basemap       geobasemap name, default "streets-light". "none" works with no internet
%     census        struct with pea and ua_boundary, default the census_2020_dataset files
%     rev_folder    default the folder that part 4 recorded for the zone. Set it if the Rev
%                   folder moved
%
%   Files read: zone_area_pairs.csv, zone_areas.csv, and summary.csv from part 4, and the zone
%   and the receiver's location from the Rev folder. Which areas are on the map follows part 4's
%   ua_test, so an area can be listed with 0% of its people in the zone.
%   People are counted as in part 7: for a PEA, all of a census tract's people when its center is
%   in the zone (part 4's population_in_zone), and for an urban area, by the points of its blocks.
%
%   Returns zone_id, peas and urban_areas (the tables in the key, with the people and the share
%   of the land too), and file, a PNG named zone_map_<zone_id>.png. The map shows a real receiver's location: keep it private.
%   Errors: p2p:ZoneMap.
%
%   Built-ins: readtable, accumarray, sortrows, polyshape, triangulation, geopolyshape, geoaxes, geoplot, scircle1.
%   legend was considered for the key: it can't number the urban areas.
%
%   See also part4_clearing_lists_rev1, p7_link_maps_rev1
%
%   DRAFT//PRE-DECISIONAL.

arguments
    part4_folder (1, 1) string {mustBeFolder}
    zone_id (1, 1) string = ""
    opts.out_folder (1, 1) string = part4_folder
    opts.basemap (1, 1) string {mustBeNonzeroLengthText} = "streets-light"
    opts.census struct {mustBeScalarOrEmpty} = struct([])
    opts.rev_folder (1, 1) string = ""
end
rd = @(f) readtable(fullfile(part4_folder, f), TextType="string", Delimiter=",", VariableNamingRule="preserve");
need = ["zone_area_pairs.csv", "zone_areas.csv", "summary.csv"];
must(all(isfile(fullfile(part4_folder, need))), part4_folder + " isn't a part 4 result folder: it needs " + strjoin(need, ", ") + ".");
pairs = rd(need(1));
pairs.area_type = lower(pairs.area_type);
if ismember(zone_id, ["", "most"])
    zone_id = pick(pairs);
end
areas = rd(need(2));
row = find(areas.data_label1 == zone_id);
must(isscalar(row), zone_id + " isn't a receiver in this run.");
mine = pairs(pairs.data_label1 == zone_id, :);
must(~isempty(mine), "The zone of " + zone_id + " doesn't overlap a PEA or an urban area.");

c = opts.census;
if isempty(c)
    c = p7_boundaries_rev1(p4_load_census_rev1(), false);
end
run = rd(need(3));
rev_folder = opts.rev_folder;
if rev_folder == ""
    rev_folder = areas.source_folder(row);
end
[zone, at] = read_zone(rev_folder, zone_id, run);
mine_pea = mine(mine.area_type == "pea", :);
P = area_table(mine_pea, c.pea, mine_pea.population_in_zone, @(k) c.pea{k, 4});
mine_ua = mine(mine.area_type == "urban area", :);
[~, k] = ismember(mine_ua.area_number, cell2mat(c.ua_boundary(:, 2)));
k = k(k > 0);                                                 % area_table stops when one is missing
in_zone = arrayfun(@(k) sum(c.ua_boundary{k, 7}(isinterior(zone, c.ua_boundary{k, 6}(:, [2 1])))), k);
U = area_table(mine_ua, c.ua_boundary, in_zone, @(k) sum(c.ua_boundary{k, 7}));

if ~isfolder(opts.out_folder)
    mkdir(opts.out_folder);
end
words = sprintf("%s, reliability %g%%, mitigation %g dB", replace(run.zone_type(1), "_", " "), run.reliability(1), run.mitigation_dB(1));
out.zone_id = zone_id;
out.peas = removevars(P, "shape");
out.urban_areas = removevars(U, "shape");
out.file = fullfile(opts.out_folder, "zone_map_" + regexprep(zone_id, "[^\w-]", "_") + ".png");
draw(zone, at, P, U, zone_id, words, opts.basemap, out.file);
end

% ------------------------------------------------------------------------
function id = pick(pairs)
% The zone over the most urban areas, then the most PEAs, then the first in the file
must(~isempty(pairs), "No zone in this run overlaps a PEA or an urban area.");
[name, ~, g] = unique(pairs.data_label1, "stable");
is_ua = pairs.area_type == "urban area";
[~, order] = sortrows([accumarray(g, is_ua), accumarray(g, ~is_ua)], "descend");   % stable: ties keep the order
id = name(order(1));
end

function T = area_table(mine, cells, people, total)
% Number, name, people, shares, and shape of each area, largest share of people first
[found, at] = ismember(mine.area_number, cell2mat(cells(:, 2)));
must(all(found), "An area in part 4's results isn't in the census file.");
T = table(mine.area_number, mine.area_name, people, 100*people./arrayfun(total, at), mine.percent_of_area_in_zone, ...
    reshape(cellfun(@shape, cells(at, 3)), [], 1), ...
    VariableNames=["number", "name", "people_in_zone", "percent_of_people_in_zone", "percent_of_land_in_zone", "shape"]);
T = sortrows(T, ["percent_of_people_in_zone", "people_in_zone", "percent_of_land_in_zone"], "descend", MissingPlacement="last");   % NaN: nobody lives there
end

function p = shape(b)
% polyshape from [lat lon] rows; x is longitude
w = warning("off", "MATLAB:polyshape:repairedBySimplify");    % closed rings and shared points are expected
restore = onCleanup(@() warning(w));
p = polyshape(b(:, 2), b(:, 1));
must(area(p) > 0, "A boundary is empty.");
end

function [zone, at] = read_zone(rev_folder, id, run)
% The zone's shape and the receiver's [lat lon], from part 2's file and cell_sim_data
file = fullfile(rev_folder, "cell_sim_data.mat");
must(isfile(file), "No cell_sim_data.mat in " + rev_folder + ". If the Rev folder moved, set rev_folder.");
csd = load(file, "cell_sim_data").cell_sim_data;
header = string(csd(1, :));
row = 1 + find(string(csd(2:end, header == "data_label1")) == id);
must(isscalar(row), id + " isn't in cell_sim_data once.");
at = [csd{row, header == "latitude"}, csd{row, header == "longitude"}];
[~, name] = fileparts(strip(rev_folder, "right", filesep));
file = fullfile(rev_folder, id, id + "_ITM_" + extractAfter(name, "Rev") + "_zones.mat");
must(isfile(file), "No zones file for " + id + ".");
z = load(file, "zones").zones;
k = find(abs(z.reliability - run.reliability(1)) < 1e-9 & abs(z.mitigation_dB - run.mitigation_dB(1)) < 1e-9);
must(isscalar(k), "The zones file doesn't have part 4's reliability and mitigation once.");
p = z.(run.zone_type(1)){k};
if z.n_kept(k) == 0 || isempty(p)                             % as s5_read_rev_zones_rev2: a 1 km circle
    [lat, lon] = scircle1(at(1), at(2), 1000, [], wgs84Ellipsoid("m"), "degrees", 360);
    p = [lat, lon];
end
zone = shape(p);
end

% ------------------------------------------------------------------------
function draw(zone, at, P, U, id, words, basemap, file)
ink = [22 51 83]/255;
red = [199 13 20]/255;
blue = [86 116 196]/255;
tints = [242 204 89; 115 184 128; 176 148 206; 240 158 110; 120 196 204; 214 140 170; 170 170 120]/255;
face = "Times New Roman";
f = figure(Visible="off", Color="w", Position=[50 50 1800 1120]);
theme(f, "light")                                             % the reader's MATLAB can be in dark mode
close_it = onCleanup(@() close(f(isvalid(f))));
gx = geoaxes(f, Position=[0.05 0.07 0.52 0.82], FontName="Times New Roman", FontSize=13);
hold(gx, "on")
geobasemap(gx, basemap)
win = window(zone, U.shape);
color = @(k) tints(mod(k - 1, height(tints)) + 1, :);
for k = 1:height(P)
    geoplot(gx, geo(P.shape(k)), FaceColor=color(k), FaceAlpha=0.25, EdgeColor=0.5*color(k), LineWidth=3);
end
for k = 1:height(U)
    geoplot(gx, geo(U.shape(k)), FaceColor=blue, FaceAlpha=0.6, EdgeColor=ink, LineWidth=1);
end
geoplot(gx, geo(zone), FaceColor=red, FaceAlpha=0.25, EdgeColor=red, LineWidth=3);
geoplot(gx, at(1), at(2), "^", MarkerSize=15, MarkerFaceColor=red, MarkerEdgeColor="w", LineWidth=1.5);
[x, y] = boundingbox(win);
geolimits(gx, y, x)

% Labels. Each goes at the first of its spots that is clear of the labels already there
w = diff(x);
h = diff(y);
used = [at(2), at(1), 0.03*w, 0.03*h];                        % center and half size; the receiver comes first
urban = union([polyshape(); U.shape]);
for k = 1:height(P)
    seen = intersect(P.shape(k), win);
    if area(seen) == 0
        continue                                              % outside the window
    end
    label = short(P.name(k)) + " PEA";
    half = [0.0075*w*strlength(label), 0.02*h];
    clear_part = subtract(subtract(seen, zone), urban);
    [spot, used] = place([inside(clear_part, half); inside(seen, half)], half, used, x, y);
    text(gx, spot(2), spot(1), label, FontName=face, FontSize=18, FontWeight="bold", Color=0.45*color(k), ...
        HorizontalAlignment="center", BackgroundColor="w", Margin=2, Interpreter="none");
end
for k = 1:height(U)
    seen = intersect(U.shape(k), win);
    if area(seen) == 0
        continue
    end
    half = [0.014*w, 0.016*h];
    [bx, by] = boundingbox(seen);
    beside = zeros(0, 2);
    for away = [1 3]                                          % next to the area, then one label farther out
        ex = [bx(1) - away*half(1), mean(bx), bx(2) + away*half(1)];
        ey = [by(1) - away*half(2), mean(by), by(2) + away*half(2)];
        beside = [beside; ex([2 2 1 3 1 3 1 3]).', ey([3 1 2 2 3 3 1 1]).']; %#ok<AGROW>  16 rows at most
    end
    spots = [inside(seen, half); beside];
    if diff(bx) < 3*half(1) || diff(by) < 3*half(2)
        spots = [beside; inside(seen, half)];                 % a label on a small area hides it
    end
    [spot, used] = place(spots, half, used, x, y);
    text(gx, spot(2), spot(1), string(k), FontName=face, FontSize=14, FontWeight="bold", Color=ink, ...
        HorizontalAlignment="center", BackgroundColor="w", EdgeColor=ink, Margin=2);
end

areas = @(n, word) n + " " + word + repmat('s', 1, n ~= 1);
title_text = "One P2P zone overlaps " + areas(height(P), "PEA") + " and " + areas(height(U), "urban area");
annotation(f, "textbox", [0.02 0.90 0.96 0.09], String=["DRAFT//PRE-DECISIONAL"; title_text], FontName=face, FontSize=20, ...
    FontWeight="bold", Color=ink, EdgeColor="none", HorizontalAlignment="center", Interpreter="none");
key(f, P, U, id, words, color, red, blue, ink, face)
exportgraphics(f, file, Resolution=110)
end

function key(f, P, U, id, words, color, red, blue, ink, face)
% The list beside the map. Its rows shrink to fit, and past 60 the rest is a count
most = 60;
n = min(height(U), most);
m = min(height(P), 15);
ax = axes(f, Position=[0.59 0.07 0.40 0.82], XLim=[0 1], YLim=[0 1], Visible="off");
step = min(0.045, 0.97/(m + n + 10));
size_pt = max(8, 16*step/0.045);
y = 0.98;
put = @(x, y, s, weight, c) text(ax, x, y, s, FontName=face, FontSize=size_pt, FontWeight=weight, Color=c, VerticalAlignment="top", Interpreter="none");
right = @(y, a, b, weight) text(ax, [0.77 1], [y y], [a, b], FontName=face, FontSize=size_pt, FontWeight=weight, Color=ink, ...
    HorizontalAlignment="right", VerticalAlignment="top", Interpreter="none");
swatch = @(y, c, edge) rectangle(ax, Position=[0, y - 0.7*step, 0.07, 0.62*step], FaceColor=c, EdgeColor=edge, LineWidth=1.5);
pale = @(c, a) 1 - a*(1 - c);                                 % the tint as it looks on white
swatch(y, pale(red, 0.25), red);
put(0.10, y, "P2P zone of " + id, "bold", red);
y = y - step;
put(0.10, y, words, "normal", ink);
y = y - 1.6*step;
put(0, y, "PEAs", "bold", ink);
right(y, "Share of people", "People in zone", "bold");
y = y - step;
for k = 1:m
    swatch(y, pale(color(k), 0.4), 0.5*color(k));
    put(0.10, y, short(P.name(k)), "normal", ink);
    right(y, share(P.percent_of_people_in_zone(k)), with_commas(P.people_in_zone(k)), "normal");
    y = y - step;
end
if m < height(P)
    put(0.10, y, (height(P) - m) + " more", "normal", ink);
    y = y - step;
end
put(0.10, y, "Whole zone", "bold", ink);                      % every census tract is in one PEA
right(y, "", with_commas(sum(P.people_in_zone)), "bold");
y = y - step;
if n == 0
    return
end
y = y - 0.6*step;
swatch(y, pale(blue, 0.6), ink);
put(0.10, y, "Urban areas", "bold", ink);
right(y, "Share of people", "People in zone", "bold");
y = y - 1.2*step;
for k = 1:n
    put(0.01, y, string(k), "bold", ink);
    put(0.10, y, short(U.name(k)), "normal", ink);
    right(y, share(U.percent_of_people_in_zone(k)), with_commas(U.people_in_zone(k)), "normal");
    y = y - step;
end
if n < height(U)
    put(0.10, y, (height(U) - n) + " more", "normal", ink);
end
end

function v = window(zone, urban)
% The map window: the zone and its urban areas, but at most half a zone past the zone's edge
[x, y] = boundingbox(zone);
room = 0.5*[diff(x), diff(y)];
far = [x(1) - room(1), x(2) + room(1), y(1) - room(2), y(2) + room(2)];
if ~isempty(urban)
    [ux, uy] = boundingbox(union([zone; urban]));
    far = [max(far(1), ux(1)), min(far(2), ux(2)), max(far(3), uy(1)), min(far(4), uy(2))];
else
    far = [x, y];
end
pad = 0.12*[far(2) - far(1), far(4) - far(3)];
far = far + [-pad(1), pad(1), -pad(2), pad(2)];
v = polyshape(far([1 2 2 1]), far([3 3 4 4]));
end

function p = inside(s, half)
% Points inside the shape, roomiest first: centers of its largest inner circles, x and y scaled
% by the label's size. None when the shape is empty
p = zeros(0, 2);
if area(s) == 0
    return
end
[q, r] = incenter(triangulation(scale(s, 1./half)));
[~, k] = maxk(r, 12);
p = q(k, :) .* half;
end

function [spot, used] = place(spots, half, used, x, y)
% The first spot whose label is in the window and off the others, or the first spot of all
ok = all(abs(spots - [mean(x), mean(y)]) + half <= [diff(x), diff(y)]/2, 2);
for k = 1:height(used)
    ok = ok & any(abs(spots - used(k, 1:2)) >= half + used(k, 3:4), 2);
end
k = find([ok; true], 1);
k(k > height(spots)) = 1;
spot = spots(k, :);
used(end + 1, :) = [spot, half];
end

function s = share(p)
s = compose("%.0f%%", p);
if isnan(p)
    s = "no people";
elseif p > 0 && p < 1
    s = "under 1%";
elseif p > 99 && p < 99.95                                    % closer than that is rounding
    s = "over 99%";
end
end

function s = with_commas(n)
% A whole number with commas, as text
s = string(regexprep(sprintf("%.0f", n), "(\d)(?=(\d{3})+$)", "$1,"));
end

function s = short(name)
% The name without the state, with single hyphens
s = replace(regexprep(name, ",[^,]*$", ""), "--", "-");
end

function g = geo(p)
% geopolyshape from a polyshape in longitude and latitude
[x, y] = boundary(p);
g = geopolyshape(y.', x.');
end

function must(ok, msg)
% Stop with the message when ok is false
if ~ok
    error("p2p:ZoneMap", "%s", msg);
end
end
