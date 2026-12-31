function T = p6_free_range_rev1(app, folder, range_mhz)
%P6_FREE_RANGE_REV1 PEAs, and their share of the population, with a whole range free.
%   T = P6_FREE_RANGE_REV1([], part6_folder)
%   T = P6_FREE_RANGE_REV1([], part6_folder, [7125 7225; 7225 7400])
%
%   Reads what part 6 wrote and calculates no zones, so it takes seconds.
%
%   Inputs
%     folder     part 6's folder, such as <rev_folder>_part6, for every set of results in
%                it; or the folders of the sets themselves (each holds pea_channels.csv)
%     range_mhz  ranges by 2, low and high edges (MHz). Default [7125 7225]
%
%   Output: one row for each set and range. For each of these four, the PEAs
%   (peas_*), their population (people_*), and its percent of all PEAs' (percent_*):
%     any_free          at least one free channel anywhere in the band
%     range_free        every channel inside the range is free
%     all_free          every channel in the band is free
%     range_only_free   the range is free, and a channel outside it isn't
%   A PEA counts with all of its people, so percent_* isn't the percent of people who
%   live outside the zones. channel_summary.csv has that for each channel.
%   A channel that isn't free needs coordination. Channels that cross an edge of the
%   range don't count as inside it. When the channels inside don't cover the whole range,
%   the range columns are NaN, with a warning.
%
%   Files
%     <part 6 folder>/free_range.csv   the output
%     <set>/free_range_peas.csv        each PEA: free or not for each range
%
%   Built-ins: readtable, unique, accumarray, writetable.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    folder (:, 1) string {mustBeNonempty}
    range_mhz (:, 2) double {mustBeFinite, mustBeNonempty} = [7125 7225]
end
if any(range_mhz(:, 2) <= range_mhz(:, 1))
    error("p2p:Part6Inputs", "Each range needs a low edge below its high edge.");
end
sets = folder;
parent = folder(1);
if isscalar(folder) && ~isfile(fullfile(folder, "pea_channels.csv"))
    d = dir(fullfile(folder, "*", "pea_channels.csv"));
    sets = string({d.folder}).';
elseif ~isempty(folder)
    parent = string(fileparts(folder(1)));
end
if isempty(sets) || ~all(isfile(fullfile(sets, "pea_channels.csv")))
    error("p2p:Part6Inputs", "No part 6 results (pea_channels.csv) in %s.", folder(1));
end
T = cell(numel(sets), 1);
for k = 1:numel(sets)                                         % one set's file at a time
    T{k} = one_set(sets(k), range_mhz);
end
T = vertcat(T{:});
writetable(T, fullfile(parent, "free_range.csv"), QuoteStrings="all");
for k = 1:height(T)
    show(app, sprintf("%s: %d of %d PEAs have all of %g-%g MHz free (%.1f million people, %.1f%% of the total).", ...
        T.set_folder(k), T.peas_range_free(k), T.peas(k), T.low_mhz(k), T.high_mhz(k), T.people_range_free(k)/1e6, T.percent_range_free(k)));
end
end

% ------------------------------------------------------------------------
function T = one_set(folder, range_mhz)
% Count the free PEAs of one set, and write free_range_peas.csv
P = readtable(fullfile(folder, "pea_channels.csv"), TextType="string", Delimiter=",");
s = readtable(fullfile(folder, "summary.csv"), TextType="string", Delimiter=",");
[id, first, g] = unique(P.pea_number);
pop = P.population(first);
n = numel(id);
m = size(range_mhz, 1);
blocked = P.free == 0;
any_free = accumarray(g, ~blocked, [n 1]) > 0;
all_free = accumarray(g, blocked, [n 1]) == 0;
inside = P.low_mhz >= range_mhz(:, 1).' & P.high_mhz <= range_mhz(:, 2).';   % rows by ranges
range_free = false(n, m);
covered = false(m, 1);
edges = unique([P.low_mhz, P.high_mhz], "rows");
for r = 1:m                                                   % a few ranges
    range_free(:, r) = accumarray(g, blocked & inside(:, r), [n 1]) == 0;
    e = edges(edges(:, 1) >= range_mhz(r, 1) & edges(:, 2) <= range_mhz(r, 2), :);
    covered(r) = ~isempty(e) && abs(p6_free_spectrum_rev1(true(1, size(e, 1)), e, range_mhz(r, :)) - diff(range_mhz(r, :))) < 1e-6;
end
[~, name, ext] = fileparts(folder);                           % "2.5dB" reads as an extension
name = name + ext;
if ~all(covered)
    warning("p2p:Part6Range", "%s: its channels don't cover %s MHz, so those rows are NaN.", name, ...
        strjoin(compose("%g-%g", range_mhz(~covered, :)), ", "));
end

% Each PEA
C = table(id, P.pea_name(first), pop, any_free, all_free, VariableNames=["pea_number", "pea_name", "population", "any_free", "all_free"]);
F = double(range_free);
F(:, ~covered) = NaN;
C = [C, array2table(F, VariableNames=matlab.lang.makeValidName(compose("free_%g_%g", range_mhz)))];
writetable(sortrows(C, ["population", "pea_number"], ["descend", "ascend"]), fullfile(folder, "free_range_peas.csv"), QuoteStrings="all");

% One row for each range
masks = cat(3, repmat(any_free, 1, m), range_free, repmat(all_free, 1, m), range_free & ~all_free);   % PEAs by ranges by counts
peas = reshape(sum(masks, 1), m, 4);
people = reshape(sum(masks .* pop, 1), m, 4);
peas(~covered, [2 4]) = NaN;
people(~covered, [2 4]) = NaN;
what = ["any_free", "range_free", "all_free", "range_only_free"];
width = unique(diff(edges, 1, 2));
if ~isscalar(width)
    width = NaN;                                              % channels of different sizes
end
T = [table(repmat(width, m, 1), repmat(size(edges, 1), m, 1), VariableNames=["channel_mhz", "channels"]), ...
    repmat(s(1, ["limit_case", "zone_type", "reliability", "mitigation_dB", "receivers", "receivers_unfinished"]), m, 1), ...
    array2table([range_mhz, repmat([n, sum(pop)], m, 1)], VariableNames=["low_mhz", "high_mhz", "peas", "people"]), ...
    array2table([peas, people, 100*people/sum(pop)], VariableNames=["peas_" + what, "people_" + what, "percent_" + what])];
T.set_folder = repmat(name, m, 1);
end

function show(app, msg)
% Show a message in the app, or in the Command Window
if isempty(app) || isnumeric(app)
    disp(msg);
else
    disp_TextArea_PastText(app, msg);
end
end
