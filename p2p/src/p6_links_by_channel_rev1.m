function out = p6_links_by_channel_rev1(app, part4_folder, part6_folder, top_n)
%P6_LINKS_BY_CHANNEL_REV1 Links to move to clear each PEA and urban area, by 5G channel.
%   out = P6_LINKS_BY_CHANNEL_REV1([], part4_folder, part6_folder)
%   out = P6_LINKS_BY_CHANNEL_REV1([], part4_folder, part6_folder, 25)
%
%   Reads what parts 4 and 6 wrote and calculates no zones, so it takes seconds.
%
%   Inputs
%     part4_folder  one set of part 4, for example <part 4 folder>/radial_50pct_0dB
%     part6_folder  the matching set of part 6, for example
%                   <part 6 folder>/25MHz_limits_radial_50pct_0dB
%     top_n         keep the most populated areas only (Inf, the default, keeps all)
%
%   Output struct of tables, one row per area and most populated first
%     peas, urban_areas          links to move so that no zone is left in the area on that
%                                channel. An area with a 0 is free there
%     peas_overlap, urban_areas_overlap
%                                the same, counting only receivers whose bandwidth overlaps
%                                the channel. The rest of the links are there because of
%                                emissions outside the channel
%   Columns: rank, area_name, population, whole_band (part 4's count, for a base station
%   that uses the whole band), and one for each channel, such as mhz_7125_7150.
%   Links that share a GMF number move together, so they're counted together. A link is
%   counted in every area and channel that it affects: don't add up the columns or rows.
%
%   Files, in part6_folder: links_by_channel_pea.csv, links_by_channel_urban_area.csv, the
%   same two with _overlap, and links_by_channel.xlsx with a sheet for each. They hold
%   counts only, no GMF numbers.
%
%   Errors: p2p:LinksByChannel (a missing file or column, or areas that differ).
%
%   Built-ins: readtable, unique, reshape, sortrows, array2table, writetable.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    part4_folder (1, 1) string {mustBeFolder}
    part6_folder (1, 1) string {mustBeFolder}
    top_n (1, 1) double {mustBePositive} = Inf
end
[out.peas, out.peas_overlap] = by_channel(part4_folder, part6_folder, "pea", top_n);
[out.urban_areas, out.urban_areas_overlap] = by_channel(part4_folder, part6_folder, "urban_area", top_n);
writetable(out.peas, fullfile(part6_folder, "links_by_channel_pea.csv"), QuoteStrings="all");
writetable(out.peas_overlap, fullfile(part6_folder, "links_by_channel_pea_overlap.csv"), QuoteStrings="all");
writetable(out.urban_areas, fullfile(part6_folder, "links_by_channel_urban_area.csv"), QuoteStrings="all");
writetable(out.urban_areas_overlap, fullfile(part6_folder, "links_by_channel_urban_area_overlap.csv"), QuoteStrings="all");
book = fullfile(part6_folder, "links_by_channel.xlsx");
if isfile(book)
    delete(book);                                             % so a shorter table leaves no old rows
end
sheets = {"PEAs", out.peas; "Urban areas", out.urban_areas; "PEAs, overlap only", out.peas_overlap; "Urban areas, overlap only", out.urban_areas_overlap};
for k = 1:size(sheets, 1)
    writetable(sheets{k, 2}, book, Sheet=sheets{k, 1});
end
show(app, sprintf("Links by channel: %d PEAs, %d urban areas, %d channels, in %s", height(out.peas), height(out.urban_areas), ...
    width(out.peas) - 4, book));
end

% ------------------------------------------------------------------------
function [T, V] = by_channel(part4_folder, part6_folder, kind, top_n)
% Links to move for each area and channel, most people first: all of them, and overlap only
O = read(fullfile(part4_folder, kind + "_order.csv"));
C = read(fullfile(part6_folder, kind + "_channels.csv"));
if ~all(ismember(["links_to_clear", "links_to_clear_overlap"], string(C.Properties.VariableNames)))
    error("p2p:LinksByChannel", "%s was made by older code: run part 6 again.", part6_folder);
end
number = C{:, 1};                                             % pea_number or ua_number
C = C(:, 2:end);
[~, order] = sortrows([number, C.channel]);
C = C(order, :);
id = unique(number);
n = numel(id);
channels = height(C)/n;
[found, at] = ismember(O.area_number, id);
if ~all(found) || height(O) ~= n || channels ~= round(channels)
    error("p2p:LinksByChannel", "The %s lists differ between %s and %s.", kind, part4_folder, part6_folder);
end
names = matlab.lang.makeValidName(compose("mhz_%g_%g", [C.low_mhz(1:channels), C.high_mhz(1:channels)]));
[~, by_people] = sortrows([-O.population, O.area_number]);
by_people = by_people(1:min(top_n, n));
head = table((1:numel(by_people)).', O.area_name(by_people), O.population(by_people), O.links_to_clear(by_people), ...
    VariableNames=["rank", "area_name", "population", "whole_band"]);
T = [head, counts(C.links_to_clear)];
V = [head, counts(C.links_to_clear_overlap)];

    function t = counts(v)
        % One column of links for each channel, in the order of the areas
        m = reshape(v, channels, n).';                        % areas by channels
        t = array2table(m(at(by_people), :), VariableNames=names);
    end
end

function T = read(file)
% Read a CSV file from Part 4 or 6
if ~isfile(file)
    error("p2p:LinksByChannel", "No %s: run parts 4 and 6 first.", file);
end
T = readtable(file, TextType="string", Delimiter=",");
end

function show(app, msg)
% Show a message in the app, or in the Command Window
if isempty(app) || isnumeric(app)
    disp(msg);
else
    disp_TextArea_PastText(app, msg);
end
end
