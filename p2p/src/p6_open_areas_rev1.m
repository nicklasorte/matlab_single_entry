function out = p6_open_areas_rev1(app, part4_folder, part6_folder, opts)
%P6_OPEN_AREAS_REV1 The most populated urban areas and PEAs that no zone touches, and the Day 1 areas.
%   out = P6_OPEN_AREAS_REV1([], part4_folder, part6_folder)
%   out = P6_OPEN_AREAS_REV1([], part4_folder, part6_folder, top_n=25, range_mhz=[7125 7250])
%
%   Reads what parts 4 and 6 wrote and calculates no zones, so it takes seconds.
%
%   Inputs
%     part4_folder  one set of part 4, for example <part 4 folder>/radial_50pct_0dB
%     part6_folder  the matching set of part 6, for example
%                   <part 6 folder>/25MHz_limits_radial_50pct_0dB
%     top_n         how many areas to list for each test (10)
%     range_mhz     low and high edge of the second test's range (MHz), [7125 7225]
%
%   Two tests, with no link moved
%     no_zone      no zone meets the area when a base station uses the whole band
%     range_free   every channel inside range_mhz is free in the area
%   An area is met by the rules of parts 4 and 6: a PEA on any overlap, and an urban area
%   by their ua_test. Run both parts with the same one, or the areas differ and it stops.
%
%   Output struct
%     urban_areas, peas   every area that passes at least one test, most populated first:
%                         area_name, area_number, population, rank_all (its place among
%                         all areas of its type), no_zone, range_free, all_channels_free
%     day1_peas, day1_urban_areas   the areas with range_mhz free, most populated first:
%                         day1_rank, area_name, area_number, population. "Day 1" is the
%                         areas where all of 7125-7225 MHz is free (Nick, 2026-12-25)
%     top                 the top_n areas of each type for each test: area_type, test,
%                         place, area_name, area_number, population, rank_all
%   Files, in part6_folder: open_urban_areas.csv, open_peas.csv, top_open_areas.csv,
%   day1_peas.csv, day1_urban_areas.csv
%
%   Errors: p2p:OpenAreas (a missing file, areas that differ between the folders, or
%   channels that don't cover range_mhz).
%
%   Built-ins: readtable, sortrows, findgroups, accumarray, ismember, writetable.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    part4_folder (1, 1) string {mustBeFolder}
    part6_folder (1, 1) string {mustBeFolder}
    opts.top_n (1, 1) double {mustBeInteger, mustBePositive} = 10
    opts.range_mhz (1, 2) double {mustBeFinite} = [7125 7225]
end
if opts.range_mhz(2) <= opts.range_mhz(1)
    error("p2p:OpenAreas", "range_mhz needs a low edge below its high edge.");
end
out.urban_areas = open_areas(part4_folder, part6_folder, "urban_area", "ua_number", opts.range_mhz);
out.peas = open_areas(part4_folder, part6_folder, "pea", "pea_number", opts.range_mhz);
out.day1_urban_areas = day1(out.urban_areas);
out.day1_peas = day1(out.peas);

% The most populated ones for each test
kinds = ["urban area", "PEA"];
range = compose("%g-%g MHz free", opts.range_mhz);
names = ["no zone", range];
flags = ["no_zone", "range_free"];
all_areas = {out.urban_areas, out.peas};
top = cell(2, 2);
for a = 1:2
    for t = 1:2
        A = all_areas{a};
        A = A(A.(flags(t)), ["area_name", "area_number", "population", "rank_all"]);
        A = A(1:min(opts.top_n, height(A)), :);
        n = height(A);
        top{t, a} = [table(repmat(kinds(a), n, 1), repmat(names(t), n, 1), (1:n).', VariableNames=["area_type", "test", "place"]), A];
    end
end
out.top = vertcat(top{:});

writetable(out.urban_areas, fullfile(part6_folder, "open_urban_areas.csv"), QuoteStrings="all");
writetable(out.peas, fullfile(part6_folder, "open_peas.csv"), QuoteStrings="all");
writetable(out.day1_urban_areas, fullfile(part6_folder, "day1_urban_areas.csv"), QuoteStrings="all");
writetable(out.day1_peas, fullfile(part6_folder, "day1_peas.csv"), QuoteStrings="all");
writetable(out.top, fullfile(part6_folder, "top_open_areas.csv"), QuoteStrings="all");
show(app, sprintf("Open areas: %d urban areas (%.1f million people) and %d PEAs (%.1f million) have no zone; %d and %d are Day 1 (%s).", ...
    nnz(out.urban_areas.no_zone), sum(out.urban_areas.population(out.urban_areas.no_zone))/1e6, ...
    nnz(out.peas.no_zone), sum(out.peas.population(out.peas.no_zone))/1e6, ...
    nnz(out.urban_areas.range_free), nnz(out.peas.range_free), range));
end

% ------------------------------------------------------------------------
function T = open_areas(part4_folder, part6_folder, kind, number, range_mhz)
% One type of area: part 4's order and status, joined to part 6's channels
O = read(fullfile(part4_folder, kind + "_order.csv"));
C = read(fullfile(part6_folder, kind + "_channels.csv"));
[g, id] = findgroups(C.(number));
[found, at] = ismember(O.area_number, id);
if ~all(found) || numel(id) ~= height(O)
    error("p2p:OpenAreas", "The %s lists differ between %s and %s.", kind, part4_folder, part6_folder);
end
inside = C.low_mhz >= range_mhz(1) & C.high_mhz <= range_mhz(2);
e = unique([C.low_mhz(inside), C.high_mhz(inside)], "rows");
if isempty(e) || abs(p6_free_spectrum_rev1(true(1, size(e, 1)), e, range_mhz) - diff(range_mhz)) > 1e-6
    error("p2p:OpenAreas", "The channels in %s don't cover %g-%g MHz.", part6_folder, range_mhz(1), range_mhz(2));
end
blocked = C.free == 0;
range_free = accumarray(g, blocked & inside) == 0;
all_free = accumarray(g, blocked) == 0;
T = table(O.area_name, O.area_number, O.population, O.links_to_clear == 0, range_free(at), all_free(at), ...
    VariableNames=["area_name", "area_number", "population", "no_zone", "range_free", "all_channels_free"]);
T = sortrows(T, ["population", "area_number"], ["descend", "ascend"]);
T = addvars(T, (1:height(T)).', After="population", NewVariableNames="rank_all");
T = T(T.no_zone | T.range_free, :);
end

function T = day1(A)
% The areas with the whole range free
T = A(A.range_free, ["area_name", "area_number", "population"]);
T = addvars(T, (1:height(T)).', Before=1, NewVariableNames="day1_rank");
end

function T = read(file)
% Read a CSV file from Part 4 or 6
if ~isfile(file)
    error("p2p:OpenAreas", "No %s: run parts 4 and 6 first.", file);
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
