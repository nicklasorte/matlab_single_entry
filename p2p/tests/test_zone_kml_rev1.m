classdef test_zone_kml_rev1 < matlab.unittest.TestCase
    %TEST_ZONE_KML_REV1 One KML of every site's zone, named by GMF serial number.
    %   p2p_zone_kml_rev1 writes one KML file for a zone type (convex hull or
    %   concave, which is part 2's radial zone), reliability, and mitigation,
    %   with one polygon placemark per GMF serial number (Nick, 2026-12-21).
    %   Receive sites that share a serial (one site, several links) are
    %   merged into one polygon. Synthetic sites and serials only.
    %   Laydown, [lat lon] in degrees:
    %     L1_A  serial "DOI   111111"  convex square lat 0-2, lon 0-2;  radial lat 0-1, lon 0-1
    %     L2_A  serial "DOI   111111"  convex square lat 1-3, lon 1-3;  radial lat 2-3, lon 2-3
    %     L1_B  serial "FAA 222222"    no kept points (empty zone)
    %     L3_A  serial "AF  333333"    convex square lat 5-6, lon 5-6;  radial the same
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
            cell_sim_data = {'data_label1'; 'L1_A'; 'L1_B'; 'L2_A'; 'L3_A'};
            save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
            sq = @(a, b, c, d) [a c; a d; b d; b c; a c];
            convex = {sq(0, 2, 0, 2); zeros(0, 2); sq(1, 3, 1, 3); sq(5, 6, 5, 6)};
            radial = {sq(0, 1, 0, 1); zeros(0, 2); sq(2, 3, 2, 3); sq(5, 6, 5, 6)};
            labels = ["L1_A", "L1_B", "L2_A", "L3_A"];
            for k = 1:4
                mkdir(fullfile(rev, labels(k)));
                kept = 5*(k ~= 2);
                zones = table(50, 0, kept, convex(k), radial(k), VariableNames=["reliability", "mitigation_dB", ...
                    "n_kept", "convex", "radial"]);
                save(fullfile(rev, labels(k), labels(k) + "_ITM_7_zones.mat"), "zones");
            end
            links = table(["L1"; "L2"; "L3"], ["DOI   111111"; "DOI   111111"; "AF  333333"], ...
                ["FAA 222222"; "NAVY  444444"; "AF  555555"], ...
                VariableNames=["Study LINK ID", "A_SITE_Serial Number", "B_SITE_Serial Number"]);
        end
    end

    methods (Test)
        function convex_hull_file(tc)
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "zones_convex_hull.kml");
            out = p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links, f);
            T = readgeotable(f);
            % Two placemarks: DOI 111111 (L1_A and L2_A merged) and AF 333333;
            % FAA 222222 has only an empty zone, so it has no polygon
            tc.verifyEqual(sort(string(T.Name)), ["AF 333333"; "DOI 111111"]);
            tc.verifyEqual(out.name, ["AF 333333"; "DOI 111111"; "FAA 222222"]);
            tc.verifyEqual(out.n_sites, [1; 2; 1]);
            tc.verifyEqual(out.written, [true; true; false]);
            % The merged DOI zone covers both squares, and not the gap at (2.5, 0.5)
            z = s5_read_kml_zones_rev1(fileparts(f));
            tz = s5_tract_zone_rev1(z.polygon, [1; 2.5; 2.5; 5.5; 4], [1; 2.5; 0.5; 5.5; 4]);
            doi = z.zone_id == "DOI 111111";
            tc.verifyEqual(full(tz(:, doi)).', [true true false false false]);
            tc.verifyEqual(full(tz(:, ~doi)).', [false false false true false]);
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
                tc.verifyLessThanOrEqual(max(abs(G.lat{k})), 6, "a placemark reads as the world minus a hole");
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
            s = T.Shape(string(T.Name) == "AF 333333");
            tc.verifyEqual(isinterior(s, geopointshape([0.5 2], [0.5 2])), [true false]);
        end

        function errors(tc)
            [rev, links] = tc.fake_rev();
            f = fullfile(tempname, "z.kml");
            tc.verifyError(@() p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, links(1:2, :), f), "p2p:ZoneKml");   % L3 not in links
            tc.verifyError(@() p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, removevars(links, "A_SITE_Serial Number"), f), "p2p:ZoneKml");
            bad = links; bad.("A_SITE_Serial Number")(3) = "  ";
            tc.verifyError(@() p2p_zone_kml_rev1(rev, 7, "convex", 50, 0, bad, f), "p2p:ZoneKml");                % blank serial
            tc.verifyFalse(isfile(f));
        end
    end
end
