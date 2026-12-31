function zones = s5_read_rev_zones_rev1(rev_folder, sim_number, zone_type, reliability, mitigation_dB, opts)
%S5_READ_REV_ZONES_REV1 Zones from part 2 rev16's zones files in a Rev folder (step 5).
%   zones = S5_READ_REV_ZONES_REV1(rev_folder, sim_number, zone_type,
%       reliability, mitigation_dB)
%     rev_folder     the Rev folder (cell_sim_data.mat and one folder per location)
%     sim_number     the run's sim number (file names <label>_ITM_<sim>_zones.mat)
%     zone_type      "convex", "radial", or "radial_unfilled" (part 2 without its fill of
%                    directions near the receiver)
%     reliability    one reliability, percent (for example 50)
%     mitigation_dB  one mitigation value, dB
%     empty_radius_m name-value, default 1000: a location whose row kept no
%                    points gets a circle of this radius around its site
%                    (cell_sim_data latitude and longitude; geodesic on
%                    WGS84, 360 points) (Nick, 2026-12-21: "Apply the 1km
%                    circle to any zone that is empty"); 0 keeps it empty
%   Returns a table with zone_id (the location's data_label1), polygon
%   ([lat lon]), and circle_1km (true where the circle stands in for an
%   empty zone), one row per location in cell_sim_data order.
%   The caller picks the zone type, reliability, and mitigation; nothing is
%   assumed.
%
%   Errors: p2p:Step5Inputs (no cell_sim_data.mat or data_label1 column, a
%   missing zones file, no row for the reliability and mitigation, or an
%   empty zone with no latitude and longitude column).
%
%   Built-ins: load, matches, and logical indexing on part 2's zones table;
%   scircle1 with wgs84Ellipsoid for the circle.

arguments
    rev_folder (1, 1) string {mustBeFolder}
    sim_number (1, 1) double
    zone_type (1, 1) string {mustBeMember(zone_type, ["convex", "radial", "radial_unfilled"])}
    reliability (1, 1) double
    mitigation_dB (1, 1) double
    opts.empty_radius_m (1, 1) double {mustBeNonnegative} = 1000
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
header = string(csd(1, :));
polys = cell(numel(labels), 1);
circle = false(numel(labels), 1);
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
        % ASSUMPTION: a receiver with no kept point gets a circle, 1 km in radius by default
        if opts.empty_radius_m > 0
            ll = matches(header, ["latitude", "longitude"]);
            if nnz(ll) ~= 2
                error("p2p:Step5Inputs", "%s has an empty zone, and cell_sim_data has no latitude and longitude for its circle.", labels(k));
            end
            [clat, clon] = scircle1(csd{k + 1, header == "latitude"}, csd{k + 1, header == "longitude"}, ...
                opts.empty_radius_m, [], wgs84Ellipsoid("m"), "degrees", 360);
            p = [clat, clon];
            circle(k) = true;
        end
    end
    polys{k} = p;
end
if ~isempty(missing)
    error("p2p:Step5Inputs", "%d location(s) have no part 2 zones file (run part 2 first).", numel(missing));
end
zones = table(labels, polys, circle, VariableNames=["zone_id", "polygon", "circle_1km"]);
end
