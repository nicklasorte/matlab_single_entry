function out = p2p_zone_kml_rev1(rev_folder, sim_number, zone_type, reliability, mitigation_dB, links, kml_file)
%P2P_ZONE_KML_REV1 One KML file of every site's zone, one polygon per site location.
%   out = P2P_ZONE_KML_REV1(rev_folder, sim_number, zone_type, reliability,
%       mitigation_dB, links, kml_file)
%     rev_folder     a Rev folder that part 2 rev16 finished, or the list that together
%                    holds the run (failed sites run again in a new folder)
%     sim_number     its sim number (the number in Rev<number>); not used with a list
%     zone_type      "convex" (convex hull) or "radial" (the concave zone), or "radial_unfilled"
%     reliability    one reliability, percent; mitigation_dB one mitigation, dB
%     links          the links table (read_p2p_links_rev1), for each site's
%                    GMF serial ("A_SITE_Serial Number", "B_SITE_Serial
%                    Number") and location ("A_LAT_WGS84", "A_LON_WGS84",
%                    and the B columns)
%     kml_file       the KML file to write (its folder is created)
%   Writes one polygon placemark per site location, the workbook's exact
%   latitude and longitude (Nick, 2026-12-21: "one polygon per lat/lon").
%   The receive sites at one location (several links) are merged into one
%   polygon (polyshape union). The placemark is named by the GMF serial
%   there, spaces collapsed ("DOI   123456" becomes "DOI 123456"), or by
%   every serial there, sorted and joined with "; ". A location whose zones
%   are all empty (no kept points) is the 1 km radius circle that
%   s5_read_rev_zones_rev1 puts around each empty zone's site (Nick,
%   2026-12-21), so the KML and step 5 use the same circle. Each placemark's
%   description lists the zone type, reliability, mitigation, location, and
%   receive sites (data_label1).
%
%   Returns a table, one row per location, sorted by latitude then
%   longitude: name, latitude, longitude, sites (";"-joined data_label1),
%   n_sites, circle_1km (true where every site there has only the 1 km circle).
%
%   Errors: p2p:ZoneKml (missing serial or location columns, a site with no
%   links row, a blank serial or location), plus s5_read_rev_zones_rev1's.
%
%   Built-ins: polyshape, union, regions, and holes (merge and rings).
%   kmlwrite was considered: it writes a zone in several pieces as a Folder
%   of "Part N" placemarks, and readgeotable then drops the file's other
%   placemarks (checked in R2025b), so this function writes the KML text:
%   one Placemark per serial with a MultiGeometry of Polygons. Outer rings
%   run clockwise, as kmlwrite writes them, since readgeotable reads a
%   counterclockwise outer ring as the world minus a hole.

arguments
    rev_folder (:, 1) string {mustBeNonempty}
    sim_number double
    zone_type (1, 1) string {mustBeMember(zone_type, ["convex", "radial", "radial_unfilled"])}
    reliability (1, 1) double
    mitigation_dB (1, 1) double
    links table
    kml_file (1, 1) string
end
cols = ["Study LINK ID", "A_SITE_Serial Number", "B_SITE_Serial Number", "A_LAT_WGS84", "A_LON_WGS84", ...
    "B_LAT_WGS84", "B_LON_WGS84"];
have = string(links.Properties.VariableNames);
if ~all(ismember(cols, have))
    error("p2p:ZoneKml", "The links table needs %s.", strjoin("""" + cols(~ismember(cols, have)) + """", ", "));
end
if isscalar(rev_folder)
    zones = s5_read_rev_zones_rev1(rev_folder, sim_number, zone_type, reliability, mitigation_dB);
else
    zones = s5_read_rev_zones_rev2(rev_folder, zone_type, reliability, mitigation_dB);
end

% Serial of each receive site: data_label1 is <Study LINK ID>_<A or B>
labels = zones.zone_id;
link_id = extractBefore(labels, strlength(labels) - 1);
side = extractAfter(labels, strlength(labels) - 1);
[found, row] = ismember(link_id, string(links.("Study LINK ID")));
if ~all(found) || ~all(ismember(side, ["A", "B"]))
    error("p2p:ZoneKml", "%d site(s) have no row in the links table (data_label1 must be <Study LINK ID>_A or _B).", ...
        nnz(~found | ~ismember(side, ["A", "B"])));
end
b = side == "B";
serial = string(links.("A_SITE_Serial Number")(row));
serial(b) = string(links.("B_SITE_Serial Number")(row(b)));
lat = links.("A_LAT_WGS84")(row);
lon = links.("A_LON_WGS84")(row);
lat(b) = links.("B_LAT_WGS84")(row(b));
lon(b) = links.("B_LON_WGS84")(row(b));
if any(~isfinite([lat; lon]))
    error("p2p:ZoneKml", "%d site(s) have no latitude or longitude in the links table.", nnz(~isfinite(lat) | ~isfinite(lon)));
end
serial = regexprep(strip(serial), "\s+", " ");    % collapse inner runs of spaces
if any(ismissing(serial) | serial == "")
    error("p2p:ZoneKml", "%d site(s) have a blank GMF serial number.", nnz(ismissing(serial) | serial == ""));
end

% One polygon per location (exact workbook coordinates)
[loc, ~, g] = unique([lat, lon], "rows");
n = size(loc, 1);
name = strings(n, 1);
sites = strings(n, 1);
n_sites = accumarray(g, 1);
circle_1km = false(n, 1);
shapes = cell(n, 1);
w = warning("off", "all");                         % polyshape repair messages
restore = onCleanup(@() warning(w));
for k = 1:n                                        % one location, one to a few sites
    members = find(g == k);
    sites(k) = strjoin(labels(members), ";");
    name(k) = strjoin(unique(serial(members)), "; ");
    polys = zones.polygon(members);
    p = union(cellfun(@(z) polyshape(z(:, 2), z(:, 1)), polys));
    circle_1km(k) = all(zones.circle_1km(members));
    shapes{k} = polygons_kml(p);
end
out = table(name, loc(:, 1), loc(:, 2), sites, n_sites, circle_1km, ...
    VariableNames=["name", "latitude", "longitude", "sites", "n_sites", "circle_1km"]);
folder = fileparts(kml_file);
if folder ~= "" && ~isfolder(folder)
    mkdir(folder);
end
label = sprintf("%s zone, %g%% reliability, %g dB mitigation", zone_type, reliability, mitigation_dB);
[~, doc] = fileparts(kml_file);
parts = strings(n, 1);
for k = 1:n                                        % one Placemark per location
    note = "";
    if circle_1km(k)
        note = " No kept points: 1 km radius circle.";
    end
    parts(k) = "<Placemark><name>" + xml_text(name(k)) + "</name><description>" + ...
        xml_text(label + sprintf(". Location %.6f, %.6f.", loc(k, 1), loc(k, 2)) + note + " Sites: " + strrep(sites(k), ";", ", ")) + "</description>" + ...
        "<MultiGeometry>" + shapes{k} + "</MultiGeometry></Placemark>";
end
txt = "<?xml version=""1.0"" encoding=""UTF-8""?>" + newline + ...
    "<kml xmlns=""http://www.opengis.net/kml/2.2""><Document><name>" + xml_text(doc) + "</name>" + newline + ...
    strjoin(parts, newline) + newline + "</Document></kml>" + newline;
writelines(txt, kml_file);
end

function k = polygons_kml(p)
% <Polygon> elements for each region of p: outer ring clockwise, holes counterclockwise
r = regions(p);
k = "";
for m = 1:numel(r)
    k = k + "<Polygon><outerBoundaryIs>" + ring_kml(rmholes(r(m)), "cw") + "</outerBoundaryIs>";
    h = holes(r(m));
    for q = 1:numel(h)
        k = k + "<innerBoundaryIs>" + ring_kml(h(q), "ccw") + "</innerBoundaryIs>";
    end
    k = k + "</Polygon>";
end
end

function k = ring_kml(p, direction)
% One closed LinearRing, lon,lat at 1e-9 degrees
v = p.Vertices;
v = v(~any(isnan(v), 2), :);
if xor(direction == "cw", ispolycw(v(:, 1), v(:, 2)))   % flip to the asked direction
    v = flipud(v);
end
if ~isequal(v(1, :), v(end, :))
    v(end + 1, :) = v(1, :);
end
k = "<LinearRing><coordinates>" + strjoin(compose("%.9f,%.9f,0", v), " ") + "</coordinates></LinearRing>";
end

function t = xml_text(t)
% Escape the three characters that XML reserves
t = replace(string(t), ["&", "<", ">"], ["&amp;", "&lt;", "&gt;"]);
end
