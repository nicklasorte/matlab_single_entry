function out = p7_link_maps_rev1(o, c, zones, links, folder, opts)
%P7_LINK_MAPS_REV1 Two maps of one link's zone: the PEAs it overlaps, and the urban areas.
%   out = P7_LINK_MAPS_REV1(o, c, zones, links, folder) picks the link over the most PEAs
%   (then the most urban areas, then the most tracts, then the first in the workbook).
%     o       struct with part 7's tables links, tracts, peas, and urban_areas
%     c       census struct with ua_boundary (p7_boundaries_rev1)
%     zones   the run's zones (s5_read_rev_zones_rev2)
%     links   the links table (read_p2p_links_rev1), for the location of each end
%     folder  folder for the PNG files
%   Name-value options
%     link            study link ID to map instead ("" picks)
%     ua_test, tract_test   part 7's rules for urban areas and tracts, for the footnote and the
%                     people column: "boundary" or "center"
%
%     map_only        true leaves out the title, the table, and the footnote, for a figure in a
%                     document
%
%   Files: most_PEAs_link_map_PEAs.png and most_PEAs_link_map_urban_areas.png, or
%   <link>_map_... for a link you name. A map shows the overlap dark, the rest of each
%   overlapped area light, and the two ends of the link, with a table of the areas. Each
%   end that was in the run has its own zone, outlined in its own color: dark for
%   end A and orange for end B.
%   The maps show a real link's location: keep them private.
%
%   Which areas are listed is part 7's rule: a PEA when the zone overlaps it at all, and an
%   urban area by ua_test.
%
%   Returns link, peas, urban_areas (the tables on the maps; covered_pct is the share of
%   the area's land and water inside the zone), files, and notes (the footnotes). With no link over a PEA, link is
%   "" and nothing is drawn.
%   Errors: p2p:Part7Map.
%
%   Built-ins: polyshape, geopolyshape, geoaxes, geoplot.
%   Shares are measured on longitude and the sine of latitude, an equal-area projection.
%   p4_zone_overlap_rev1 was considered: its shares are in degrees.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    o (1, 1) struct
    c (1, 1) struct
    zones table
    links table
    folder (1, 1) string {mustBeFolder}
    opts.link (1, 1) string = ""
    opts.ua_test (1, 1) string {mustBeMember(opts.ua_test, ["boundary", "center"])} = "boundary"
    opts.tract_test (1, 1) string {mustBeMember(opts.tract_test, ["center", "boundary"])} = "center"
    opts.map_only (1, 1) logical = false
end
out = struct(link="", peas=table(), urban_areas=table(), files=strings(0, 1), notes=strings(0, 1));
counted = "People: 2020 population of the tracts whose center is in the zone.";
text_in.people = "People in zone";
if opts.tract_test == "boundary"                              % whole tracts, so more people than the zone holds
    counted = "People: 2020 population of the whole tracts that the zone overlaps, so it's more than the people in the zone.";
    text_in.people = "Tract people";
end
[k, name] = pick(o.links, opts.link);
if k == 0
    return
end
id = o.links.study_link_id(k);
[Z, each] = link_zone(zones, id);
ends = link_ends(links, id, zones);
ends.zone = each;
in_tract = has_link(o.tracts, id);

[found, at] = ismember(o.peas.pea_number(has_link(o.peas, id)), cell2mat(c.pea(:, 2)));
must(all(found), "A PEA isn't in the census cell.");
people = @(col, number) arrayfun(@(n) sum(o.tracts.population(in_tract & o.tracts.(col) == n)), number);
P = area_table(cell2mat(c.pea(at, 2)), string(c.pea(at, 1)), c.pea(at, 3), Z, @(n) people("pea_number", n));
out.peas = removevars(P, "shape");
s = o.links.peas(k);
text_in.title = sprintf("One link reaches into %d %s", s, plural(s, "PEA"));
text_in.subtitle = "Link " + id + why(opts.link, "No link in this run is over more PEAs.");
text_in.key = "PEA";
text_in.note = counted + " A PEA counts when the zone overlaps it at all.";
out.notes(1, 1) = text_in.note;
out.files(1, 1) = draw(P, Z, ends, c, text_in, opts.map_only, folder, name + "_map_PEAs");

number = o.urban_areas.urban_area_number(has_link(o.urban_areas, id));
if ~isempty(number)
    U = area_table(number, o.urban_areas.urban_area_name(has_link(o.urban_areas, id)), ua_shapes(number, c), Z, ...
        @(n) people("urban_area_number", n));
    out.urban_areas = removevars(U, "shape");
    s = numel(number);
    text_in.title = sprintf("The same link reaches %d urban %s", s, plural(s, "area"));
    text_in.subtitle = "Link " + id + ". The map labels are the first column of the table.";
    text_in.key = "Map";
    text_in.note = counted + " An urban area counts when the zone overlaps it at all.";
    if opts.ua_test == "center"
        text_in.note = counted + " An urban area counts when the zone holds the center of one of its tracts, which can be outside the urban area itself.";
    end
    out.notes(2, 1) = text_in.note;
    out.files(2, 1) = draw(U, Z, ends, c, text_in, opts.map_only, folder, name + "_map_urban_areas");
end
out.link = id;
end

% ------------------------------------------------------------------------
function [k, name] = pick(L, id)
% Row of the asked link and its file name, or of the link over the most PEAs
name = "most_PEAs_link";
if id ~= ""
    k = find(L.study_link_id == id);
    must(isscalar(k), "Link " + id + " isn't in the links table.");
    must(L.peas(k) > 0, "Link " + id + " isn't over a PEA.");
    name = regexprep(id, "[^\w-]", "_");
    return
end
[~, order] = sortrows([L.peas, L.urban_areas, L.tracts], "descend");   % stable: ties keep the workbook's order
k = order(1);
if L.peas(k) == 0
    k = 0;
end
end

function [Z, each] = link_zone(zones, id)
% Zone of the link, of either receiver, and the zone of each end (empty when it wasn't in the run)
each = repmat(polyshape, 2, 1);
label = id + ["_A"; "_B"];
for k = 1:2
    at = zones.zone_id == label(k);
    if any(at)
        each(k) = shape(zones.polygon{at});
    end
end
must(any(area(each) > 0), "Link " + id + " has no zone.");
Z = union(each);
end

function E = link_ends(links, id, zones)
% Location of ends A and B, and whether the receiver there was simulated
row = find(string(links.("Study LINK ID")) == id);
must(isscalar(row), "Link " + id + " isn't in the links workbook once.");
v = @(name) str2double(string(links.(name)(row)));
E = table([v("A_LAT_WGS84"); v("B_LAT_WGS84")], [v("A_LON_WGS84"); v("B_LON_WGS84")], ismember(id + ["_A"; "_B"], zones.zone_id), ...
    VariableNames=["lat", "lon", "receiver"]);
must(all(isfinite([E.lat; E.lon])), "Link " + id + " has no location.");
end

function k = has_link(T, id)
% True for the rows whose list names the link
k = contains("; " + T.study_link_ids + ";", "; " + id + ";");
end

function T = area_table(number, name, boundary, Z, people)
% The areas, most people in the zone first, with the share of each inside the zone
S = reshape(cellfun(@shape, boundary), [], 1);
pct = arrayfun(@(p) 100 * area(intersect(equal_area(p), equal_area(Z))) / area(equal_area(p)), S);
T = table(number, name, pct, people(number), S, VariableNames=["number", "name", "covered_pct", "people_in_zone", "shape"]);
T = sortrows(T, ["people_in_zone", "covered_pct"], "descend");
end

function p = shape(b)
% polyshape from [lat lon] rows; x is longitude
w = warning("off", "MATLAB:polyshape:repairedBySimplify");    % closed rings and shared points are expected
restore = onCleanup(@() warning(w));
p = polyshape(b(:, 2), b(:, 1));
must(area(p) > 0, "A boundary is empty.");
end

function q = equal_area(p)
% EQ: x = longitude (deg), y = (180/pi)*sin(latitude). Equal areas on a sphere are equal in this
% plane
w = warning("off", "MATLAB:polyshape:repairedBySimplify");
restore = onCleanup(@() warning(w));
q = p;
q.Vertices = [p.Vertices(:, 1), rad2deg(sind(p.Vertices(:, 2)))];
end

function b = ua_shapes(number, c)
% Boundaries of the urban areas, [lat lon] rows
[found, at] = ismember(number, cell2mat(c.ua_boundary(:, 2)));
must(all(found), "An urban area isn't in the boundary file.");
b = c.ua_boundary(at, 3);
end

% ------------------------------------------------------------------------
function file = draw(T, Z, ends, c, words, map_only, folder, name)
% Save one map: the areas, the zone, the link ends, and a table unless map_only is true
dark = [31 56 100]/255;
mid = [86 116 196]/255;
light = [200 211 236]/255;
f = figure(Visible="off", Color="w", Position=[50 50 1400 980]);
box_at = [0.03 0.10 0.56 0.76];
if map_only
    f.Position(3:4) = [860 900];
    box_at = [0.02 0.11 0.96 0.87];
    words.note = "";
end
theme(f, "light")                                              % the reader's MATLAB can be in dark mode
close_it = onCleanup(@() close(f(isvalid(f))));
gx = geoaxes(f, Position=box_at);
hold(gx, "on")
geobasemap(gx, "none")                                        % no internet; the lines below give the setting
gx.Grid = "off";
gx.LatitudeLabel.String = "";
gx.LongitudeLabel.String = "";
gx.LatitudeAxis.Visible = "off";
gx.LongitudeAxis.Visible = "off";
b = cellfun(@(p) [p; NaN NaN], c.pea(:, 3), UniformOutput=false);
b = vertcat(b{:});
is_ua = words.key == "Map";
geoplot(gx, geo(union(T.shape)), FaceColor=light, FaceAlpha=1, EdgeColor="none", DisplayName="Rest of the area");
over = intersect(T.shape, Z);
geoplot(gx, geo(union(over)), FaceColor=mid, FaceAlpha=1, EdgeColor="none", DisplayName="Overlap with the zone");
geoplot(gx, b(:, 1), b(:, 2), "-", Color=[0.78 0.80 0.82], LineWidth=0.6, DisplayName="PEA boundary");
if ~is_ua                                                     % white between the overlapped PEAs
    for k = 1:height(T)
        [x, y] = boundary(T.shape(k));
        geoplot(gx, y, x, "-", Color="w", LineWidth=1.4, HandleVisibility="off");
    end
end
s = shaperead("usastatehi.shp", UseGeoCoords=true);
geoplot(gx, [s.Lat], [s.Lon], "--", Color=[0.29 0.31 0.33], LineWidth=1, DisplayName="State line");
edge = [0 0 0; 0.90 0.40 0];
end_name = "end " + ["A", "B"];
for k = find(ends.receiver).'
    [x, y] = boundary(ends.zone(k));
    geoplot(gx, y, x, "-", Color=edge(k, :), LineWidth=1.6, DisplayName="Zone of " + end_name(k));
end
geoplot(gx, ends.lat, ends.lon, "k-", LineWidth=2, HandleVisibility="off");
for k = find(ends.receiver).'
    geoplot(gx, ends.lat(k), ends.lon(k), "o", Color=edge(k, :), MarkerFaceColor=edge(k, :), MarkerSize=15, HandleVisibility="off");
end
if any(~ends.receiver)
    geoplot(gx, ends.lat(~ends.receiver), ends.lon(~ends.receiver), "ko", MarkerFaceColor="w", MarkerSize=15, LineWidth=1.5, DisplayName="End without a zone (not in the run)");
end
for k = 1:2                                                   % the letter inside each end's marker
    text(gx, ends.lat(k), ends.lon(k), extractAfter(end_name(k), " "), HorizontalAlignment="center", FontSize=10, FontWeight="bold", Color=[1 1 1]*ends.receiver(k));
end
[x, y] = boundingbox(union([T.shape; Z]));
tall = diff(y);
geolimits(gx, y + [-0.04 0.04]*tall, x + [-0.04 0.04]*diff(x));
% Labels: outside the zone when enough of the area is there, so they don't cover the
% overlap; above a small urban area, so they don't hide it
label = string(T.number);
if is_ua
    label = string(1:height(T)).';
end
for k = 1:height(T)
    p = T.shape(k);
    rest = subtract(p, Z);
    if ~is_ua && area(rest) > 0.25 * area(p)
        p = rest;
    end
    at = inside_point(p);
    [~, y] = boundingbox(p);
    if is_ua && diff(y) < 0.09*tall
        text(gx, y(2), at(1), label(k), HorizontalAlignment="center", VerticalAlignment="bottom", FontSize=11, FontWeight="bold", Color=dark);
    else
        text(gx, at(2), at(1), label(k), HorizontalAlignment="center", FontSize=12, FontWeight="bold", Color=dark, BackgroundColor="w", Margin=1);
    end
end
legend(gx, Position=[box_at(1) 0.03 box_at(3) 0.065], Orientation="horizontal", NumColumns=3, FontSize=10, Box="off");
if ~map_only
    annotation(f, "textbox", [0.025 0.925 0.95 0.06], String=words.title, EdgeColor="none", FontSize=23, FontWeight="bold", Color=dark, Interpreter="none", VerticalAlignment="middle");
    annotation(f, "textbox", [0.025 0.885 0.95 0.04], String=words.subtitle, EdgeColor="none", FontSize=13, Color=[0.2 0.2 0.2], Interpreter="none", VerticalAlignment="middle");
    list_areas(f, T, words, is_ua, dark);
end
file = p5_fig_save_rev1(f, folder, name, words.note);
end

function list_areas(f, T, words, is_ua, dark)
% The table beside the map
most = 40;
n = min(height(T), most);
rows = max(n + 2, 18);
ax = axes(f, Position=[0.61 0.10 0.375 0.76], XLim=[0 1], YLim=[-0.6, rows], YDir="reverse", Visible="off");
hold(ax, "on")
size_pt = min(12, 330/rows);
at = [0.09 0.12 0.75 1];
head = [words.key, "Name", "Area covered", words.people];
first = string(T.number);
if is_ua
    at = [0.06 0.18 0.21 0.79 1];
    head = [words.key, "Number", "Name", "Area covered", words.people];
end
put = @(x, y, s, side, varargin) text(ax, x, y, s, varargin{:}, HorizontalAlignment=side, FontSize=size_pt, Interpreter="none");
side = ["right", repmat("right", 1, is_ua), "left", "right", "right"];
for j = 1:numel(head)
    put(at(j), 0, head(j), side(j), "FontWeight", "bold", "Color", dark);
end
plot(ax, [0 1], [0.55 0.55], "-", Color=dark, LineWidth=1.2)
covered = compose("%.0f%%", T.covered_pct);
covered(T.covered_pct > 99 & T.covered_pct < 100) = "over 99%";
covered(T.covered_pct < 1) = "under 1%";
covered(T.covered_pct == 0) = "0%";
people = arrayfun(@with_commas, T.people_in_zone);
people(T.people_in_zone == 0) = "none";
for k = 1:n
    cells = [first(k), T.name(k), covered(k), people(k)];
    if is_ua
        cells = [string(k), cells]; %#ok<AGROW>  a new row each time
    end
    for j = 1:numel(cells)
        extra = {};
        if j == 1
            extra = {"FontWeight", "bold"};
        end
        put(at(j), k, cells(j), side(j), extra{:});
    end
    plot(ax, [0 1], [k k] + 0.5, "-", Color=[0.86 0.87 0.89], LineWidth=0.5)
end
last = "All " + height(T);
if n < height(T)
    last = last + " (" + (height(T) - n) + " not shown)";
end
put(at(end - 2), n + 1, last, "left", "FontWeight", "bold");
put(1, n + 1, with_commas(sum(T.people_in_zone)), "right", "FontWeight", "bold");
end

function g = geo(p)
% geopolyshape from a polyshape in longitude and latitude; "" when it's empty
[x, y] = boundary(p);
g = geopolyshape(y.', x.');
end

function at = inside_point(p)
% Center of the widest triangle inside the shape, so a label is never outside it
t = triangulation(p);
[q, r] = incenter(t);
[~, k] = max(r);
at = q(k, :);
end

function s = with_commas(n)
% A whole number with commas, as text
s = string(regexprep(sprintf("%.0f", n), "(\d)(?=(\d{3})+$)", "$1,"));
end

function s = plural(n, word)
% The word, with an s unless n is 1
s = word + repmat('s', 1, n ~= 1);
end

function s = why(named, reason)
% End of the subtitle: the reason for the choice, when the link was not asked for by name
s = ". " + reason;
if named ~= ""
    s = ".";
end
end

function must(ok, msg)
% Stop with the message when ok is false
if ~ok
    error("p2p:Part7Map", "%s", msg);
end
end
