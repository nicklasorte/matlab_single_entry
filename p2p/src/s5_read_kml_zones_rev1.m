function zones = s5_read_kml_zones_rev1(folder)
%S5_READ_KML_ZONES_REV1 Zones from a folder of KML files (step 5).
%   zones = S5_READ_KML_ZONES_REV1(folder)
%   Reads every *.kml file in folder (not subfolders) with readgeotable and
%   returns a table with zone_id (string) and polygon (cell of [lat lon],
%   rings separated by a NaN row), one row per polygon placemark. A file with
%   one placemark gives one zone named after the file; a file with several
%   gives one zone per placemark, named by the placemark's Name.
%
%   Ring direction doesn't matter. readgeotable reads a counterclockwise
%   ring as a hole in a whole-world polygon (checked in R2025b); this
%   function drops that world frame and keeps the rings, which polyshape
%   later nests by position, as the old code's planar polyshape did.
%
%   Errors: p2p:Step5Inputs (no KML files, a file with no polygon, an
%   empty or repeated zone ID).
%
%   Built-ins: readgeotable and geotable2table (vertex lists from the
%   geopolyshape); custom code only splits the rings at NaN and drops the
%   world frame, which neither built-in does.

arguments
    folder (1, 1) string {mustBeFolder}
end
files = dir(fullfile(folder, "*.kml"));
if isempty(files)
    error("p2p:Step5Inputs", "No KML files in %s.", folder);
end
ids = cell(numel(files), 1);
polys = cell(numel(files), 1);
for f = 1:numel(files)
    path = fullfile(files(f).folder, files(f).name);
    T = readgeotable(path);
    T = T(arrayfun(@(s) isa(s, "geopolyshape"), T.Shape), :);
    if isempty(T)
        error("p2p:Step5Inputs", "%s has no polygon.", files(f).name);
    end
    G = geotable2table(T, ["lat", "lon"]);
    [~, stem] = fileparts(files(f).name);
    if height(T) == 1
        ids{f} = string(stem);
    else
        ids{f} = string(T.Name);
    end
    polys{f} = cellfun(@drop_world_frame, G.lat, G.lon, UniformOutput=false);
end
zones = table(vertcat(ids{:}), vertcat(polys{:}), VariableNames=["zone_id", "polygon"]);
if any(zones.zone_id == "" | ismissing(zones.zone_id))
    error("p2p:Step5Inputs", "A placemark has no name, so its zone has no ID.");
end
if numel(unique(zones.zone_id)) ~= height(zones)
    error("p2p:Step5Inputs", "Zone IDs repeat across the KML files.");
end
end

function p = drop_world_frame(lat, lon)
% Split at NaN, drop a ring that is the whole-world frame, rejoin with NaN rows
lat = lat(:);
lon = lon(:);
brk = [0; find(isnan(lat)); numel(lat) + 1];
rings = {};
for k = 1:numel(brk) - 1
    idx = brk(k) + 1:brk(k + 1) - 1;
    if isempty(idx)
        continue
    end
    r = [lat(idx), lon(idx)];
    if max(abs(r(:, 1))) == 90 && max(abs(r(:, 2))) == 180
        continue                                   % the world frame around a counterclockwise ring
    end
    rings{end + 1} = [r; NaN NaN]; %#ok<AGROW> few rings per zone
end
if isempty(rings)
    p = zeros(0, 2);
else
    p = vertcat(rings{:});
    p = p(1:end - 1, :);
end
end
