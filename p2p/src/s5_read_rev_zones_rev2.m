function zones = s5_read_rev_zones_rev2(rev_folders, zone_type, reliability, mitigation_dB, opts)
%S5_READ_REV_ZONES_REV2 Zones from part 2's files in one or more Rev folders.
%   zones = S5_READ_REV_ZONES_REV2(rev_folders, zone_type, reliability, mitigation_dB)
%   As rev1, but a run can be split over Rev folders, for example when failed
%   sites were run again in a new one. Each folder is named Rev<number>; the
%   number is in its file names, so it isn't an input.
%     rev_folders    one folder, or a list
%     zone_type      "convex", "radial", or "radial_unfilled" (part 2 without its fill of
%                    directions near the receiver)
%     reliability    percent; mitigation_dB in dB
%     empty_radius_m name-value, default 1000: the circle that stands in for an
%                    empty zone, as in rev1
%   The receivers are all those in any folder's cell_sim_data. Each is read from
%   the folder that has its zones file.
%   Returns a table: zone_id, polygon, circle_1km (as rev1), and source_folder.
%
%   Errors: p2p:Step5Inputs, for rev1's reasons, and for a receiver with a zones
%   file in no folder or in two, or listed in two folders with different values
%   in the columns that both have.
%
%   Built-ins: scircle1 with wgs84Ellipsoid.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folders (:, 1) string {mustBeFolder, mustBeNonempty}
    zone_type (1, 1) string {mustBeMember(zone_type, ["convex", "radial", "radial_unfilled"])}
    reliability (1, 1) double
    mitigation_dB (1, 1) double
    opts.empty_radius_m (1, 1) double {mustBeNonnegative} = 1000
end
rows = p2p_rev_receivers_rev1(rev_folders, "zones");
n = height(rows);
polygon = cell(n, 1);
circle_1km = false(n, 1);
for k = 1:n                                                   % one file each
    z = load(rows.file(k), "zones").zones;
    row = find(abs(z.reliability - reliability) < 1e-9 & abs(z.mitigation_dB - mitigation_dB) < 1e-9);
    if numel(row) ~= 1
        error("p2p:Step5Inputs", "%s: %d zone rows at %g%% reliability and %g dB mitigation (expected 1).", ...
            rows.label(k), numel(row), reliability, mitigation_dB);
    end
    if ~ismember(zone_type, string(z.Properties.VariableNames))
        error("p2p:Step5Inputs", "%s has no %s zone: run part 2 again with this code.", rows.label(k), zone_type);
    end
    p = z.(zone_type){row};
    if z.n_kept(row) == 0 || isempty(p)
        p = zeros(0, 2);
        % ASSUMPTION: a receiver with no kept point gets a circle, 1 km in radius by default
        if opts.empty_radius_m > 0
            [lat, lon] = scircle1(rows.latitude(k), rows.longitude(k), opts.empty_radius_m, [], wgs84Ellipsoid("m"), "degrees", 360);
            p = [lat, lon];
            circle_1km(k) = true;
        end
    end
    polygon{k} = p;
end
zones = table(rows.label, polygon, circle_1km, rows.rev_folder, ...
    VariableNames=["zone_id", "polygon", "circle_1km", "source_folder"]);
end
