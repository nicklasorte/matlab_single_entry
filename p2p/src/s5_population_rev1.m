function out = s5_population_rev1(app, zones, out_folder, opts)
%S5_POPULATION_REV1 Step 5: population, urban area, and PEA encumbrance of a set of zones.
%   out = S5_POPULATION_REV1(app, zones, out_folder)
%   out = S5_POPULATION_REV1(app, zones, out_folder, census=c)
%     app         App Designer handle, or [] for headless runs
%     zones       table with zone_id and polygon ([lat lon]), from
%                 s5_read_kml_zones_rev1 or s5_read_rev_zones_rev1
%     out_folder  folder for the CSV files (created if missing)
%     census      optional struct with tracts, ua, pea (see
%                 s5_encumbrance_tables_rev1). By default the three
%                 census_2020_dataset tiger2023 files are found on the path.
%   Writes zone_population.csv, tract_encumbrance.csv,
%   urban_area_encumbrance.csv, pea_encumbrance.csv, and
%   encumbrance_summary.csv, and returns the tables as a struct.
%
%   A tract counts as covered when its center is inside a zone (the old
%   rule); urban areas count whole tracts. Outputs are study data: they go
%   in the Rev folder, never in a repo.
%
%   Errors: p2p:Step5Inputs (zones table columns, census files not found),
%   plus those of the helpers.
%
%   Built-ins: load, writetable; the work is in s5_tract_zone_rev1 and
%   s5_encumbrance_tables_rev1.

arguments
    app
    zones table
    out_folder (1, 1) string
    opts.census struct = struct([])
end
if ~all(ismember(["zone_id", "polygon"], string(zones.Properties.VariableNames)))
    error("p2p:Step5Inputs", "zones needs zone_id and polygon columns.");
end
census = opts.census;
if isempty(census)
    census = load_census();
end
t0 = tic;
tz = s5_tract_zone_rev1(zones.polygon, census.tracts(:, 2), census.tracts(:, 3));
out = s5_encumbrance_tables_rev1(tz, string(zones.zone_id), census);
if ismember("circle_1km", string(zones.Properties.VariableNames))
    out.zone.circle_1km = zones.circle_1km;          % the zone is the 1 km circle around an empty site
end
if ~isfolder(out_folder)
    mkdir(out_folder);
end
writetable(out.zone, fullfile(out_folder, "zone_population.csv"));
writetable(out.tract, fullfile(out_folder, "tract_encumbrance.csv"));
writetable(out.urban_area, fullfile(out_folder, "urban_area_encumbrance.csv"));
writetable(out.pea, fullfile(out_folder, "pea_encumbrance.csv"));
writetable(out.summary, fullfile(out_folder, "encumbrance_summary.csv"));
show(app, sprintf("Step 5: %d zones, %d tracts covered, %.1f s.", height(zones), out.summary.tracts_covered, toc(t0)));
end

function c = load_census()
% The three census_2020_dataset tiger2023 files, found on the path (setup_p2p_rev1)
names = ["Cascade_new_full_census_2023_UA.mat", "cell_urbanarea_census_data_2020_2023.mat", ...
    "cell_pea_census_data_2020_2023.mat"];
vars = ["new_full_census_2020", "cell_ua_census_data_2020", "cell_pea_census_data_2020"];
v = cell(1, 3);
for k = 1:3
    f = string(which(names(k)));
    if f == "" || ~isfile(f)
        error("p2p:Step5Inputs", "Can't find %s (census_2020_dataset tiger2023; run setup_p2p_rev1).", names(k));
    end
    v{k} = load(f, vars(k)).(vars(k));
end
c = struct(tracts=v{1}, ua=v(2), pea=v(3));   % v(2) is a 1-by-1 cell, so the field keeps the whole cell array
end

function show(app, msg)
% Show a message in the app, or in the Command Window without one
if isempty(app)
    disp(msg);
else
    disp_TextArea_PastText(app, msg);
end
end
