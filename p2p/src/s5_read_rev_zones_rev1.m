function zones = s5_read_rev_zones_rev1(rev_folder, sim_number, zone_type, reliability, mitigation_dB)
%S5_READ_REV_ZONES_REV1 Zones from part 2 rev16's zones files in a Rev folder (step 5).
%   zones = S5_READ_REV_ZONES_REV1(rev_folder, sim_number, zone_type,
%       reliability, mitigation_dB)
%     rev_folder     the Rev folder (cell_sim_data.mat and one folder per location)
%     sim_number     the run's sim number (file names <label>_ITM_<sim>_zones.mat)
%     zone_type      "convex" or "radial"
%     reliability    one reliability, percent (for example 50)
%     mitigation_dB  one mitigation value, dB
%   Returns a table with zone_id (the location's data_label1) and polygon
%   ([lat lon]), one row per location in cell_sim_data order. A location
%   whose row kept no points has an empty polygon and stays in the table.
%   The caller picks the zone type, reliability, and mitigation; nothing is
%   assumed.
%
%   Errors: p2p:Step5Inputs (no cell_sim_data.mat or data_label1 column, a
%   missing zones file, or no row for the reliability and mitigation).
%
%   Built-ins: load, matches, and logical indexing on part 2's zones table.

arguments
    rev_folder (1, 1) string {mustBeFolder}
    sim_number (1, 1) double
    zone_type (1, 1) string {mustBeMember(zone_type, ["convex", "radial"])}
    reliability (1, 1) double
    mitigation_dB (1, 1) double
end
csd_file = fullfile(rev_folder, "cell_sim_data.mat");
if ~isfile(csd_file)
    error("p2p:Step5Inputs", "No cell_sim_data.mat in %s.", rev_folder);
end
csd = load(csd_file, "cell_sim_data").cell_sim_data;
col = find(matches(string(csd(1, :)), "data_label1"));
if isempty(col)
    error("p2p:Step5Inputs", "cell_sim_data has no data_label1 column.");
end
labels = string(csd(2:end, col));
polys = cell(numel(labels), 1);
missing = strings(0, 1);
for k = 1:numel(labels)
    f = fullfile(rev_folder, labels(k), labels(k) + "_ITM_" + sim_number + "_zones.mat");
    if ~isfile(f)
        missing(end + 1) = labels(k); %#ok<AGROW> error path only
        continue
    end
    z = load(f, "zones").zones;
    row = find(abs(z.reliability - reliability) < 1e-9 & abs(z.mitigation_dB - mitigation_dB) < 1e-9);
    if numel(row) ~= 1
        error("p2p:Step5Inputs", "%s: %d zone rows at %g%% reliability and %g dB mitigation (expected 1).", ...
            labels(k), numel(row), reliability, mitigation_dB);
    end
    p = z.(zone_type){row};
    if z.n_kept(row) == 0 || isempty(p)
        p = zeros(0, 2);
    end
    polys{k} = p;
end
if ~isempty(missing)
    error("p2p:Step5Inputs", "%d location(s) have no part 2 zones file (run part 2 first).", numel(missing));
end
zones = table(labels, polys, VariableNames=["zone_id", "polygon"]);
end
