function out = p7_simple_links_rev1(o, c, out_file, template_file)
%P7_SIMPLE_LINKS_REV1 Simple workbook: one row per area, and one list of the links over it.
%   out = P7_SIMPLE_LINKS_REV1(o, c, out_file) writes part 7's result for people to read.
%     o         struct with part 7's tables tracts, urban_areas, peas, and links
%     c         census struct (p4_load_census_rev1), for the centroids
%   Sheets: PEAs, Urban areas, Census tracts, Links in several areas, and Read me.
%   Columns of the first three:
%     PEA number and PEA; Urban area number and Urban area; or Census tract, and the four
%     Latitude, Longitude       PEAs and urban areas: centroid of the boundary (column 5 of
%                               the census cell). Tracts: the Census Bureau's internal point
%     Population, Links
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
%
%   template_file has the header format, column widths, and frozen header row, and no data
%   (default: p7_links_by_area_template.xlsx on the path, made by p2p/tools).
%
%   Returns out.peas, out.urban_areas, out.tracts, out.shared, and out.shared_links, the
%   tables written.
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
    template_file (1, 1) string = string(which("p7_links_by_area_template.xlsx"))
end
if ~isfile(template_file)
    error("p2p:Part7Simple", "Can't find p7_links_by_area_template.xlsx (p2p/src).");
end
P = o.peas;
U = o.urban_areas;
T = sortrows(o.tracts, "geo_id");
out.peas = [table(P.pea_number, P.pea_name, VariableNames=["PEA number", "PEA"]), rest(P, centroid(P.pea_number, c.pea), "peas")];
out.urban_areas = [table(U.urban_area_number, U.urban_area_name, VariableNames=["Urban area number", "Urban area"]), rest(U, centroid(U.urban_area_number, c.ua), "urban_areas")];
out.tracts = [table(T.geo_id, T.pea_number, name_of(T.pea_number, P.pea_number, P.pea_name), T.urban_area_number, ...
    name_of(T.urban_area_number, U.urban_area_number, U.urban_area_name), VariableNames=["Census tract", "PEA number", "PEA", "Urban area number", "Urban area"]), rest(T, [T.latitude, T.longitude], "tracts")];
[out.shared, out.shared_links] = shared_links(o);

copyfile(template_file, out_file, "f");
fileattrib(out_file, "+w");
put = @(X, sheet) writetable(X, out_file, Sheet=sheet, WriteMode="inplace", PreserveFormat=true, AutoFitWidth=false);
put(out.peas, "PEAs");
put(out.urban_areas, "Urban areas");
put(out.tracts, "Census tracts");
put_at = @(X, corner) writetable(X, out_file, Sheet="Links in several areas", Range=corner, PreserveFormat=true, AutoFitWidth=false);
put_at(out.shared, "A1");
put_at(out.shared_links, "A6");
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
T = table(point(:, 1), point(:, 2), A.population, A.links, gmf, id, ...
    VariableNames=["Latitude", "Longitude", "Population", "Links", "P2P links (GMF numbers)", "Study link numbers"]);
end

function p = centroid(number, cells)
p = vertcat(cells{:, 5});
if ~isequal(size(p), [size(cells, 1), 2])
    error("p2p:Part7Simple", "Column 5 of the census cell must have one [lat lon] centroid per area.");
end
p = p(find_row(number, cell2mat(cells(:, 2))), :);
end

function s = name_of(number, all_numbers, names)
s = strings(size(number));                                    % a tract outside every urban area stays blank
k = ~isnan(number);
s(k) = names(find_row(number(k), all_numbers));
end

function at = find_row(number, all_numbers)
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
