function zones = s5_read_rev_zones_rev2(rev_folders, zone_type, reliability, mitigation_dB, opts)
%S5_READ_REV_ZONES_REV2 Zones from part 2's files in one or more Rev folders.
%   zones = S5_READ_REV_ZONES_REV2(rev_folders, zone_type, reliability, mitigation_dB)
%   As rev1, but a run can be split over Rev folders, for example when failed
%   sites were run again in a new one. Each folder is named Rev<number>; the
%   number is in its file names, so it isn't an input.
%     rev_folders    one folder, or a list
%     zone_type      "convex" or "radial"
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
%   Built-ins: ismember, isequaln, scircle1 with wgs84Ellipsoid.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folders (:, 1) string {mustBeFolder, mustBeNonempty}
    zone_type (1, 1) string {mustBeMember(zone_type, ["convex", "radial"])}
    reliability (1, 1) double
    mitigation_dB (1, 1) double
    opts.empty_radius_m (1, 1) double {mustBeNonnegative} = 1000
end
rev_folders = strip(rev_folders, "right", filesep);
F = numel(rev_folders);
rows = table(strings(0, 1), zeros(0, 1), zeros(0, 1), VariableNames=["label", "latitude", "longitude"]);
kept = cell(0, 2);                                            % header and row of each receiver, to compare folders
files = strings(0, F);
for f = 1:F                                                   % a few folders
    [~, name] = fileparts(rev_folders(f));
    sim = str2double(extractAfter(name, "Rev"));
    file = fullfile(rev_folders(f), "cell_sim_data.mat");
    if ~startsWith(name, "Rev") || ~isfinite(sim) || ~isfile(file)
        error("p2p:Step5Inputs", "%s isn't a Rev<number> folder with cell_sim_data.mat.", rev_folders(f));
    end
    csd = load(file, "cell_sim_data").cell_sim_data;
    header = string(csd(1, :));
    [ok, col] = ismember(["data_label1", "latitude", "longitude"], header);
    if ~all(ok)
        error("p2p:Step5Inputs", "cell_sim_data in %s needs data_label1, latitude, and longitude.", rev_folders(f));
    end
    label = string(csd(2:end, col(1)));
    if numel(unique(label)) ~= numel(label)
        error("p2p:Step5Inputs", "cell_sim_data in %s lists a receiver more than once.", rev_folders(f));
    end
    [again, at] = ismember(label, rows.label);
    for k = find(again).'                                     % normally the few that were run again
        [~, a, b] = intersect(kept{at(k), 1}, header);
        if ~isequaln(kept{at(k), 2}(a), csd(k + 1, b))
            error("p2p:Step5Inputs", "A receiver is in two Rev folders with different settings (row %d of %s).", k, rev_folders(f));
        end
    end
    new = find(~again);
    rows = [rows; table(label(new), cell2mat(csd(new + 1, col(2))), cell2mat(csd(new + 1, col(3))), ...
        VariableNames=rows.Properties.VariableNames)]; %#ok<AGROW>
    kept = [kept; repmat({header}, numel(new), 1), num2cell(csd(new + 1, :), 2)]; %#ok<AGROW>
    files(end + 1:height(rows), :) = "";
    [~, at] = ismember(label, rows.label);
    files(at, f) = fullfile(rev_folders(f), label, label + "_ITM_" + sim + "_zones.mat");
end
have = isfile(files) & files ~= "";
count = sum(have, 2);
if any(count ~= 1)
    error("p2p:Step5Inputs", "%d receiver(s) have no part 2 zones file (run part 2 first), and %d have one in two folders.", ...
        nnz(count == 0), nnz(count > 1));
end
n = height(rows);
[~, source] = max(have, [], 2);
polygon = cell(n, 1);
circle_1km = false(n, 1);
for k = 1:n                                                   % one file each
    z = load(files(k, source(k)), "zones").zones;
    row = find(abs(z.reliability - reliability) < 1e-9 & abs(z.mitigation_dB - mitigation_dB) < 1e-9);
    if numel(row) ~= 1
        error("p2p:Step5Inputs", "%s: %d zone rows at %g%% reliability and %g dB mitigation (expected 1).", ...
            rows.label(k), numel(row), reliability, mitigation_dB);
    end
    p = z.(zone_type){row};
    if z.n_kept(row) == 0 || isempty(p)
        p = zeros(0, 2);
        if opts.empty_radius_m > 0
            [lat, lon] = scircle1(rows.latitude(k), rows.longitude(k), opts.empty_radius_m, [], wgs84Ellipsoid("m"), "degrees", 360);
            p = [lat, lon];
            circle_1km(k) = true;
        end
    end
    polygon{k} = p;
end
zones = table(rows.label, polygon, circle_1km, rev_folders(source), ...
    VariableNames=["zone_id", "polygon", "circle_1km", "source_folder"]);
end
