function out = part4_clearing_lists_rev1(app, rev_folders, links, opts)
%PART4_CLEARING_LISTS_REV1 Links to move to clear each urban area and PEA, and the Day 1 PEAs.
%   out = PART4_CLEARING_LISTS_REV1(app, rev_folders, links, zone_type="radial",
%       reliability=50, mitigation_dB=0)
%   Runs after part 2 and before part 5. It only reads the Rev folders.
%     rev_folders  one Rev folder, or the list that together holds the run
%     links        the links table (read_p2p_links_rev1)
%   Rules (Nick, 2026-12-25)
%     - A zone intersects an urban area when it holds the centroid of at least
%       one of its census tracts.
%     - A zone intersects a PEA when it overlaps the PEA's area at all.
%     - Areas go by population, largest first. Urban areas use the Census
%       Bureau's published count.
%     - Both ends of a link move, and the count is links (workbook rows). Links
%       that share a GMF number move together.
%     - "Day 1" PEAs have no zone, so 5G can deploy there without coordinating
%       with these links. That says nothing about other systems in the band.
%     - People are outside when their tract's centroid is outside every zone.
%
%   Name-value options
%     zone_type, reliability, mitigation_dB  required; every combination is made
%     out_folder  default <first Rev folder>_part4, one subfolder for each
%                 combination, <type>_<rel>pct_<miti>dB
%     census      struct with tracts, ua, pea (tests); by default the
%                 census_2020_dataset tiger2023 files on the path
%     band_mhz    [7125 7400]: the band that is being cleared
%
%   Returns a struct array, one per combination, with the tables below and
%   zone_type, reliability, mitigation_dB, folder.
%     zone_areas          one row per receiver: its GMF numbers, urban areas, PEAs
%     zone_area_pairs     one row per receiver and area
%     urban_area_order, pea_order    one row per area, in order
%     urban_area_moves, pea_moves    one row per link, in the order it moves;
%                         links that meet no area come last with no rank
%     day1_peas, day1_urban_areas
%     receivers_without_zone  receivers that hear band_mhz but have no zone in
%                         these folders. While there are any, the Day 1 list and
%                         the people outside are upper limits
%     links_to_check      links that share a GMF number with a different path, or
%                         have no usable number (such a link shares with nothing)
%     summary
%   Each is a CSV file, and clearing_lists.xlsx has the ones to read. They hold
%   GMF numbers: keep them private.
%
%   GMF numbers belong to the transmitter at their end, so the receiver at A
%   hears B's number. That one is gmf_number_heard; the other is
%   gmf_number_other. hears_in_band is false for a receiver that hears nothing
%   in band_mhz (it can still have a zone and links to move).
%
%   Errors: p2p:Part4Inputs, and s5_read_rev_zones_rev2's.
%
%   Built-ins: sparse products, ismember, accumarray, join, writetable; the work
%   is in the p4_ functions.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folders (:, 1) string {mustBeFolder}
    links table
    opts.zone_type (1, :) string {mustBeMember(opts.zone_type, ["convex", "radial"]), mustBeNonempty}
    opts.reliability (1, :) double {mustBeNonempty}
    opts.mitigation_dB (1, :) double {mustBeNonempty}
    opts.out_folder (1, 1) string = ""
    opts.census struct = struct([])
    opts.band_mhz (1, 2) double = [7125 7400]
end
if ~all(isfield(opts, ["zone_type", "reliability", "mitigation_dB"]))
    error("p2p:Part4Inputs", "Set zone_type, reliability, and mitigation_dB.");
end
rev_folders = strip(rev_folders, "right", filesep);
if opts.out_folder == ""
    opts.out_folder = rev_folders(1) + "_part4";
end
if any(startsWith(full_path(opts.out_folder) + filesep, arrayfun(@full_path, rev_folders) + filesep))
    error("p2p:Part4Inputs", "out_folder can't be inside a Rev folder: every subfolder there is read as a site.");
end
K = link_table(links, opts.band_mhz);
c = opts.census;
if isempty(c)
    c = load_census();
end
if ~isequal(unique(c.tracts(:, 1)), sort(c.tracts(:, 1)))
    error("p2p:Part4Inputs", "The tract array has repeated geo IDs.");
end

[t, r, m] = ndgrid(1:numel(opts.zone_type), 1:numel(opts.reliability), 1:numel(opts.mitigation_dB));
out = cell(numel(t), 1);
for k = 1:numel(t)                                            % a few combinations
    t0 = tic;
    type = opts.zone_type(t(k));
    rel = opts.reliability(r(k));
    miti = opts.mitigation_dB(m(k));
    zones = s5_read_rev_zones_rev2(rev_folders, type, rel, miti);
    o = one_set(zones, K, c);
    o.zone_type = type;
    o.reliability = rel;
    o.mitigation_dB = miti;
    o.folder = fullfile(opts.out_folder, type + "_" + compose("%g", rel) + "pct_" + compose("%g", miti) + "dB");
    o.summary = [table(type, rel, miti, VariableNames=["zone_type", "reliability", "mitigation_dB"]), o.summary];
    write_set(o);
    s = o.summary;
    show(app, sprintf("Part 4, %s, %g%%, %g dB: %d Day 1 PEAs, %.1f%% of people outside every zone, %d links to clear every PEA, %.0f s.", ...
        type, rel, miti, s.day1_peas, s.percent_outside, s.links_to_clear_peas, toc(t0)));
    if s.in_band_receivers_without_zone > 0
        show(app, sprintf("Part 4: %d of %d receivers that hear the band have no zone here, so Day 1 and the people outside are upper limits (receivers_without_zone.csv).", ...
            s.in_band_receivers_without_zone, s.in_band_receivers));
    end
    out{k} = o;
end
out = vertcat(out{:});
end

% ------------------------------------------------------------------------
function o = one_set(zones, K, c)
% Every table for one set of zones
n = height(zones);
id = extractBefore(zones.zone_id, strlength(zones.zone_id) - 1);
side = extractAfter(zones.zone_id, strlength(zones.zone_id) - 1);
[found, at] = ismember(id, K.study_link_id);
if ~all(found) || ~all(ismember(side, ["A", "B"]))
    error("p2p:Part4Inputs", "%d receiver(s) have no row in the links table.", nnz(~found | ~ismember(side, ["A", "B"])));
end
is_a = side == "A";
zone_link = sparse(at, 1:n, 1, height(K), n);                 % links by zones
L = height(K);

% Which areas each zone meets
geo = c.tracts(:, 1);
pop = c.tracts(:, 4);
tz = s5_tract_zone_rev1(zones.polygon, c.tracts(:, 2), c.tracts(:, 3));
[ua_tracts, ua_people] = members_in_zone(c.ua, geo, pop, tz);
[pea_tracts, pea_people] = members_in_zone(c.pea, geo, pop, tz);
pea_share = p4_zone_overlap_rev1(zones.polygon, c.pea(:, 3));
ua = area_table(c.ua, 14);
pea = area_table(c.pea, 4);
ua_hit = ua_tracts > 0;
pea_hit = pea_share > 0;

% Order and moves
[ua_order, ua_rank] = p4_clearing_order_rev1(double(ua_hit) * zone_link.' > 0, ua.population, ua.number, K.group);
[pea_order, pea_rank] = p4_clearing_order_rev1(double(pea_hit) * zone_link.' > 0, pea.population, pea.number, K.group);
o.urban_area_order = finish_order(ua_order, ua, ua_rank, K, outside_after(tz, pop, ua_rank(at), height(ua)));
o.pea_order = finish_order(pea_order, pea, pea_rank, K, outside_after(tz, pop, pea_rank(at), height(pea)));
simulated = [full(sparse(at(is_a), 1, 1, L, 1)), full(sparse(at(~is_a), 1, 1, L, 1))] > 0;
o.urban_area_moves = moves(ua_order, ua, ua_rank, ua_hit, K, at, is_a, simulated);
o.pea_moves = moves(pea_order, pea, pea_rank, pea_hit, K, at, is_a, simulated);

% Day 1
d = o.pea_order(o.pea_order.status == "day 1", :);
o.day1_peas = table((1:height(d)).', d.area_name, d.area_number, d.population, ...
    VariableNames=["day1_rank", "pea_name", "pea_number", "population"]);
d = o.urban_area_order(o.urban_area_order.status == "day 1", :);
o.day1_urban_areas = table((1:height(d)).', d.area_name, d.area_number, d.population, ...
    VariableNames=["day1_rank", "ua_name", "ua_number", "population"]);

% Receivers
own = K.gmf_a(at);
heard = K.gmf_b(at);
own(~is_a) = K.gmf_b(at(~is_a));
heard(~is_a) = K.gmf_a(at(~is_a));
in_band = K.b_in_band(at);
in_band(~is_a) = K.a_in_band(at(~is_a));
o.zone_areas = table(zones.zone_id, id, side, heard, own, in_band, full(sum(ua_hit, 1)).', names_by_zone(ua_hit, ua), ...
    full(sum(pea_hit, 1)).', names_by_zone(pea_hit, pea), zones.circle_1km, zones.source_folder, ...
    VariableNames=["data_label1", "study_link_id", "receiver_end", "gmf_number_heard", "gmf_number_other", ...
    "hears_in_band", "urban_areas", "urban_area_names", "peas", "pea_names", "circle_1km", "source_folder"]);
o.zone_area_pairs = [pairs("urban area", ua_hit, ua, ua_tracts, ua_people, sparse(height(ua), n), zones.zone_id, heard, in_band); ...
    pairs("PEA", pea_hit, pea, pea_tracts, pea_people, pea_share, zones.zone_id, heard, in_band)];

% Receivers that hear the band but have no zone here
hears = [K.b_in_band, K.a_in_band];                           % at A, at B
[i, j] = find(hears & ~simulated);
ends = ["A"; "B"];
o.receivers_without_zone = sortrows(table(K.study_link_id(i), ends(j), VariableNames=["study_link_id", "receiver_end"]));

% Shared numbers on different paths, and links with no usable number
other = ismember(K.group, K.group(K.other_path));
none = ~(has_number(K.gmf_a) & has_number(K.gmf_b));
why = strings(L, 1);
why(other) = "shares a GMF number with a different path";
why(none) = strip(why(none) + " no usable GMF number at one end or both");
o.links_to_check = [K(other | none, ["study_link_id", "gmf_a", "gmf_b", "group"]), table(why(other | none), VariableNames="why")];
o.links_to_check.Properties.VariableNames(2:3) = ["gmf_number_a", "gmf_number_b"];

% Totals
outside = ~full(any(tz, 2));
main = floor(geo / 1e9) <= 56;                                % 50 states and DC; the territories are 60 and up
by = @(T, s) sum(T.population(T.status == s));
o.summary = table(n, nnz(hears), height(o.receivers_without_zone), numel(unique(at)), L, nnz(any(hears, 2) & ~any(simulated, 2)), sum(pop), sum(pop(outside)), 100*sum(pop(outside))/sum(pop), nnz(outside), ...
    100*sum(pop(outside & main))/sum(pop(main)), height(o.day1_peas), sum(o.day1_peas.population), ...
    nnz(o.pea_order.status ~= "day 1"), nnz(~isnan(pea_rank)), nnz(o.urban_area_order.status ~= "day 1"), nnz(~isnan(ua_rank)), ...
    by(o.pea_order, "needs moves"), by(o.pea_order, "cleared by earlier moves"), nnz(pea_tracts > 0 & ~pea_hit), ...
    VariableNames=["receivers", "in_band_receivers", "in_band_receivers_without_zone", "links_simulated", ...
    "links_in_workbook", "in_band_links_without_zone", "population", "people_outside", "percent_outside", ...
    "tracts_outside", "percent_outside_50_states_dc", "day1_peas", "day1_pea_population", "peas_with_zones", ...
    "links_to_clear_peas", "urban_areas_with_zones", "links_to_clear_urban_areas", "pea_population_needs_moves", ...
    "pea_population_cleared_by_earlier_moves", "pea_centroid_without_overlap"]);
end

function tf = has_number(s)
% A GMF serial has a digit; "", "N/A", and the like don't
tf = ~cellfun(@isempty, regexp(cellstr(s), "\d", "once"));
end

function K = link_table(links, band)
% One row per workbook link: GMF numbers, frequencies, and shared-number groups
cols = ["Study LINK ID", "A_SITE_Serial Number", "B_SITE_Serial Number", "A_LAT_WGS84", "A_LON_WGS84", "B_LAT_WGS84", "B_LON_WGS84"];
have = string(links.Properties.VariableNames);
if ~all(ismember(cols, have))
    error("p2p:Part4Inputs", "The links table needs %s.", strjoin("""" + cols(~ismember(cols, have)) + """", ", "));
end
tidy = @(s) regexprep(strip(string(s)), "\s+", " ");          % as in the KML files
K = table(strip(string(links.("Study LINK ID"))), tidy(links.("A_SITE_Serial Number")), tidy(links.("B_SITE_Serial Number")), ...
    VariableNames=["study_link_id", "gmf_a", "gmf_b"]);
K{:, 2:3} = fillmissing(K{:, 2:3}, "constant", "");
K.group = p4_shared_links_rev1([K.gmf_a, K.gmf_b]);
for s = ["A", "B"]
    f = links{:, have(startsWith(have, s + "_Original Freq"))};
    f(f == 0) = NaN;
    txt = compose("%g", f);
    txt(isnan(f)) = "";
    K.(lower(s) + "_mhz") = strip(regexprep(join(txt, " ", 2), " +", " "));
    K.(lower(s) + "_in_band") = any(f >= band(1) & f <= band(2), 2);
end
% A link whose ends (either way round) differ from another in its group
xy = links{:, cols(4:7)};
swap = xy(:, 1) > xy(:, 3) | (xy(:, 1) == xy(:, 3) & xy(:, 2) > xy(:, 4));
xy(swap, :) = xy(swap, [3 4 1 2]);
spread = zeros(height(K), 4);
for j = 1:4
    lo = accumarray(K.group, xy(:, j), [], @min);
    hi = accumarray(K.group, xy(:, j), [], @max);
    spread(:, j) = hi(K.group) - lo(K.group);
end
K.other_path = any(spread > 1e-6, 2);
G = sparse(1:height(K), K.group, 1);
[mate, link] = find(tril(G*G.', -1) + triu(G*G.', 1));        % the other links in each link's group
K.shares_with = join_by(K.study_link_id(mate), link, height(K));
end

function s = join_by(txt, k, n)
% "; "-joined txt for each k (sorted) of 1 to n, in the order given
s = strings(n, 1);
if ~isempty(k)
    [u, ~, g] = unique(k(:));
    s(u) = splitapply(@(v) strjoin(v, "; "), txt(:), g);
end
end

function T = area_table(cells, pop_col)
T = table(string(cells(:, 1)), cell2mat(cells(:, 2)), cell2mat(cells(:, pop_col)), VariableNames=["name", "number", "population"]);
end

function [tracts, people] = members_in_zone(cells, geo, pop, tz)
% Areas by zones: member tracts whose centroid is in the zone, and their people
m = size(cells, 1);
own = repelem((1:m).', cellfun(@numel, cells(:, 6)));
ids = cellfun(@(v) v(:), cells(:, 6), UniformOutput=false);
[found, at] = ismember(vertcat(ids{:}), geo);
if ~all(found)
    error("p2p:Part4Inputs", "%d member tract(s) aren't in the tract array.", nnz(~found));
end
M = sparse(own, at, 1, m, numel(geo));
tracts = M * double(tz);
people = (M .* pop.') * double(tz);
end

function pct = outside_after(tz, pop, zone_rank, m)
% Percentage of people outside every zone after the moves at each rank. A
% tract comes free when the last zone over it moves.
zone_rank(isnan(zone_rank)) = Inf;
[t, z] = find(tz);
free = accumarray(t(:), zone_rank(z), [numel(pop), 1], @max, 0);
now = sum(pop(free == 0));
later = isfinite(free) & free > 0;
pct = 100*(now + cumsum(accumarray(free(later), pop(later), [m, 1]))) / sum(pop);
end

function T = finish_order(order, A, link_rank, K, pct)
% Names, and the GMF numbers that are new at each area
a = order.area_row;
m = height(order);
in = find(~isnan(link_rank));
in = in(:);                                                   % 0 by 1 when the only link meets no area, not 0 by 0
new = unique(table([link_rank(in); link_rank(in)], [K.gmf_a(in); K.gmf_b(in)], VariableNames=["rank", "gmf"]), "rows");
count = accumarray(new.rank, 1, [m, 1]);
lists = join_by(new.gmf, new.rank, m);
T = table(order.rank, A.name(a), A.number(a), A.population(a), order.status, order.links_to_clear, order.new_links, ...
    order.total_links, count, pct, lists, VariableNames=["rank", "area_name", "area_number", "population", "status", ...
    "links_to_clear", "new_links", "total_links", "new_gmf_numbers", "percent_outside_after", "gmf_numbers_to_move"]);
end

function T = moves(order, A, link_rank, hit, K, at, is_a, simulated)
% One row per link in the order it moves; no rank (it meets no area) goes last
L = height(K);
ends = ["A", "B"];
[~, i] = sortrows(table(isnan(link_rank), link_rank, K.study_link_id));
name = strings(L, 1);
number = NaN(L, 1);
pop = NaN(L, 1);
r = link_rank;
ok = ~isnan(r);
a = order.area_row(r(ok));
name(ok) = A.name(a);
number(ok) = A.number(a);
pop(ok) = A.population(a);
meets = false(L, 2);                                          % which ends' zones intersect that area
area_of = zeros(L, 1);
area_of(ok) = a;
z = find(area_of(at) > 0);
in = full(hit(sub2ind(size(hit), area_of(at(z)), z)));
meets(sub2ind([L 2], at(z(in)), 2 - is_a(z(in)))) = true;
note = strings(L, 1);
note(~any(simulated, 2)) = "not simulated";
note(ok & ~any(meets, 2)) = "moves with a link that shares its GMF number";
note(~ok & any(simulated, 2)) = "intersects no area";
T = table(r, name, number, pop, K.study_link_id, K.gmf_a, K.gmf_b, K.a_mhz, K.b_mhz, K.a_in_band, K.b_in_band, ...
    text_ends(meets, ends), text_ends(simulated, ends), note, K.shares_with, VariableNames= ...
    ["rank", "area_name", "area_number", "area_population", "study_link_id", "gmf_number_a", "gmf_number_b", "a_transmit_mhz", ...
    "b_transmit_mhz", "a_transmits_in_band", "b_transmits_in_band", "receivers_in_area", "receivers_simulated", "note", ...
    "shares_gmf_number_with"]);
T = T(i, :);
end

function s = text_ends(tf, ends)
s = strings(size(tf, 1), 1);
s(tf(:, 1)) = ends(1);
s(tf(:, 2)) = ends(2);
s(all(tf, 2)) = "A; B";
end

function s = names_by_zone(hit, A)
% "; "-joined area names for each zone, largest population first
[~, i] = sortrows([-A.population, A.number]);
name = A.name(i);
[a, z] = find(hit(i, :));
s = join_by(name(a), z, size(hit, 2));
end

function T = pairs(type, hit, A, tracts, people, share, label, heard, in_band)
[a, z] = find(hit);
a = a(:);
z = z(:);
i = sub2ind(size(hit), a, z);
covered = full(share(i));
if type == "urban area"
    covered(:) = NaN;                                         % urban areas go by centroid; there's no boundary here
end
T = table(label(z), heard(z), in_band(z), repmat(type, numel(a), 1), A.number(a), A.name(a), full(tracts(i)), full(people(i)), 100*covered, ...
    VariableNames=["data_label1", "gmf_number_heard", "hears_in_band", "area_type", "area_number", "area_name", "tracts_in_zone", ...
    "population_in_zone", "percent_of_area_in_zone"]);
end

function write_set(o)
% CSV files and the workbook, replacing an earlier run's
if ~isfolder(o.folder)
    mkdir(o.folder);
end
names = ["zone_areas", "zone_area_pairs", "urban_area_order", "pea_order", "urban_area_moves", "pea_moves", "day1_peas", ...
    "day1_urban_areas", "receivers_without_zone", "links_to_check", "summary"];
for f = names
    writetable(o.(f), fullfile(o.folder, f + ".csv"), QuoteStrings="all");
end
book = fullfile(o.folder, "clearing_lists.xlsx");
if isfile(book)
    delete(book);
end
short = @(T) T(T.status == "needs moves", :);
sheets = {"Summary", rows2vars(o.summary); "PEAs to clear", fit_cells(short(o.pea_order)); ...
    "Urban areas to clear", fit_cells(short(o.urban_area_order)); "Day 1 PEAs", o.day1_peas; "PEA moves", o.pea_moves; ...
    "Urban area moves", o.urban_area_moves; "Zones", fit_cells(o.zone_areas); "Links to check", o.links_to_check};
sheets{1, 2}.Properties.VariableNames = ["item", "value"];
for k = 1:size(sheets, 1)
    writetable(sheets{k, 2}, book, Sheet=sheets{k, 1});
end
end

function T = fit_cells(T)
% Excel holds 32,767 characters in a cell; point to the CSV instead of cutting
for v = string(T.Properties.VariableNames)
    if isstring(T.(v))
        T.(v)(strlength(T.(v)) > 32767) = "Too long for Excel: see the CSV file";
    end
end
end

function c = load_census()
% The three census_2020_dataset tiger2023 files, found on the path (setup_p2p_rev1)
names = ["Cascade_new_full_census_2023_UA.mat", "cell_urbanarea_census_data_2020_2023.mat", "cell_pea_census_data_2020_2023.mat"];
vars = ["new_full_census_2020", "cell_ua_census_data_2020", "cell_pea_census_data_2020"];
v = cell(1, 3);
for k = 1:3
    f = string(which(names(k)));
    if f == ""
        error("p2p:Part4Inputs", "Can't find %s (census_2020_dataset tiger2023; run setup_p2p_rev1).", names(k));
    end
    v{k} = load(f, vars(k)).(vars(k));
end
c = struct(tracts=v{1}, ua=v(2), pea=v(3));                   % v(2) is a 1-by-1 cell, so the field keeps the cell array
end

function p = full_path(p)
% Absolute path from MATLAB's current folder
f = java.io.File(char(p));
if ~f.isAbsolute()
    f = java.io.File(char(fullfile(pwd, p)));
end
p = string(f.getCanonicalPath());
end

function show(app, msg)
if isempty(app) || isnumeric(app)
    disp(msg);
else
    disp_TextArea_PastText(app, msg);
end
end
