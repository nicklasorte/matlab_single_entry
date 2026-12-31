function out = p7_simple_links_rev1(o, c, out_file, opts)
%P7_SIMPLE_LINKS_REV1 Simple workbook: one row per area, and one list of the links over it.
%   out = P7_SIMPLE_LINKS_REV1(o, c, out_file, ua_test=boundary, tract_test=center) writes part 7's result for people to read.
%     o         struct with part 7's tables tracts, urban_areas, peas, and links
%     c         census struct with ua_boundary (p7_boundaries_rev1), for the centroids
%     ua_test, tract_test, max_rx_freq_mhz  part 7's options, for the Read me
%   Sheets: Read me, PEAs, Urban areas, Census tracts, Links in several areas, and Links,
%   both ends.
%   Columns of the first three:
%     PEA number and PEA; Urban area number and Urban area; or Census tract, and the four
%     Latitude, Longitude       PEAs and urban areas: centroid of the boundary (column 5 of
%                               the census cell). Tracts: the Census Bureau's internal point
%     Population
%     Land encumbered           share inside any zone; blank for tracts with tract_test center
%     People encumbered         PEAs and urban areas: share inside any zone
%     Links
%     P2P links (GMF numbers)   one entry per link, "A / B". Links with the same two GMF
%                               numbers are listed once, "A / B (2 links)", so the list
%                               adds up to Links
%     Study link numbers        every link, in the same order
%   A link over several areas is in the row of each. Every area has a row, with or without
%   links. The file holds GMF numbers: keep it private.
%   Links in several areas has two tables. The first counts the links over at least one, and
%   over two or more, PEAs, urban areas, and census tracts, and the most for one link. The
%   second, from row 6, has a row for each link over two or more of any of them, the most
%   PEAs first, with the numbers of all its PEAs, urban areas, and census tracts. A list of
%   more than 2,500 tracts goes on in the next column.
%   Links, both ends has a row for every link, over an area or not: the GMF number at each
%   end, what each end listens to (the other end's transmitter), and whether each end has a
%   zone, or why not.
%
%   opts.template_file has the header format, column widths, and frozen header row, and no data
%   (default: p7_links_by_area_template.xlsx on the path, made by p2p/tools).
%
%   Returns out.peas, out.urban_areas, out.tracts, out.shared, out.shared_links,
%   out.ends, and out.read_me, the tables written.
%   Errors: p2p:Part7Simple when the template is missing, a list doesn't add up to its count,
%   the areas and the links table disagree, or an area isn't in the census tables. Warning p2p:Part7Cell when a list is too long for
%   an Excel cell, which then points to the CSV file.
%
%   Built-ins: ismember, unique, accumarray, repelem, sortrows, writetable (PreserveFormat).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    o (1, 1) struct
    c (1, 1) struct
    out_file (1, 1) string
    opts.ua_test (1, 1) string {mustBeMember(opts.ua_test, ["boundary", "center"])} = "boundary"
    opts.tract_test (1, 1) string {mustBeMember(opts.tract_test, ["center", "boundary"])} = "center"
    opts.max_rx_freq_mhz (1, 1) double = NaN
    opts.template_file (1, 1) string = string(which("p7_links_by_area_template.xlsx"))
end
if ~isfile(opts.template_file)
    error("p2p:Part7Simple", "Can't find p7_links_by_area_template.xlsx (p2p/src).");
end
P = o.peas;
U = o.urban_areas;
T = sortrows(o.tracts, "geo_id");
out.peas = [table(P.pea_number, P.pea_name, VariableNames=["PEA number", "PEA"]), rest(P, centroid(P.pea_number, c.pea), "peas")];
out.urban_areas = [table(U.urban_area_number, U.urban_area_name, VariableNames=["Urban area number", "Urban area"]), rest(U, centroid(U.urban_area_number, c.ua_boundary), "urban_areas")];
out.tracts = [table(T.geo_id, T.pea_number, name_of(T.pea_number, P.pea_number, P.pea_name), T.urban_area_number, ...
    name_of(T.urban_area_number, U.urban_area_number, U.urban_area_name), VariableNames=["Census tract", "PEA number", "PEA", "Urban area number", "Urban area"]), rest(T, [T.latitude, T.longitude], "tracts")];
[out.shared, out.shared_links] = shared_links(o);

out.ends = both_ends(o.links, opts.max_rx_freq_mhz);
out.read_me = read_me(o, out.ends, opts);

copyfile(opts.template_file, out_file, "f");
fileattrib(out_file, "+w");
put = @(X, sheet) writetable(X, out_file, Sheet=sheet, WriteMode="inplace", PreserveFormat=true, AutoFitWidth=false);
put(out.peas, "PEAs");
put(out.urban_areas, "Urban areas");
put(out.tracts, "Census tracts");
put_at = @(X, corner) writetable(X, out_file, Sheet="Links in several areas", Range=corner, PreserveFormat=true, AutoFitWidth=false);
put_at(out.shared, "A1");
put_at(out.shared_links, "A6");
put(out.ends, "Links, both ends");
writematrix(out.read_me, out_file, Sheet="Read me", WriteMode="inplace", PreserveFormat=true, AutoFitWidth=false);
end

function T = both_ends(L, limit)
% Every link. An end listens to what the other end sends
T = table(L.study_link_id, L.gmf_number_a, L.gmf_number_b, L.b_transmit_mhz, L.a_transmit_mhz, ...
    zone_at(L.a_receiver_simulated, L.a_zone_is_1km_circle, L.b_transmit_mhz, limit), zone_at(L.b_receiver_simulated, L.b_zone_is_1km_circle, L.a_transmit_mhz, limit), L.peas, L.urban_areas, L.tracts, ...
    VariableNames=["Study link number", "GMF number, end A", "GMF number, end B", "End A listens at (MHz)", "End B listens at (MHz)", ...
    "Zone at end A", "Zone at end B", "PEAs", "Urban areas", "Census tracts"]);
end

function s = zone_at(simulated, circle, mhz, limit)
% Whether the receiver has a zone, and the reason when it has none
s = repmat("Yes", numel(simulated), 1);
s(circle) = "Yes: 1 km circle only";
s(~simulated) = "No: not in the run";
lowest = arrayfun(@(f) min([str2double(split(f, " ")); Inf], [], "omitnan"), mhz);
above = ~simulated & isfinite(lowest) & lowest > limit;       % never when the limit is NaN
s(above) = "No: listens above " + limit + " MHz";
s(~simulated & ~isfinite(lowest)) = "No: no frequency listed";
end

function R = read_me(o, E, opts)
% What the sheets mean, in plain language, with this run's rules and settings
s = o.summary;
none = nnz(~startsWith(E.("Zone at end A"), "Yes") & ~startsWith(E.("Zone at end B"), "Yes"));
one = nnz(xor(startsWith(E.("Zone at end A"), "Yes"), startsWith(E.("Zone at end B"), "Yes")));
if opts.ua_test == "boundary"
    ua_rule = "the zone overlaps any part of the urban area";
else
    ua_rule = "the zone covers the center point of at least one of its census tracts, so 0 doesn't mean that no zone reaches the city";
end
if opts.tract_test == "boundary"
    tract_rule = "the zone overlaps any part of the tract, or covers its center point";
else
    tract_rule = "the zone covers the center point of the tract";
end
land_text = "Share of the PEA or urban area that is inside at least one zone. 0.0% beside a link means less than 0.05%.";
differ = "A tract can list a link that its urban area doesn't, because the zone reaches only the part of the tract outside the urban area. For the links over an urban area, use the Urban areas tab.";
if opts.tract_test == "boundary"
    land_text = "Share of the area that is inside at least one zone. 0.0% beside a link means less than 0.05%. Blank for a tract that is all water.";
    differ = differ + " Along the edge of a PEA, a tract can list a link that the PEA doesn't, because the boundaries come from different maps. A tract is listed even when a zone touches only a sliver of it, so don't add up tract populations. Use People encumbered instead.";
end
R = ["DRAFT//PRE-DECISIONAL. This file has GMF numbers, so keep it private.", ""
    "What this is", "The federal fixed radio links in the 7 GHz band, and the places that each one affects. Fixed radio links are pairs of towers that send signals to each other."
    "Zone", sprintf("The area around a link's receiver where a cell tower could interfere with it. Settings: %s zones, %g%% reliability, and %g dB of mitigation.", replace(s.zone_type, "_", " "), s.reliability, s.mitigation_dB)
    "PEA", "Partial Economic Area. The FCC divides the country into 416 of them to sell licenses."
    "Links", "How many links have a zone over the area. 0 means none of the zones in this run. A link over several areas is in the row of each, so don't add up this column."
    "When a link counts", "PEA: the zone overlaps any part of the PEA. Urban area: " + ua_rule + ". Census tract: " + tract_rule + "."
    "Land encumbered", land_text
    "People encumbered", "Share of its people inside at least one zone, from the 2020 Census. For a PEA, people are counted at the center of their census tract. For an urban area, they're counted by block group, a smaller area. So 0.0% beside a link doesn't mean that nobody lives there. Blank: the area has no people."
    "P2P links (GMF numbers)", "Those links. Each one is A / B: the GMF number at each end. A semicolon separates the links."
    "(2 links), (3 links)", "Two or three links have the same GMF numbers. Each one counts in the Links column."
    "Study link numbers", "The same links, by their number in the study. Each number is one link."
    "Links not in the lists", sprintf("%d of the %s links have no zone at either end, so they're in no list. %s more have a zone at only one end. That doesn't mean they have no effect: those ends weren't simulated. The tab ""Links, both ends"" shows every link and the reason.", none, commas(height(E)), commas(one))
    "Yes: 1 km circle only", "That end was simulated, and no cell tower would interfere with it. The study keeps a circle of 1 km around it."
    "Why the tabs can differ", differ
    "Links in several areas", "The top table counts the links over two or more PEAs, urban areas, or census tracts. The list below it has each of those links, with the numbers of all its areas. More than 2,500 census tracts go on in the last column."
    "Clearing an area", "A few more links can have to move with the ones listed, because they share a GMF number with one of them."
    "Population", "From the 2020 Census. PEA: the sum of its census tracts. Urban area: its published count. That isn't the sum of its tracts, because a tract can be partly outside the urban area."
    "Area numbers", "The FCC's number for the PEA, and the Census Bureau's numbers for the urban area (without leading zeros) and the tract."
    "Latitude, Longitude", "In degrees. PEA and urban area: the centroid of the boundary, which can fall outside an area with an odd shape or several parts. Census tract: the Census Bureau's center point for the tract."
    "Blank urban area", "The tract isn't in an urban area."
    "Made", string(datetime("now", Format="MMMM d, yyyy"))];
end

function s = commas(n)
% A whole number with commas, as text
s = string(regexprep(sprintf("%d", n), "(\d)(?=(\d{3})+$)", "$1,"));
end

function [S, L] = shared_links(o)
% How many links are over several areas, and the numbers of the areas of each one
[pea, gmf] = areas_of(o.links, o.peas, string(o.peas.pea_number), "peas");
ua = areas_of(o.links, o.urban_areas, string(o.urban_areas.urban_area_number), "urban_areas");
tract = areas_of(o.links, o.tracts, o.tracts.geo_id, "tracts");
n = [o.links.peas, o.links.urban_areas, o.links.tracts];
S = table(["PEAs"; "Urban areas"; "Census tracts"], sum(n > 0, 1).', sum(n > 1, 1).', max(n, [], 1).', ...
    VariableNames=["Links over", "At least one", "Two or more", "Most for one link"]);
L = [table(o.links.study_link_id, gmf, n(:, 1), n(:, 2), n(:, 3), ...
    VariableNames=["Study link number", "GMF numbers", "PEAs", "Urban areas", "Census tracts"]), ...
    columns(pea, "PEA numbers"), columns(ua, "Urban area numbers"), columns(tract, "Census tract numbers")];
L = sortrows(L(any(n > 1, 2), :), ["PEAs", "Urban areas", "Census tracts", "Study link number"], ["descend", "descend", "descend", "ascend"]);
end

function T = columns(s, name)
% A table with one column for each part of a list too long for one cell
T = array2table(s, VariableNames=[name, name + ", continued " + (1:size(s, 2) - 1)]);
end

function [list, gmf] = areas_of(links, A, number, kind)
% For each link, the numbers of its areas and its GMF numbers, from the areas' lists. Excel
% holds 32,767 characters in a cell, so a list has a column for each 2,500 areas
gmf = strings(height(links), 1);
list = gmf;
k = find(A.links > 0);
found = zeros(height(links), 1);
if ~isempty(k)
    [known, at] = ismember(split(strjoin(A.study_link_ids(k), "; "), "; "), links.study_link_id);
    if ~all(known)
        error("p2p:Part7Simple", "%s: %d link(s) aren't in the links table.", kind, nnz(~known));
    end
    pair = split(strjoin(A.link_gmf_numbers(k), "; "), "; ");
    row = repelem(k, A.links(k));
    [at, order] = sort(at);                                   % stable: areas keep their order
    gmf(at) = pair(order);
    found = accumarray(at, 1, [height(links), 1]);
    first = cumsum([1; found(1:end-1)]);
    part = ceil(((1:numel(at)).' - first(at) + 1) / 2500);
    list = strings(height(links), max(part));
    txt = number(row(order));
    for p = 1:max(part)
        list(:, p) = p4_join_by_rev1(txt(part == p), at(part == p), height(links));
    end
end
if ~isequal(found, links.(kind))
    error("p2p:Part7Simple", "%s: the areas' lists and the links table count different links.", kind);
end
end

function T = rest(A, point, name)
% The columns that every sheet has
[gmf, id] = short_lists(A, name);
T = table(point(:, 1), point(:, 2), A.population, VariableNames=["Latitude", "Longitude", "Population"]);
if ismember("people_encumbered", A.Properties.VariableNames)  % not for tracts
    T = [T, table(A.land_encumbered, A.people_encumbered, VariableNames=["Land encumbered", "People encumbered"])];
else
    land = NaN(height(A), 1);                                 % blank in Excel
    if ismember("land_encumbered", A.Properties.VariableNames)
        land = A.land_encumbered;
    end
    T.("Land encumbered") = land;
end
T = [T, table(A.links, gmf, id, VariableNames=["Links", "P2P links (GMF numbers)", "Study link numbers"])];
end

function p = centroid(number, cells)
% Centroid [lat lon] of each area, from column 5 of the census cell
p = vertcat(cells{:, 5});
if ~isequal(size(p), [size(cells, 1), 2])
    error("p2p:Part7Simple", "Column 5 of the census cell must have one [lat lon] centroid per area.");
end
p = p(find_row(number, cell2mat(cells(:, 2))), :);
end

function s = name_of(number, all_numbers, names)
% Name of each area number
s = strings(size(number));                                    % a tract outside every urban area stays blank
k = ~isnan(number);
s(k) = names(find_row(number(k), all_numbers));
end

function at = find_row(number, all_numbers)
% Row of each area number, or stop when one is missing
[found, at] = ismember(number, all_numbers);
if ~all(found)
    error("p2p:Part7Simple", "%d area number(s) aren't in the census tables.", nnz(~found));
end
end

function [gmf, id] = short_lists(T, name)
% Each pair of GMF numbers once, and the study links in the same order. Areas share lists,
% so work on the unique ones; the study links tell them apart
[each_id, first, at] = unique(T.study_link_ids);
each_gmf = T.link_gmf_numbers(first);
n = zeros(size(each_id));
for k = 1:numel(each_id)                                      % each list has its own length
    if each_id(k) ~= ""
        ids = split(each_id(k), "; ");
        [pair, ~, j] = unique(split(each_gmf(k), "; "), "stable");
        n(k) = numel(j);
        if n(k) ~= numel(ids)
            error("p2p:Part7Simple", "%s: the lists of GMF numbers and study links have different lengths.", name);
        end
        times = accumarray(j, 1);
        more = times > 1;
        pair(more) = pair(more) + " (" + times(more) + " links)";
        each_gmf(k) = strjoin(pair, "; ");
        [~, order] = sort(j);                                 % sort is stable, so twins keep their order
        each_id(k) = strjoin(ids(order), "; ");
    end
end
if ~isequal(n(at), T.links)
    error("p2p:Part7Simple", "%s: a list doesn't have as many links as its count.", name);
end
gmf = reshape(fit_cell(each_gmf(at), name), [], 1);
id = reshape(fit_cell(each_id(at), name), [], 1);
end

function s = fit_cell(s, name)
% Excel holds 32,767 characters in a cell; point to the CSV instead of cutting
long = strlength(s) > 32767;
if any(long)
    warning("p2p:Part7Cell", "%d cell(s) of %s are too long for Excel; encumbrance_%s.csv has them.", nnz(long), name, name);
    s(long) = "Too long for Excel: see encumbrance_" + name + ".csv";
end
end
