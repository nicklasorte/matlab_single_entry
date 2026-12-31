function t = s5_encumbrance_tables_rev1(tract_zone, zone_ids, census)
%S5_ENCUMBRANCE_TABLES_REV1 Zone, tract, urban area, PEA, and run tables from tract_zone (step 5).
%   t = S5_ENCUMBRANCE_TABLES_REV1(tract_zone, zone_ids, census)
%     tract_zone  sparse logical, tracts by zones (s5_tract_zone_rev1)
%     zone_ids    zone IDs, one per column of tract_zone, unique
%     census      struct with
%                   tracts  the tract array (census_2020_dataset
%                           new_full_census_2020): 1 geo ID, 2 lat, 3 lon,
%                           4 population, 5 urban area code, 6 PEA number
%                   ua      cell_ua_census_data_2020: 1 name, 2 UACE,
%                           4 population, 6 member geo IDs, 7 their populations
%                   pea     cell_pea_census_data_2020: 1 name, 2 number,
%                           4 population, 6 member geo IDs, 7 their populations
%   Returns a struct of tables:
%     zone        zone_id, tracts, population, population_exclusive
%     tract       covered tracts only: tract_geoid, centroid_lat,
%                 centroid_lon, population, zone_count, zone_ids (";"),
%                 ua_number, pea_number
%     urban_area  ua_name, ua_number, population, encumbered_population,
%                 exclusive_population, overlap_population,
%                 encumbered_fraction, zone_ids
%     pea         the same with pea_name and pea_number
%     summary     one row: total, encumbered, exclusive, overlap, and
%                 uncovered population, zones, tracts_covered
%   A tract is encumbered when its center is in one zone or more (the old
%   rule in sub_pop_geo_pea_ua2023_rev10: the old "xor" part is exclusive,
%   the "overlap" part is two or more zones). Urban areas count whole member
%   tracts from columns 6 and 7 (Nick, 2026-12-21: tract rule, not the
%   block-group pieces in columns 10 to 14).
%
%   Errors: p2p:Step5Inputs (sizes, duplicate zone or tract IDs),
%   p2p:Step5Coverage (an urban area or PEA member tract not in the tract
%   array, which would otherwise drop its population silently).
%
%   Built-ins: ismember for the member lookup, accumarray-free sums through
%   sparse matrix products, join and strjoin for the ID lists.

arguments
    tract_zone (:, :) {mustBeA(tract_zone, "logical")}
    zone_ids (:, 1) string
    census (1, 1) struct
end
tracts = census.tracts;
[n, z] = size(tract_zone);
if size(tracts, 1) ~= n || numel(zone_ids) ~= z
    error("p2p:Step5Inputs", "tract_zone is %d by %d but there are %d tracts and %d zone IDs.", ...
        n, z, size(tracts, 1), numel(zone_ids));
end
if numel(unique(zone_ids)) ~= z
    error("p2p:Step5Inputs", "Zone IDs must be unique.");
end
geo = tracts(:, 1);
if numel(unique(geo)) ~= n
    error("p2p:Step5Inputs", "The tract array has repeated geo IDs.");
end
pop = tracts(:, 4);
tz = sparse(tract_zone);
count = full(sum(tz, 2));
one = count == 1;
ids = tract_zone_ids(tz, zone_ids);

% Zones
zone = table(zone_ids, full(sum(tz, 1)).', full(tz.' * pop), full(tz.' * (pop .* one)), ...
    VariableNames=["zone_id", "tracts", "population", "population_exclusive"]);

% Covered tracts
c = count > 0;
tract = table(geo(c), tracts(c, 2), tracts(c, 3), pop(c), count(c), ids(c), tracts(c, 5), tracts(c, 6), ...
    VariableNames=["tract_geoid", "centroid_lat", "centroid_lon", "population", "zone_count", "zone_ids", ...
    "ua_number", "pea_number"]);

% Urban areas and PEAs
urban_area = group_table(census.ua, "ua", geo, tz, count, zone_ids);
pea = group_table(census.pea, "pea", geo, tz, count, zone_ids);

% Whole run
summary = table(sum(pop), sum(pop(c)), sum(pop(one)), sum(pop(count >= 2)), sum(pop(~c)), z, nnz(c), ...
    VariableNames=["total_population", "encumbered_population", "exclusive_population", ...
    "overlap_population", "uncovered_population", "zones", "tracts_covered"]);

t = struct(zone=zone, tract=tract, urban_area=urban_area, pea=pea, summary=summary);
end

function ids = tract_zone_ids(tz, zone_ids)
% ";"-joined zone IDs per tract, in zone order
[r, k] = find(tz);
ids = strings(size(tz, 1), 1);
[r, order] = sort(r);
k = k(order);
if isempty(r)
    return
end
[u, first] = unique(r, "stable");
last = [first(2:end) - 1; numel(r)];
for m = 1:numel(u)
    ids(u(m)) = strjoin(zone_ids(k(first(m):last(m))), ";");
end
end

function g = group_table(cells, prefix, geo, tz, count, zone_ids)
% One row per urban area or PEA, from its member tracts (columns 6 and 7)
m = size(cells, 1);
enc = zeros(m, 1);
exc = zeros(m, 1);
ovl = zeros(m, 1);
zids = strings(m, 1);
for k = 1:m
    members = cells{k, 6}(:);
    mpop = cells{k, 7}(:);
    [found, loc] = ismember(members, geo);
    if ~all(found)
        error("p2p:Step5Coverage", "%s row %d (%s) has %d member tract(s) not in the tract array.", ...
            upper(prefix), k, string(cells{k, 1}), nnz(~found));
    end
    cnt = count(loc);
    enc(k) = sum(mpop(cnt > 0));
    exc(k) = sum(mpop(cnt == 1));
    ovl(k) = sum(mpop(cnt >= 2));
    zids(k) = strjoin(zone_ids(any(tz(loc, :), 1)), ";");
end
% OUTPUT: people in tracts whose centroid is in a zone, for each area. A tract in several zones
% counts once
total = cell2mat(cells(:, 4));
frac = enc ./ total;
g = table(string(cells(:, 1)), cell2mat(cells(:, 2)), total, enc, exc, ovl, frac, zids, ...
    VariableNames=[prefix + "_name", prefix + "_number", "population", "encumbered_population", ...
    "exclusive_population", "overlap_population", "encumbered_fraction", "zone_ids"]);
end
