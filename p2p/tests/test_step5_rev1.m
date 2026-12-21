classdef test_step5_rev1 < matlab.unittest.TestCase
    %TEST_STEP5_REV1 Step 5: population, urban area, and PEA encumbrance from zones.
    %   Synthetic zones and tracts only (no link data, no real census file).
    %   Laydown, [lat lon] in degrees:
    %     Z1 square lat 0-2, lon 0-2      Z2 square lat 1-3, lon 1-3
    %     Z3 square lat 1.2-5, lon 1.2-5  Z4 empty (a zone with no kept points)
    %     T1 (0.5, 0.5)  pop 100  Z1             UA 1, PEA 1
    %     T2 (1.5, 1.5)  pop 200  Z1 Z2 Z3       UA 1, PEA 1
    %     T3 (2.0, 0.5)  pop 300  Z1 (on edge)   no UA, PEA 1
    %     T4 (4.0, 4.0)  pop 400  Z3             UA 2, PEA 2
    %     T5 (10, 10)    pop 500  none           UA 3, PEA 2
    %     T6 (2.8, 2.8)  pop 600  Z2 Z3          no UA, PEA 2
    %   Urban areas count whole tracts (Nick, 2026-12-21: tract rule).
    %   Run with: runtests('test_step5_rev1')

    properties (Constant)
        Geo = (11:16).'
        Lat = [0.5; 1.5; 2.0; 4.0; 10; 2.8]
        Lon = [0.5; 1.5; 0.5; 4.0; 10; 2.8]
        Pop = [100; 200; 300; 400; 500; 600]
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods
        function z = zones(~)
            sq = @(a, b, c, d) [a c; a d; b d; b c; a c];      % lat a-b, lon c-d, closed
            z = table(["Z1"; "Z2"; "Z3"; "Z4"], {sq(0, 2, 0, 2); sq(1, 3, 1, 3); sq(1.2, 5, 1.2, 5); zeros(0, 2)}, ...
                VariableNames=["zone_id", "polygon"]);
        end

        function c = census(tc)
            tracts = [tc.Geo, tc.Lat, tc.Lon, tc.Pop, [1; 1; NaN; 2; 3; NaN], [1; 1; 1; 2; 2; 2], zeros(6, 1)];
            ua = cell(3, 14);
            ua(:, 1) = {'UA one'; 'UA two'; 'UA three'};
            ua(:, 2) = {1; 2; 3};
            ua(:, 4) = {300; 400; 500};
            ua(:, 6) = {[11; 12]; 14; 15};
            ua(:, 7) = {[100; 200]; 400; 500};
            pea = cell(2, 10);
            pea(:, 1) = {'PEA one'; 'PEA two'};
            pea(:, 2) = {1; 2};
            pea(:, 4) = {600; 1500};
            pea(:, 6) = {[11; 12; 13]; [14; 15; 16]};
            pea(:, 7) = {[100; 200; 300]; [400; 500; 600]};
            c = struct(tracts=tracts, ua={ua}, pea={pea});
        end
    end

    methods (Test)
        function tract_zone_matrix(tc)
            tz = s5_tract_zone_rev1(tc.zones().polygon, tc.Lat, tc.Lon);
            tc.verifyTrue(issparse(tz) && islogical(tz));
            expected = logical([1 0 0 0; 1 1 1 0; 1 0 0 0; 0 0 1 0; 0 0 0 0; 0 1 1 0]);
            tc.verifyEqual(full(tz), expected);
        end

        function two_part_zone(tc)
            % One zone in two pieces (NaN between rings) covers T1 and T5
            poly = [0 0; 0 1; 1 1; 1 0; 0 0; NaN NaN; 9.5 9.5; 9.5 10.5; 10.5 10.5; 10.5 9.5; 9.5 9.5];
            tz = s5_tract_zone_rev1({poly}, tc.Lat, tc.Lon);
            tc.verifyEqual(find(tz).', [1 5]);
        end

        function zone_table(tc)
            % Z1: T1 T2 T3, 600, exclusive T1 T3 = 400. Z2: T2 T6, 800, 0.
            % Z3: T2 T4 T6, 1200, exclusive T4 = 400. Z4: nothing.
            z = tc.zones();
            t = s5_encumbrance_tables_rev1(s5_tract_zone_rev1(z.polygon, tc.Lat, tc.Lon), z.zone_id, tc.census());
            tc.verifyEqual(t.zone.zone_id, z.zone_id);
            tc.verifyEqual(t.zone.tracts, [3; 2; 3; 0]);
            tc.verifyEqual(t.zone.population, [600; 800; 1200; 0]);
            tc.verifyEqual(t.zone.population_exclusive, [400; 0; 400; 0]);
        end

        function tract_table(tc)
            % Covered tracts only, in census order: T1 T2 T3 T4 T6
            z = tc.zones();
            t = s5_encumbrance_tables_rev1(s5_tract_zone_rev1(z.polygon, tc.Lat, tc.Lon), z.zone_id, tc.census());
            tc.verifyEqual(t.tract.tract_geoid, [11; 12; 13; 14; 16]);
            tc.verifyEqual(t.tract.zone_count, [1; 3; 1; 1; 2]);
            tc.verifyEqual(t.tract.zone_ids, ["Z1"; "Z1;Z2;Z3"; "Z1"; "Z3"; "Z2;Z3"]);
            tc.verifyEqual(t.tract.population, [100; 200; 300; 400; 600]);
            tc.verifyEqual(t.tract.centroid_lat, [0.5; 1.5; 2.0; 4.0; 2.8]);
            tc.verifyEqual(t.tract.ua_number, [1; 1; NaN; 2; NaN]);
            tc.verifyEqual(t.tract.pea_number, [1; 1; 1; 2; 2]);
        end

        function urban_area_table(tc)
            % UA 1: 300, all covered (exclusive T1 100, overlap T2 200), Z1 Z2 Z3.
            % UA 2: 400 covered by Z3 alone. UA 3: 500, none covered.
            z = tc.zones();
            t = s5_encumbrance_tables_rev1(s5_tract_zone_rev1(z.polygon, tc.Lat, tc.Lon), z.zone_id, tc.census());
            u = t.urban_area;
            tc.verifyEqual(u.ua_name, ["UA one"; "UA two"; "UA three"]);
            tc.verifyEqual(u.ua_number, [1; 2; 3]);
            tc.verifyEqual(u.population, [300; 400; 500]);
            tc.verifyEqual(u.encumbered_population, [300; 400; 0]);
            tc.verifyEqual(u.exclusive_population, [100; 400; 0]);
            tc.verifyEqual(u.overlap_population, [200; 0; 0]);
            tc.verifyEqual(u.encumbered_fraction, [1; 1; 0]);
            tc.verifyEqual(u.zone_ids, ["Z1;Z2;Z3"; "Z3"; ""]);
        end

        function pea_table(tc)
            % PEA 1: 600, all covered; exclusive T1 T3 = 400, overlap T2 = 200.
            % PEA 2: 1500; covered T4 T6 = 1000; exclusive T4 = 400, overlap T6 = 600; 1000/1500.
            z = tc.zones();
            t = s5_encumbrance_tables_rev1(s5_tract_zone_rev1(z.polygon, tc.Lat, tc.Lon), z.zone_id, tc.census());
            p = t.pea;
            tc.verifyEqual(p.pea_name, ["PEA one"; "PEA two"]);
            tc.verifyEqual(p.population, [600; 1500]);
            tc.verifyEqual(p.encumbered_population, [600; 1000]);
            tc.verifyEqual(p.exclusive_population, [400; 400]);
            tc.verifyEqual(p.overlap_population, [200; 600]);
            tc.verifyEqual(p.encumbered_fraction, [1; 1000/1500], AbsTol=1e-15);
            tc.verifyEqual(p.zone_ids, ["Z1;Z2;Z3"; "Z2;Z3"]);
        end

        function summary_table(tc)
            % Total 2100; encumbered 1600 = exclusive 800 (T1 T3 T4) + overlap 800 (T2 T6); uncovered 500
            z = tc.zones();
            t = s5_encumbrance_tables_rev1(s5_tract_zone_rev1(z.polygon, tc.Lat, tc.Lon), z.zone_id, tc.census());
            s = t.summary;
            tc.verifyEqual([s.total_population, s.encumbered_population, s.exclusive_population, ...
                s.overlap_population, s.uncovered_population, s.zones, s.tracts_covered], [2100 1600 800 800 500 4 5]);
        end

        function input_errors(tc)
            z = tc.zones();
            tz = s5_tract_zone_rev1(z.polygon, tc.Lat, tc.Lon);
            c = tc.census();
            tc.verifyError(@() s5_encumbrance_tables_rev1(tz, ["Z1"; "Z1"; "Z3"; "Z4"], c), "p2p:Step5Inputs");
            bad = c; bad.tracts(2, 1) = 11;                           % duplicate geo ID
            tc.verifyError(@() s5_encumbrance_tables_rev1(tz, z.zone_id, bad), "p2p:Step5Inputs");
            bad = c; bad.ua{1, 6} = [11; 99]; bad.ua{1, 7} = [100; 1];  % member not in the tract array
            tc.verifyError(@() s5_encumbrance_tables_rev1(tz, z.zone_id, bad), "p2p:Step5Coverage");
            tc.verifyError(@() s5_encumbrance_tables_rev1(tz(:, 1:3), z.zone_id, c), "p2p:Step5Inputs");
        end

        function kml_folder(tc)
            % Two files: one zone with a ring in each direction; one file with
            % two named placemarks. Ring direction doesn't change the zone.
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            kmlwritepolygon(fullfile(f, "ZA.kml"), [0 0 2 2 0], [0 2 2 0 0]);           % counterclockwise
            shapes = [geopolyshape([1 3 3 1 1], [1 1 3 3 1]); ...                       % clockwise
                geopolyshape([9.5 10.5 10.5 9.5 9.5], [9.5 9.5 10.5 10.5 9.5])];
            kmlwrite(fullfile(f, "ZB.kml"), table(shapes, VariableNames="Shape"), Name={'ZB1', 'ZB2'});
            z = s5_read_kml_zones_rev1(f);
            tc.verifyEqual(z.zone_id, ["ZA"; "ZB1"; "ZB2"]);
            tz = s5_tract_zone_rev1(z.polygon, tc.Lat, tc.Lon);
            tc.verifyEqual(full(tz), logical([1 0 0; 1 1 0; 1 0 0; 0 0 0; 0 0 1; 0 1 0]));
        end

        function kml_errors(tc)
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.verifyError(@() s5_read_kml_zones_rev1(f), "p2p:Step5Inputs");           % no KML files
            kmlwritepolygon(fullfile(f, "ZA.kml"), [0 2 2 0 0], [0 0 2 2 0]);
            shapes = [geopolyshape([0 2 2 0 0], [0 0 2 2 0]); geopolyshape([5 6 6 5 5], [5 5 6 6 5])];
            kmlwrite(fullfile(f, "ZB.kml"), table(shapes, VariableNames="Shape"), Name={'ZA', 'ZA'});
            tc.verifyError(@() s5_read_kml_zones_rev1(f), "p2p:Step5Inputs");           % duplicate zone IDs
        end

        function rev_folder_zones(tc)
            % Part 2 rev16 zones files: pick one zone type, reliability, and mitigation
            rev = tc.fake_rev();
            z = s5_read_rev_zones_rev1(rev, 101, "convex", 50, 10);
            tc.verifyEqual(z.zone_id, ["SITE_A"; "SITE_B"]);
            tc.verifyEqual(z.polygon{1}, [0 0; 0 2; 2 2; 2 0; 0 0]);
            % n_kept 0: a 1 km circle around SITE_B at (10, 10) (Nick, 2026-12-21)
            tc.verifyEqual(z.circle_1km, [false; true]);
            d = distance(10, 10, z.polygon{2}(:, 1), z.polygon{2}(:, 2), wgs84Ellipsoid("m"));
            tc.verifyEqual(d, 1000*ones(size(d)), AbsTol=1);
            z0 = s5_read_rev_zones_rev1(rev, 101, "convex", 50, 10, empty_radius_m=0);
            tc.verifyEqual(z0.polygon{2}, zeros(0, 2));               % 0 keeps an empty zone empty
            z = s5_read_rev_zones_rev1(rev, 101, "radial", 50, 10);
            tc.verifyEqual(z.polygon{1}, [0 0; 0 1; 1 1; 1 0; 0 0]);
            tc.verifyError(@() s5_read_rev_zones_rev1(rev, 101, "convex", 90, 0), "p2p:Step5Inputs");     % no 90% row at 0 dB
            tc.verifyError(@() s5_read_rev_zones_rev1(rev, 101, "square", 50, 10), "MATLAB:validators:mustBeMember");
            cell_sim_data = {'data_label1'; 'SITE_A'; 'SITE_B'};        % no location columns
            save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
            tc.verifyError(@() s5_read_rev_zones_rev1(rev, 101, "convex", 50, 10), "p2p:Step5Inputs");
            delete(fullfile(rev, "SITE_B", "SITE_B_ITM_101_zones.mat"));
            tc.verifyError(@() s5_read_rev_zones_rev1(rev, 101, "convex", 50, 10), "p2p:Step5Inputs");
        end

        function empty_zone_counts_people_in_1km(tc)
            % SITE_B has no kept points at 10 dB; its 1 km circle around
            % (10, 10) holds T5 (pop 500), so step 5 counts 500 people there
            rev = tc.fake_rev();
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            out = s5_population_rev1([], s5_read_rev_zones_rev1(rev, 101, "convex", 50, 10), f, census=tc.census());
            tc.verifyEqual(out.zone.zone_id, ["SITE_A"; "SITE_B"]);
            tc.verifyEqual(out.zone.population, [600; 500]);          % SITE_A lat 0-2, lon 0-2: T1 T2 T3
            tc.verifyEqual(out.zone.circle_1km, [false; true]);
            z = readtable(fullfile(f, "zone_population.csv"), TextType="string");
            tc.verifyEqual(z.circle_1km, [0; 1]);
        end

        function writes_the_csv_files(tc)
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            out = s5_population_rev1([], tc.zones(), f, census=tc.census());
            names = ["zone_population", "tract_encumbrance", "urban_area_encumbrance", "pea_encumbrance", "encumbrance_summary"];
            for n = names
                tc.verifyTrue(isfile(fullfile(f, n + ".csv")), n);
            end
            s = readtable(fullfile(f, "encumbrance_summary.csv"));
            tc.verifyEqual(s.encumbered_population, 1600);
            p = readtable(fullfile(f, "pea_encumbrance.csv"), TextType="string");
            tc.verifyEqual(p.zone_ids, ["Z1;Z2;Z3"; "Z2;Z3"]);
            tc.verifyEqual(out.summary.uncovered_population, 500);
            tc.verifyTrue(all(~iskeyword([p.Properties.VariableNames, s.Properties.VariableNames])));
        end

        function finds_the_census_files_on_the_path(tc)
            % With no census option, the three census_2020_dataset files are
            % loaded from the path (here: synthetic copies in a temp folder)
            d = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            c = tc.census();
            new_full_census_2020 = c.tracts; cell_ua_census_data_2020 = c.ua; cell_pea_census_data_2020 = c.pea;
            save(fullfile(d, "Cascade_new_full_census_2023_UA.mat"), "new_full_census_2020");
            save(fullfile(d, "cell_urbanarea_census_data_2020_2023.mat"), "cell_ua_census_data_2020");
            save(fullfile(d, "cell_pea_census_data_2020_2023.mat"), "cell_pea_census_data_2020");
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(d));
            out = s5_population_rev1([], tc.zones(), fullfile(d, "out"));
            tc.verifyEqual(out.summary.encumbered_population, 1600);
        end
    end

    methods
        function rev = fake_rev(tc)
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev101");
            mkdir(rev);
            cell_sim_data = {'data_label1', 'latitude', 'longitude'; 'SITE_A', 0.5, 0.5; 'SITE_B', 10, 10};
            save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
            sq = [0 0; 0 2; 2 2; 2 0; 0 0];
            small = [0 0; 0 1; 1 1; 1 0; 0 0];
            for site = ["SITE_A", "SITE_B"]
                mkdir(fullfile(rev, site));
                kept = double(site == "SITE_A") * 5;
                zones = table([0; 10; 10], [50; 50; 90], [5; kept; 5], ...
                    {sq; sq * (kept > 0); sq}, {small; small * (kept > 0); small}, ...
                    VariableNames=["mitigation_dB", "reliability", "n_kept", "convex", "radial"]);
                if kept == 0
                    zones.convex{2} = zeros(0, 2);
                    zones.radial{2} = zeros(0, 2);
                end
                save(fullfile(rev, site, site + "_ITM_101_zones.mat"), "zones");
            end
        end
    end
end
