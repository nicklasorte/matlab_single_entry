function out = part7_encumbrance_workbook_rev1(app, rev_folders, links, opts)
%PART7_ENCUMBRANCE_WORKBOOK_REV1 Excel workbook of the links over each census tract, urban area, and PEA.
%   out = PART7_ENCUMBRANCE_WORKBOOK_REV1([], rev_folders, links, zone_type="radial",
%       reliability=50, mitigation_dB=0)
%   Runs after part 2 and only reads the Rev folders. The workbook is the input to the
%   optimization of the order in which the links move.
%     rev_folders  one Rev folder, or the list that together holds the run
%     links        the links table (read_p2p_links_rev1)
%
%   Rules
%     - A zone encumbers a census tract when it holds the tract's center point
%       (tract_test center, as part 4), or when it overlaps the tract at all (boundary)
%     - A zone encumbers an urban area when it overlaps the area's boundary at all (ua_test
%       boundary; Nick, 2026-12-30), or when it holds the center of at least one of its
%       tracts (center, as part 4). With boundary, urban areas that no tract is
%       assigned to have a row too
%     - A zone encumbers a PEA when it overlaps the PEA's area at all. So a PEA can
%       have links that none of its tracts has
%     - A link encumbers what either of its receivers' zones does
%
%   Name-value options
%     zone_type, reliability, mitigation_dB  required; every combination is made.
%                  zone_type is "radial", "radial_unfilled", or "convex"
%     out_folder   default <first Rev folder>_part7, one subfolder for each
%                  combination, <type>_<rel>pct_<miti>dB
%     ua_test      "boundary" (default) or "center"
%     tract_test   "center" (default) or "boundary". The slower one: about 85,000 shapes
%     max_rx_freq_mhz  the run's limit on receive frequency, to say why an end has no zone
%     census       struct with tracts, ua, pea, and the boundaries (tests)
%     band_mhz     [7125 7400], for the links' center-frequency columns
%     source       text for the Read me sheet: the links file and code version
%     tf_maps      true draws the two maps below
%
%   Files in each subfolder: encumbrance.xlsx, and each sheet as a CSV file
%     Census tracts  one row per tract, every tract in the census file: geo_id (11
%                    digits, as text), latitude, longitude, population, pea_number,
%                    urban_area_number, and the link columns below
%     Urban areas    one row per urban area, most populated first
%     PEAs           one row per PEA, most populated first
%     Links          one row per workbook link: its GMF numbers, the links that share
%                    one and so move with it, and how many tracts, urban areas, and
%                    PEAs it encumbers
%     Read me        what each sheet and column means, the settings, and the totals
%   Share columns of urban areas and PEAs (last), and of tracts with tract_test boundary
%   (land only; NaN with no boundary), 0 to 1
%     land_encumbered    share of the area inside any zone
%     people_encumbered  share of its people whose tract center (PEAs) or block point (urban
%                        areas) is inside any zone
%   Link columns
%     links              links that encumber the area
%     link_gmf_numbers   one entry per link, "A / B", with "; " between links: the GMF
%                        numbers of its transmitters at ends A and B, since both ends
%                        move. "(none)" stands for a number with no digit in it
%     study_link_ids     the same links, in the same order
%     links_to_move      links, plus those below: part 4's links_to_clear
%     also_move_gmf_numbers, also_move_study_link_ids   links that don't encumber the
%                        area but share a GMF number with one that does, so they move too
%   links_by_area.xlsx, in the same subfolder, is the simple version for people: one row per
%   area with its name and centroid, and one list of links (p7_simple_links_rev1). The
%   optimizer reads encumbrance.xlsx.
%   most_PEAs_link_map_PEAs.png and most_PEAs_link_map_urban_areas.png show the zone of the
%   link over the most PEAs (p7_link_maps_rev1). The urban area boundaries are downloaded
%   from the Census Bureau once, to out_folder. A failed map is a warning, p2p:Part7Map.
%   A cell over Excel's 32,767 characters points to the CSV file. The files hold GMF
%   numbers: keep them private.
%
%   Returns a struct array, one per combination: tracts, urban_areas, peas, links,
%   summary, read_me, folder, maps. comparison.csv in out_folder has every summary.
%
%   Errors: p2p:Part7Inputs, and those of p4_link_table_rev1 and s5_read_rev_zones_rev2.
%
%   Built-ins: sparse products, find, sortrows, compose, writetable. The zone tests are
%   part 4's (s5_tract_zone_rev1, p4_members_in_zone_rev1, p4_zone_overlap_rev1).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folders (:, 1) string {mustBeFolder, mustBeNonempty}
    links table
    opts.zone_type (1, :) string {mustBeMember(opts.zone_type, ["convex", "radial", "radial_unfilled"]), mustBeNonempty}
    opts.reliability (1, :) double {mustBeNonempty}
    opts.mitigation_dB (1, :) double {mustBeNonempty}
    opts.out_folder (1, 1) string = ""
    opts.census struct = struct([])
    opts.band_mhz (1, 2) double = [7125 7400]
    opts.source (1, 1) string = ""
    opts.tf_maps (1, 1) logical = true
    opts.ua_test (1, 1) string {mustBeMember(opts.ua_test, ["boundary", "center"])} = "boundary"
    opts.tract_test (1, 1) string {mustBeMember(opts.tract_test, ["center", "boundary"])} = "center"
    opts.max_rx_freq_mhz (1, 1) double = NaN
end
if ~all(isfield(opts, ["zone_type", "reliability", "mitigation_dB"]))
    error("p2p:Part7Inputs", "Set zone_type, reliability, and mitigation_dB.");
end
rev_folders = strip(rev_folders, "right", filesep);
if opts.out_folder == ""
    opts.out_folder = rev_folders(1) + "_part7";
end
if any(startsWith(full_path(opts.out_folder) + filesep, arrayfun(@full_path, rev_folders) + filesep))
    error("p2p:Part7Inputs", "out_folder can't be inside a Rev folder: every subfolder there is read as a site.");
end
K = p4_link_table_rev1(links, opts.band_mhz);
if any(contains([K.gmf_a; K.gmf_b], [";", " / "]))
    error("p2p:Part7Inputs", "A GMF number holds "";"" or "" / "", which separate the numbers in the lists.");
end
c = opts.census;
if isempty(c)
    c = p4_load_census_rev1();
end
if numel(unique(c.tracts(:, 1))) ~= size(c.tracts, 1)
    error("p2p:Part7Inputs", "The tract array has repeated geo IDs.");
end

c = p7_boundaries_rev1(c, opts.tract_test == "boundary");

[t, r, m] = ndgrid(1:numel(opts.zone_type), 1:numel(opts.reliability), 1:numel(opts.mitigation_dB));
out = cell(numel(t), 1);
for k = 1:numel(t)                                            % a few combinations
    t0 = tic;
    type = opts.zone_type(t(k));
    rel = opts.reliability(r(k));
    miti = opts.mitigation_dB(m(k));
    zones = s5_read_rev_zones_rev2(rev_folders, type, rel, miti);
    o = one_set(zones, K, c, opts);
    o.summary = [table(type, rel, miti, VariableNames=["zone_type", "reliability", "mitigation_dB"]), o.summary];
    o.folder = fullfile(opts.out_folder, type + "_" + compose("%g", rel) + "pct_" + compose("%g", miti) + "dB");
    o.read_me = read_me(o, rev_folders, opts);
    write_set(o);
    p7_simple_links_rev1(o, c, fullfile(o.folder, "links_by_area.xlsx"), ua_test=opts.ua_test, tract_test=opts.tract_test, max_rx_freq_mhz=opts.max_rx_freq_mhz);
    o.maps = struct([]);
    if opts.tf_maps
        try                                                   % the workbooks are complete without the maps
            o.maps = p7_link_maps_rev1(o, c, zones, links, o.folder, ua_test=opts.ua_test, tract_test=opts.tract_test);
        catch err
            warning("p2p:Part7Map", "The workbooks are complete, but the maps failed: %s", err.message);
        end
    end
    s = o.summary;
    show(app, sprintf("Part 7, %s, %g%%, %g dB: links over %d of %d tracts, %d of %d urban areas, and %d of %d PEAs, %.0f s.", type, rel, miti, ...
        s.tracts_encumbered, s.tracts, s.urban_areas_encumbered, s.urban_areas, s.peas_encumbered, s.peas, toc(t0)));
    out{k} = o;
end
out = vertcat(out{:});
writetable(vertcat(out.summary), fullfile(opts.out_folder, "comparison.csv"), QuoteStrings="all");
end

% ------------------------------------------------------------------------
function o = one_set(zones, K, c, opts)
% Every table for one zone type, reliability, and mitigation
n = height(zones);
[found, at] = ismember(extractBefore(zones.zone_id, strlength(zones.zone_id) - 1), K.study_link_id);
if ~all(found)
    error("p2p:Part7Inputs", "%d receiver(s) have no row in the links table.", nnz(~found));
end
link_zone = sparse(1:n, at, 1, n, height(K));                 % zones by links
geo = c.tracts(:, 1);
pop = c.tracts(:, 4);
tz = s5_tract_zone_rev1(zones.polygon, c.tracts(:, 2), c.tracts(:, 3));
tract_by = tz;
% BRANCH: tract_test "boundary" counts a tract that a zone overlaps. "center" counts a tract whose
% centroid is in a zone
if opts.tract_test == "boundary"
    tract_by = p7_touch_rev1(zones.polygon, c.tract_boundary, tz);
end
% BRANCH: ua_test "boundary" counts an urban area that a zone overlaps. "center" needs the centroid
% of one of its tracts
if opts.ua_test == "boundary"
    ua = c.ua_boundary;
    ua_pop = 4;   % Column of the published 2020 population
    ua_by = p4_zone_overlap_rev1(zones.polygon, ua(:, 3)) > 0;
else
    ua = c.ua;
    ua_pop = 14;                                              % the published count
    ua_by = p4_members_in_zone_rev1(ua, geo, pop, tz) > 0;
end
pea_by = p4_zone_overlap_rev1(zones.polygon, c.pea(:, 3)) > 0;
% ASSUMPTION: a link encumbers an area when the zone of either of its receivers does
tract_hit = double(tract_by) * link_zone > 0;                 % areas by links, from either receiver
ua_hit = double(ua_by) * link_zone > 0;
pea_hit = double(pea_by) * link_zone > 0;

both = [K.gmf_a, K.gmf_b];
both(cellfun(@isempty, regexp(cellstr(both), "\d", "once"))) = "(none)";   % "", "N/A", and the like
txt = both(:, 1) + " / " + both(:, 2);
o.tracts = [table(compose("%011d", geo), c.tracts(:, 2), c.tracts(:, 3), pop, c.tracts(:, 6), c.tracts(:, 5), ...
    VariableNames=["geo_id", "latitude", "longitude", "population", "pea_number", "urban_area_number"]), lists(tract_hit, txt, K)];
o.urban_areas = area_rows(ua, ua_pop, "urban_area", ua_hit, txt, K);
o.peas = area_rows(c.pea, 4, "pea", pea_hit, txt, K);
in_any = any(tz, 2);
if opts.tract_test == "boundary"
    o.tracts.land_encumbered = p7_share_rev1(zones.polygon, c.tract_boundary, tract_by);
end
number = cell2mat(c.pea(:, 2));
o.peas = add_shares(o.peas, "pea_number", number, p7_share_rev1(zones.polygon, c.pea(:, 3), pea_by), ...
    sums(c.tracts(:, 6), pop .* in_any, number) ./ sums(c.tracts(:, 6), pop, number));
[~, at_b] = ismember(cell2mat(ua(:, 2)), cell2mat(c.ua_boundary(:, 2)));
B = c.ua_boundary(at_b, :);
in_points = vertcat(B{:, 6});
in_points = any(s5_tract_zone_rev1(zones.polygon, in_points(:, 1), in_points(:, 2)), 2);
of_ua = repelem((1:size(B, 1)).', cellfun(@numel, B(:, 7)));
people = vertcat(B{:, 7});
o.urban_areas = add_shares(o.urban_areas, "urban_area_number", cell2mat(ua(:, 2)), p7_share_rev1(zones.polygon, B(:, 3), ua_by), ...
    accumarray(of_ua, people .* in_points) ./ accumarray(of_ua, people));
o.links = table(K.study_link_id, K.gmf_a, K.gmf_b, K.shares_with, K.a_mhz, K.b_mhz, K.a_in_band, K.b_in_band, ...
    ends(K, zones, "_A"), ends(K, zones, "_B"), full(sum(link_zone, 1)).', full(sum(tract_hit, 1)).', full(pop.' * tract_hit).', full(sum(ua_hit, 1)).', full(sum(pea_hit, 1)).', ...
    ends(K, zones(zones.circle_1km, :), "_A"), ends(K, zones(zones.circle_1km, :), "_B"), ...
    VariableNames=["study_link_id", "gmf_number_a", "gmf_number_b", "shares_gmf_number_with", "a_transmit_mhz", "b_transmit_mhz", ...
    "a_center_in_band", "b_center_in_band", "a_receiver_simulated", "b_receiver_simulated", "receivers_simulated", "tracts", "people", "urban_areas", "peas", "a_zone_is_1km_circle", "b_zone_is_1km_circle"]);
any_of = @(T) nnz(T.links > 0);
o.summary = table(n, height(K), nnz(any(link_zone, 1)), nnz(o.links.peas > 0), height(o.tracts), any_of(o.tracts), ...
    height(o.urban_areas), any_of(o.urban_areas), height(o.peas), any_of(o.peas), VariableNames=["receivers", "links_in_workbook", ...
    "links_simulated", "links_over_a_pea", "tracts", "tracts_encumbered", "urban_areas", "urban_areas_encumbered", "peas", "peas_encumbered"]);
end

function tf = ends(K, zones, side)
% True for the links whose receiver at this end is in the table of zones
tf = ismember(K.study_link_id + side, zones.zone_id);
end

function s = sums(key, value, number)
% Sum of value for each number; a tract with no PEA counts for none
[found, at] = ismember(key, number);
s = accumarray(at(found), value(found), [numel(number), 1]);
end

function T = add_shares(T, key, number, land, people)
% Add the share of land and of people in a zone, 0 to 1
[~, at] = ismember(T.(key), number);
T.land_encumbered = full(land(at));
T.people_encumbered = full(people(at));
end

function T = area_rows(cells, pop_col, kind, hit, txt, K)
% One row per area, most populated first
T = table(cell2mat(cells(:, 2)), string(cells(:, 1)), cell2mat(cells(:, pop_col)), VariableNames=[kind + "_number", kind + "_name", "population"]);
[T, i] = sortrows(T, [3 1], ["descend", "ascend"]);
T = [T, lists(hit(i, :), txt, K)];
end

function T = lists(hit, txt, K)
% The links of each row of hit, in the workbook's order, and those that move with them
in_group = sparse(1:height(K), K.group, 1);
extra = double(double(hit) * in_group > 0) * in_group.' > 0 & ~hit;
[gmf, id] = joined(hit, txt, K);
[more_gmf, more_id] = joined(extra, txt, K);
n = full(sum(hit, 2));
T = table(n, gmf, id, n + full(sum(extra, 2)), more_gmf, more_id, VariableNames=["links", "link_gmf_numbers", "study_link_ids", ...
    "links_to_move", "also_move_gmf_numbers", "also_move_study_link_ids"]);
end

function [gmf, id] = joined(hit, txt, K)
% "; "-joined GMF numbers and link IDs for each area
[l, a] = find(hit.');
gmf = p4_join_by_rev1(txt(l), a, size(hit, 1));
id = p4_join_by_rev1(K.study_link_id(l), a, size(hit, 1));
end

function T = read_me(o, rev_folders, opts)
% The Read me sheet: what each column means
[~, name, ext] = fileparts(rev_folders);
band = compose("%g-%g MHz", opts.band_mhz);
T = [ ...
    "Status", "DRAFT//PRE-DECISIONAL. Holds GMF numbers: keep it private."
    "Made", string(datetime("now", Format="yyyy-MM-dd HH:mm")) + " by part7_encumbrance_workbook_rev1"
    "Source", opts.source
    "Rev folders", strjoin(name + ext, ", ")
    "Link", "One row of the links workbook. Both ends move. A link encumbers what the zone of either of its receivers does."
    "Census tracts", tract_rule(opts) + " Latitude and longitude are in degrees. Every tract in the census file has a row, including Puerto Rico and the territories."
    "Urban areas", ua_rule(opts) + " Population is the published 2020 count, not the sum of the tracts."
    "PEAs", "Encumbered when a zone overlaps the PEA at all, so a PEA can have links that none of its tracts has. Population is the sum of its tracts."
    "links, link_gmf_numbers, study_link_ids", "The links that encumber the area. Each link_gmf_numbers entry is one link, A / B: the GMF number of the transmitter at each end. (none) means no usable number."
    "land_encumbered, people_encumbered", "Share, 0 to 1, of the area's land, and of its people, inside any zone. Tracts have only land, and only with the boundary rule. People are counted at tract centers for PEAs, and at the points of their block groups for urban areas."
    "links_to_move", "The links to move to clear the area: links, plus those in the also_move columns."
    "also_move_gmf_numbers, also_move_study_link_ids", "Links that don't encumber the area but share a GMF number with one that does, so they move too."
    "a_center_in_band, b_center_in_band", "1 when a center frequency of that end's transmitter is in " + band + ". A link with 0 in both can still encumber areas, so don't filter on these."
    "a_receiver_simulated, b_receiver_simulated", "1 when the receiver at that end was in the run, so it has a zone."
    "receivers_simulated", "How many of the link's two receivers were in the run. 0 means that nothing is known about the link's zones."
    "people", "2020 population of the tracts the link encumbers. Whole tracts, so more people than its zone holds when the tract rule is the boundary."
    "a_zone_is_1km_circle, b_zone_is_1km_circle", "1 when the receiver was simulated and no cell site would interfere with it. A 1 km circle around it stands in for its zone."];
s = o.summary;
v = string(s.Properties.VariableNames).';
T = array2table([T; v, string(table2cell(s)).'], VariableNames=["item", "meaning"]);
end

function s = tract_rule(opts)
% The test for a census tract, in words
s = "Encumbered when a zone holds the tract's centroid (the Census Bureau's internal point).";
if opts.tract_test == "boundary"
    s = "Encumbered when a zone overlaps the tract at all (Census Bureau boundaries, 1:500,000), or holds its centroid. A tract that is all water has no boundary, so only its centroid counts.";
end
end

function s = ua_rule(opts)
% The test for an urban area, in words
s = "Encumbered when a zone holds the centroid of at least one of its tracts.";
if opts.ua_test == "boundary"
    s = "Encumbered when a zone overlaps the urban area at all (Census Bureau boundaries, TIGER/Line 2023).";
end
end

function write_set(o)
% Write the workbook and the CSV files, and replace those of an earlier run
if ~isfolder(o.folder)
    mkdir(o.folder);
end
names = ["tracts", "urban_areas", "peas", "links"];
sheets = ["Census tracts", "Urban areas", "PEAs", "Links"];
for f = names                                                 % the CSV files first: they're complete whatever Excel holds
    writetable(o.(f), fullfile(o.folder, "encumbrance_" + f + ".csv"), QuoteStrings="all");
end
book = fullfile(o.folder, "encumbrance.xlsx");
if isfile(book)
    delete(book);
end
for k = 1:numel(names)
    writetable(fit_cells(o.(names(k)), names(k)), book, Sheet=sheets(k), AutoFitWidth=false);   % long lists would pass Excel's widest column
end
writetable(o.read_me, book, Sheet="Read me", AutoFitWidth=false);
end

function T = fit_cells(T, name)
% Excel holds 32,767 characters in a cell; point to the CSV instead of cutting
for v = string(T.Properties.VariableNames)
    if isstring(T.(v))
        long = strlength(T.(v)) > 32767;
        if any(long)
            warning("p2p:Part7Cell", "%d cell(s) of %s are too long for Excel; encumbrance_%s.csv has them.", nnz(long), v, name);
            T.(v)(long) = "Too long for Excel: see the CSV file";
        end
    end
end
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
% Show a message in the app, or in the Command Window
if isempty(app) || isnumeric(app)
    disp(msg);
else
    disp_TextArea_PastText(app, msg);
end
end
