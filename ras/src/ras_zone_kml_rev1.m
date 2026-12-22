function T = ras_zone_kml_rev1(rev_folder, out_folder)
%RAS_ZONE_KML_REV1 KML files of the zones, one per level, EIRP case, mitigation, and percentage.
%   T = RAS_ZONE_KML_REV1(rev_folder, out_folder) writes, for each zone case
%   and time percentage, a file of part 2's convex zones, one polygon per
%   site. A site with no zone gets the 1 km circle s5_read_rev_zones_rev1
%   draws, and its description says so. Returns a table of the files.
%   Part 2's radial zones are left out: their outline falls to 1 km in every
%   direction whose radial was thinned, so they are far too small.
%
%   Built-ins: kmlwrite with a geotable, interpm. Each zone is one ring, so the
%   problem p2p_zone_kml_rev1 found with zones in several pieces doesn't
%   come up here.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folder (1, 1) string {mustBeFolder}
    out_folder (1, 1) string
end
[~, names, sim_number, cases, in] = ras_rev_info_rev1(rev_folder);
if ~isfolder(out_folder)
    mkdir(out_folder);
end
[c, r] = ndgrid(1:height(cases), 1:numel(in.Run.reliability));
files = strings(numel(c), 1);
for k = 1:numel(c)
    q = cases(c(k), :);
    rel = in.Run.reliability(r(k));
    zones = s5_read_rev_zones_rev1(rev_folder, sim_number, "convex", rel, q.offset_dB);
    shape = repmat(geopolyshape, height(zones), 1);
    for m = 1:height(zones)                      % one site each
        p = zones.polygon{m};
        % Part 2's edges are straight in latitude and longitude, geopolyshape's
        % are great circles: points every 0.25 degrees keep long edges in place
        [lat, lon] = interpm(p(:, 1), p(:, 2), 0.25);
        p = [lat, lon];
        if ~ispolycw(p(:, 2), p(:, 1))           % geopolyshape: a clockwise ring is the outside edge
            p = flipud(p);
        end
        shape(m) = geopolyshape(p(:, 1), p(:, 2));
    end
    shape.GeographicCRS = geocrs(4326);          % the whole array: one element can't be set
    note = compose("Convex zone, level %s, EIRP case %s, %g dB mitigation, %g%% time.", q.level_name, q.eirp_case, q.mitigation_dB, rel);
    note = repmat(note, height(zones), 1);
    note(zones.circle_1km) = note(zones.circle_1km) + " No tower in the grid exceeds the level: 1 km circle.";
    files(k) = fullfile(out_folder, ras_case_name_rev1(q) + compose("_%gpct_convex.kml", rel));
    kmlwrite(files(k), table(shape, VariableNames="Shape"), Name=names, Description=note, FaceAlpha=0.3);
end
T = [cases(c(:), ["level_name", "eirp_case", "eirp_density_dbm_mhz", "mitigation_dB"]), ...
    table(reshape(in.Run.reliability(r(:)), [], 1), files, VariableNames=["reliability", "file"])];
end
