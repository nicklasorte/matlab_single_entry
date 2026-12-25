classdef test_zone_kml_rev1 < matlab.unittest.TestCase
    %TEST_ZONE_KML_REV1 One KML of every site's zone, named by GMF serial number.
    %   p2p_zone_kml_rev1 writes one KML file for a zone type (convex hull or
    %   concave, which is part 2's radial zone), reliability, and mitigation,
    %   with one polygon placemark per site location (Nick, 2026-12-21: "one
    %   polygon per lat/lon"), named by the GMF serial number there, or by
    %   every serial there, sorted and joined with "; ". Receive sites at one
    %   location (several links) are merged into one polygon. A location whose
    %   zones are all empty gets a 1 km radius circle (Nick, 2026-12-21).
    %   Synthetic only.
    %   Zones, [lat lon] in degrees; site locations in brackets:
    %     L1_A  "DOI   111111" [40 -100]  convex lat 0-2, lon 0-2;  radial lat 0-1, lon 0-1
    %     L2_A  "DOI   111111" [40 -100]  convex lat 1-3, lon 1-3;  radial lat 2-3, lon 2-3
    %     L1_B  "FAA 222222"   [41 -100]  no kept points (empty zone)
    %     L3_A  "AF  333333"   [42 -100]  convex lat 5-6, lon 5-6;  radial the same
    %     L4_A  "NAVY  444444" [42 -100]  convex lat 7-8, lon 7-8;  radial the same
    %   Run with: runtests('test_zone_kml_rev1')

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods
        function [rev, links] = fake_rev(tc)
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev7");
            mkdir(rev);
            cell_sim_data = [{'data_label1', 'latitude', 'longitude'}; ...
                {'L1_A', 40, -100; 'L1_B', 41, -100; 'L2_A', 40, -100; 'L3_A', 42, -100; 'L4_A', 42, -100}];
            save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
            sq = @(a, b, c, d) [a c; a d; b d; b c; a c];
            convex = {sq(0, 2, 0, 2); zeros(0, 2); sq(1, 3, 1, 3); sq(5, 6, 5, 6); sq(7, 8, 7, 8)};
            radial = {sq(0, 1, 0, 1); zeros(0, 2); sq(2, 3, 2, 3); sq(5, 6, 5, 6); sq(7, 8, 7, 8)};
            labels = ["L1_A", "L1_B", "L2_A", "L3_A", "L4_A"];
            for k = 1:5
                mkdir(fullfile(rev, labels(k)));
                kept = 5*(k ~= 2);
                zones = table(50, 0, kept, convex(k), radial(k), VariableNames=["reliability", "mitigation_dB", ...
                    "n_kept", "convex", "radial"]);
                save(fullfile(rev, labels(k), labels(k) + "_ITM_7_zones.mat"), "zones");
            end
            links = table(["L1"; "L2"; "L3"; "L4"], ["DOI   111111"; "DOI   111111"; "AF  333333"; "NAVY  444444"], ...
                [40; 40; 42; 42], -100*ones(4, 1), ["FAA 222222"; "FAA 666666"; "AF  555555"; "AF  777777"], ...
                [41; 45; 46; 47], -100*ones(4, 1), VariableNames=["Study LINK ID", "A_SITE_Serial Number", ...
                "A_LAT_WGS84", "A_LON_WGS84", "B_SITE_Serial Number", "B_LAT_WGS84", "B_LON_WGS84"]);
        end
    end

    methods (Test)
        function convex_hull_file(tc)
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "zones_convex_hull.kml");
            out = p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links, f);
            T = readgeotable(f);
            % Three locations: [40 -100] DOI 111111 (L1_A and L2_A merged),
            % [41 -100] FAA 222222 (empty zone, so a 1 km circle), and
            % [42 -100] with two serials, one polygon (L3_A and L4_A merged)
            tc.verifyEqual(sort(string(T.Name)), ["AF 333333; NAVY 444444"; "DOI 111111"; "FAA 222222"]);
            tc.verifyEqual(out.name, ["DOI 111111"; "FAA 222222"; "AF 333333; NAVY 444444"]);
            tc.verifyEqual([out.latitude, out.longitude], [40 -100; 41 -100; 42 -100]);
            tc.verifyEqual(out.n_sites, [2; 1; 2]);
            tc.verifyEqual(out.circle_1km, [false; true; false]);
            % The merged DOI zone covers both squares, and not the gap at (2.5, 0.5)
            z = s5_read_kml_zones_rev1(fileparts(f));
            tz = s5_tract_zone_rev1(z.polygon, [1; 2.5; 2.5; 5.5; 4; 7.5], [1; 2.5; 0.5; 5.5; 4; 7.5]);
            doi = z.zone_id == "DOI 111111";
            tc.verifyEqual(full(tz(:, doi)).', [true true false false false false]);
            af = z.zone_id == "AF 333333; NAVY 444444";
            tc.verifyEqual(full(tz(:, af)).', [false false false true false true]);
        end

        function two_rev_folders(tc)
            % L4_A was run again as Rev8: the same file as from one folder
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "zones.kml");
            one = p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links, f);
            rev8 = fullfile(fileparts(rev), "Rev8");
            mkdir(rev8);
            movefile(fullfile(rev, "L4_A"), fullfile(rev8, "L4_A"));
            movefile(fullfile(rev8, "L4_A", "L4_A_ITM_7_zones.mat"), fullfile(rev8, "L4_A", "L4_A_ITM_8_zones.mat"));
            cell_sim_data = {'data_label1', 'latitude', 'longitude'; 'L4_A', 42, -100};
            save(fullfile(rev8, "cell_sim_data.mat"), "cell_sim_data");
            f2 = fullfile(tempname, "zones.kml");
            two = p2p_zone_kml_rev1([rev; rev8], [], "convex", 50, 0, links, f2);
            tc.verifyEqual(two, one);
            tc.verifyEqual(readlines(f2), readlines(f));
        end

        function empty_location_gets_a_1km_circle(tc)
            % FAA 222222 at [41 -100] has no kept points. One degree of
            % latitude is about 111 km there, so 0.0045 deg north is about
            % 0.5 km (inside) and 0.0135 deg is about 1.5 km (outside); east,
            % 0.0059 deg of longitude is about 0.5 km at 41 deg (inside).
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "zones_convex_hull.kml");
            p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links, f);
            T = readgeotable(f);
            s = T.Shape(string(T.Name) == "FAA 222222");
            tc.verifyEqual(isinterior(s, geopointshape([41 41.0045 41.0135 41], [-100 -100 -100 -99.9941])), ...
                [true true false true]);
            % The circle's edge is 1 km from the site (to 1 m)
            G = geotable2table(T(string(T.Name) == "FAA 222222", :), ["lat", "lon"]);
            lat = G.lat{1}; lon = G.lon{1};
            d = distance(41, -100, lat(isfinite(lat)), lon(isfinite(lon)), wgs84Ellipsoid("m"));
            tc.verifyEqual(d, 1000*ones(size(d)), AbsTol=1);
            tc.verifyTrue(contains(string(T.Description(string(T.Name) == "FAA 222222")), "1 km"));
        end

        function concave_file_uses_the_radial_zone(tc)
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "zones_concave.kml");
            p2p_zone_kml_rev1(rev, 7, "radial", 50, 0, links, f);
            z = s5_read_kml_zones_rev1(fileparts(f));
            % Radial DOI zone: lat 0-1 lon 0-1 and lat 2-3 lon 2-3, two pieces;
            % (1.5, 1.5) lies in the convex zones but not the radial ones
            tz = s5_tract_zone_rev1(z.polygon(z.zone_id == "DOI 111111"), [0.5; 2.5; 1.5], [0.5; 2.5; 1.5]);
            tc.verifyEqual(full(tz).', [true true false]);
        end

        function placemarks_are_not_holes(tc)
            % geopolyshape reads a counterclockwise ring as a hole in the whole
            % world; the written polygons must read back as bounded areas
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "zones_convex_hull.kml");
            p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links, f);
            G = geotable2table(readgeotable(f), ["lat", "lon"]);
            for k = 1:height(G)
                tc.verifyLessThan(max(abs(G.lat{k})), 89, "a placemark reads as the world minus a hole");   % a world frame reaches 90
            end
        end

        function description_lists_the_sites(tc)
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "zones_convex_hull.kml");
            p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links, f);
            T = readgeotable(f);
            d = string(T.Description(string(T.Name) == "DOI 111111"));
            tc.verifyTrue(contains(d, "L1_A") && contains(d, "L2_A"));
            tc.verifyTrue(contains(d, "convex") && contains(d, "50%") && contains(d, "0 dB"));
        end

        function zone_with_a_hole(tc)
            % A ring zone (square lat 0-4 minus square 1-3) keeps its hole:
            % (2, 2) is outside, (0.5, 0.5) inside, after the file is read back
            [rev, links] = tc.fake_rev();
            z = load(fullfile(rev, "L3_A", "L3_A_ITM_7_zones.mat")).zones;
            z.convex{1} = [0 0; 0 4; 4 4; 4 0; 0 0; NaN NaN; 1 1; 3 1; 3 3; 1 3; 1 1];
            zones = z; save(fullfile(rev, "L3_A", "L3_A_ITM_7_zones.mat"), "zones");
            f = fullfile(tempname, "zones_convex_hull.kml");
            p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links, f);
            T = readgeotable(f);
            s = T.Shape(string(T.Name) == "AF 333333; NAVY 444444");
            tc.verifyEqual(isinterior(s, geopointshape([0.5 2], [0.5 2])), [true false]);
        end

        function errors(tc)
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "z.kml");
            tc.verifyError(@() p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links(1:3, :), f), "p2p:ZoneKml");   % L4 not in links
            tc.verifyError(@() p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, removevars(links, "A_LAT_WGS84"), f), "p2p:ZoneKml");
            tc.verifyError(@() p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, removevars(links, "A_SITE_Serial Number"), f), "p2p:ZoneKml");
            bad = links; bad.("A_SITE_Serial Number")(3) = "  ";
            tc.verifyError(@() p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, bad, f), "p2p:ZoneKml");                % blank serial
            tc.verifyFalse(isfile(f));
        end
    end
end
