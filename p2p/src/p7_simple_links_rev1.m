function out = p7_simple_links_rev1(o, c, out_file, template_file)
%P7_SIMPLE_LINKS_REV1 Simple workbook: one row per area, and one list of the links over it.
%   out = P7_SIMPLE_LINKS_REV1(o, c, out_file) writes part 7's result for people to read.
%     o         struct with part 7's tables tracts, urban_areas, and peas
%     c         census struct (p4_load_census_rev1), for the centroids
%   Sheets: PEAs, Urban areas, Census tracts, and Read me. Columns:
%     PEA or Urban area; or Census tract, PEA, and Urban area
%     Latitude, Longitude       PEAs and urban areas: centroid of the boundary (column 5 of
%                               the census cell). Tracts: the Census Bureau's internal point
%     Population, Links
%     P2P links (GMF numbers)   one entry per link, "A / B". Links with the same two GMF
%                               numbers are listed once, "A / B (2 links)", so the list
%                               adds up to Links
%     Study link numbers        every link, in the same order
%   A link over several areas is in the row of each. Every area has a row, with or without
%   links. The file holds GMF numbers: keep it private.
%
%   template_file has the header format, column widths, and frozen header row, and no data
%   (default: p7_links_by_area_template.xlsx on the path, made by p2p/tools).
%
%   Returns out.peas, out.urban_areas, and out.tracts, the tables written.
%   Errors: p2p:Part7Simple when the template is missing, a list doesn't add up to its count,
%   or an area isn't in the census tables. Warning p2p:Part7Cell when a list is too long for
%   an Excel cell, which then points to the CSV file.
%
%   Built-ins: ismember, unique, accumarray, writetable (PreserveFormat).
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
out.peas = [table(P.pea_name, VariableNames="PEA"), rest(P, centroid(P.pea_number, c.pea), "peas")];
out.urban_areas = [table(U.urban_area_name, VariableNames="Urban area"), rest(U, centroid(U.urban_area_number, c.ua), "urban_areas")];
out.tracts = [table(T.geo_id, name_of(T.pea_number, P.pea_number, P.pea_name), name_of(T.urban_area_number, U.urban_area_number, U.urban_area_name), ...
    VariableNames=["Census tract", "PEA", "Urban area"]), rest(T, [T.latitude, T.longitude], "tracts")];

copyfile(template_file, out_file, "f");
fileattrib(out_file, "+w");
put = @(X, sheet) writetable(X, out_file, Sheet=sheet, WriteMode="inplace", PreserveFormat=true, AutoFitWidth=false);
put(out.peas, "PEAs");
put(out.urban_areas, "Urban areas");
put(out.tracts, "Census tracts");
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
