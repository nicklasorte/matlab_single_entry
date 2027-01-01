classdef test_part4_rev1 < matlab.unittest.TestCase
    %TEST_PART4_REV1 Part 4: links to move to clear each urban area and PEA, and areas with no zone.
    %   Made-up zones, tracts, areas, and links. Laydown, [lat lon] in degrees:
    %     PEA 1 "Pea A" lat 0-10, lon 0-10     pop 900   PEA 3 "Pea C" lat 0-10, lon 20-30  pop 50
    %     PEA 2 "Pea B" lat 0-10, lon 10-20    pop 1000  PEA 4 "Pea D" lat 20-30, lon 0-10  pop 300
    %     T1 (5,5) 600 UA1 PEA1   T2 (9,9) 300 UA2 PEA1   T3 (5,15) 1000 UA3 PEA2
    %     T4 (5,25) 50 no UA PEA3   T5 (25,5) 300 UA4 PEA4
    %   Links and zones (squares, half width in degrees)
    %     L1_A (5,5) 1      T1; PEA 1
    %     L1_B (9,9.5) 1    T2; PEA 1 and, over the line, PEA 2 with no centroid
    %     L2_A (5,15) 1     T3; PEA 2
    %     L3_A (9,9) 0.5    T2; PEA 1
    %     L4   not simulated, shares a GMF number with L3, same path
    %     L5_A (5,28) 1     no centroid; PEA 3
    %     L6_A (-20,-20) 1  no centroid, no PEA
    %     L7   not simulated, shares nothing
    %   Published urban area populations: UA1 500, UA2 700, UA3 1000, UA4 300.
    %   Run with: runtests('test_part4_rev1')

    properties
        Tmp
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Static)
        function p = sq(lat, lon, h)
            p = [lat - h, lon - h; lat - h, lon + h; lat + h, lon + h; lat + h, lon - h; lat - h, lon - h];
        end

        function c = census()
            box = @(a, b) [a, b; a, b + 10; a + 10, b + 10; a + 10, b; a, b; NaN NaN];
            geo = [1001000001; 1001000002; 1001000003; 1001000004; 72001000005];   % the last one is in Puerto Rico
            pop = [600; 300; 1000; 50; 300];
            tracts = [geo, [5; 9; 5; 5; 25], [5; 9; 15; 25; 5], pop, [1; 2; 3; NaN; 4], [1; 1; 2; 3; 4], zeros(5, 1)];
            ua = cell(4, 14);
            ua(:, 1) = {'Ua A'; 'Ua B'; 'Ua C'; 'Ua D'};
            ua(:, 2) = {1; 2; 3; 4};
            ua(:, 4) = {600; 300; 1000; 300};
            near = @(a, b) [a - 1, b - 1; a - 1, b + 1; a + 1, b + 1; a + 1, b - 1; a - 1, b - 1; NaN NaN];
            ua(:, 5) = {[5 5]; [9 9]; [5 15]; [25 5]};         % centroids of the boundaries
            ua(:, 6) = num2cell(geo([1 2 3 5]));
            ua(:, 7) = num2cell(pop([1 2 3 5]));
            ua(:, 14) = {500; 700; 1000; 300};
            pea = cell(4, 10);
            pea(:, 1) = {'Pea A'; 'Pea B'; 'Pea C'; 'Pea D'};
            pea(:, 2) = {1; 2; 3; 4};
            pea(:, 3) = {box(0, 0); box(0, 10); box(0, 20); box(20, 0)};
            pea(:, 4) = {900; 1000; 50; 300};
            pea(:, 5) = {[5 5]; [5 15]; [5 25]; [25 5]};
            pea(:, 6) = {geo(1:2); geo(3); geo(4); geo(5)};
            pea(:, 7) = {pop(1:2); pop(3); pop(4); pop(5)};
            % Part 7's boundaries. Ua E has no tract of its own, so only the boundary list has
            % it: 2 by 2 degrees at (15, 5), with 80 people at one point
            uab = [ua(:, 1:2), {near(5, 5); near(9, 9); near(5, 15); near(25, 5)}, ua(:, 14), ua(:, 5), ...
                {[5 5]; [9 9]; [5 15]; [25 5]}, {500; 700; 1000; 300}];
            uab(5, :) = {'Ua E', 5, near(15, 5), 80, [15 5], [15 5], 80};
            % Tracts are 2 by 2 around their centers; T5 is all water, with no boundary
            tb = {near(5, 5); near(9, 9); near(5, 15); near(5, 25); zeros(0, 2)};
            c = struct(tracts=tracts, ua={ua}, pea={pea}, ua_boundary={uab}, tract_boundary={tb});
        end

        function t = links()
            % GMF numbers have runs of spaces, as in the workbook
            id = "L" + (1:7).';
            a = ["DOI   1"; "DOI   3"; "DOI   5"; "DOI 5"; "DOI   9"; "DOI  11"; "DOI  13"];
            b = ["DOI   2"; "DOI   4"; "DOI   6"; "DOI   7"; "DOI  10"; "DOI  12"; "DOI  14"];
            lat = [5; 5; 9; 9; 5; -20; 1];
            t = table(id, a, b, lat, lat, lat + 0.1, lat + 0.1, [7300; 7300; 7600; 7600; 7300; 7300; 7600], ...
                [7200; 7430; 7150; 7650; 7200; 7200; 7700], [NaN; NaN; 7350; NaN; NaN; NaN; NaN], ...
                VariableNames=["Study LINK ID", "A_SITE_Serial Number", "B_SITE_Serial Number", "A_LAT_WGS84", "A_LON_WGS84", ...
                "B_LAT_WGS84", "B_LON_WGS84", "A_Original Freq1", "B_Original Freq1", "B_Original Freq2"]);
        end
    end

    methods
        function z = zone_list(tc)
            label = ["L1_A"; "L1_B"; "L2_A"; "L3_A"; "L5_A"; "L6_A"];
            z = table(label, {tc.sq(5, 5, 1); tc.sq(9, 9.5, 1); tc.sq(5, 15, 1); tc.sq(9, 9, 0.5); tc.sq(5, 28, 1); tc.sq(-20, -20, 1)}, ...
                VariableNames=["label", "polygon"]);
        end

        function f = rev(tc, sim, z, listed)
            % Rev folder with part 2's zones files for z, and a cell_sim_data
            % that lists `listed` (labels)
            f = fullfile(tc.Tmp, "Rev" + sim);
            mkdir(f);
            cell_sim_data = [{'data_label1', 'latitude', 'longitude', 'rx_height'}; ...
                cellstr(listed), repmat({5, 5, 30}, numel(listed), 1)];
            save(fullfile(f, "cell_sim_data.mat"), "cell_sim_data");
            for k = 1:height(z)
                mkdir(fullfile(f, z.label(k)));
                n_kept = double(~isempty(z.polygon{k}));
                zones = table([0; 10], [50; 50], [n_kept; 0], z.polygon([k; k]), z.polygon([k; k]), z.polygon([k; k]), ...
                    VariableNames=["mitigation_dB", "reliability", "n_kept", "convex", "radial", "radial_unfilled"]);
                save(fullfile(f, z.label(k), z.label(k) + "_ITM_" + sim + "_zones.mat"), "zones");
            end
        end

        function f = part4_folder(tc)
            % Part 4's results for the made-up zones, urban areas by boundary
            z = tc.zone_list();
            r = tc.rev(7, z, z.label);
            c = tc.census(); %#ok<NASGU>
            [~] = evalc("o = part4_clearing_lists_rev1([], r, tc.links(), zone_type=""radial"", reliability=50, mitigation_dB=0, census=c, ua_test=""boundary"");");
            f = o.folder;
        end

        function o = lists(tc, folders)
            [~] = evalc("o = part4_clearing_lists_rev1([], folders, tc.links(), zone_type=""radial"", reliability=50, mitigation_dB=0, census=tc.census());");
        end
    end

    methods (Test)
        function lists_worked_out_by_hand(tc)
            z = tc.zone_list();
            o = tc.lists(tc.rev(7, z, z.label));
            % PEAs by population: B 1000, A 900, D 300, C 50.
            %   B: L1 (its B zone crosses the line) and L2.  A: L1 and L3, L4 with it;
            %   L1 has moved, so 2 new.  D: none.  C: L5.
            p = o.pea_order;
            tc.verifyEqual(p.area_name, ["Pea B"; "Pea A"; "Pea D"; "Pea C"]);
            tc.verifyEqual(p.links_to_clear, [2; 3; 0; 1]);
            tc.verifyEqual(p.new_links, [2; 2; 0; 1]);
            tc.verifyEqual(p.total_links, [2; 4; 4; 5]);
            tc.verifyEqual(p.status, ["needs moves"; "needs moves"; "no zone"; "needs moves"]);
            tc.verifyEqual(p.gmf_numbers_to_move, ["DOI 1; DOI 2; DOI 3; DOI 4"; "DOI 5; DOI 6; DOI 7"; ""; "DOI 10; DOI 9"]);
            tc.verifyEqual(p.new_gmf_numbers, [4; 3; 0; 2]);
            % People outside: T4 and T5 (350 of 2250) at first. After L1 and L2, T1
            % and T3 too (1950); T2 stays under L3. After rank 2, everyone.
            tc.verifyEqual(o.summary.people_outside, 350);
            tc.verifyEqual(o.summary.percent_outside, 100*350/2250, AbsTol=1e-12);
            tc.verifyEqual(o.summary.percent_outside_50_states_dc, 100*50/1950, AbsTol=1e-12);
            tc.verifyEqual(p.percent_outside_after, 100*[1950; 2250; 2250; 2250]/2250, AbsTol=1e-9);
            % No zone on the whole band
            tc.verifyEqual(o.no_zone_peas.pea_name, "Pea D");
            tc.verifyEqual(o.summary.no_zone_pea_population, 300);
            % Urban areas by the published count: C 1000, B 700, A 500, D 300
            u = o.urban_area_order;
            tc.verifyEqual(u.area_name, ["Ua C"; "Ua B"; "Ua A"; "Ua D"]);
            tc.verifyEqual(u.links_to_clear, [1; 3; 1; 0]);          % B: L1, L3, and L4
            tc.verifyEqual(u.new_links, [1; 3; 0; 0]);
            tc.verifyEqual(u.status, ["needs moves"; "needs moves"; "cleared by earlier moves"; "no zone"]);
        end

        function urban_areas_by_boundary(tc)
            % L5_A's zone is at (16.5,5), lat 15.5-17.5. Ua E is lat 14-16, lon 4-6, so the zone
            % covers 0.5 by 2 of its 2 by 2 degrees: 25%, with no tract center
            z = tc.zone_list();
            z.polygon{5} = tc.sq(16.5, 5, 1);
            f = tc.rev(7, z, z.label);
            c = tc.census(); %#ok<NASGU>
            a = {"zone_type", "radial", "reliability", 50, "mitigation_dB", 0}; %#ok<NASGU>
            [~] = evalc("o = part4_clearing_lists_rev1([], f, tc.links(), a{:}, census=c, ua_test=""boundary"", out_folder=f + ""_b"");");
            [~] = evalc("p = part4_clearing_lists_rev1([], f, tc.links(), a{:}, census=c);");
            u = o.urban_area_order;                         % by people: C 1000, B 700, A 500, D 300, E 80
            tc.verifyEqual(u.area_name, ["Ua C"; "Ua B"; "Ua A"; "Ua D"; "Ua E"]);
            tc.verifyEqual(u.links_to_clear, [1; 3; 1; 0; 1]);
            tc.verifyEqual(u.gmf_numbers_to_move(5), "DOI 10; DOI 9");
            tc.verifyEqual([o.summary.urban_areas_with_zones, o.summary.links_to_clear_urban_areas], [4 5]);
            q = o.zone_area_pairs(o.zone_area_pairs.area_name == "Ua E", :);
            tc.verifyEqual([q.percent_of_area_in_zone, q.tracts_in_zone, q.population_in_zone], [25 0 0], AbsTol=1e-9);
            % By center, Ua E isn't listed. The PEA lists don't depend on the test
            tc.verifyEqual(p.urban_area_order.area_name, ["Ua C"; "Ua B"; "Ua A"; "Ua D"]);
            tc.verifyTrue(all(isnan(p.zone_area_pairs.percent_of_area_in_zone(p.zone_area_pairs.area_type == "urban area"))));
            tc.verifyEqual(o.pea_order, p.pea_order);
            tc.verifyEqual(o.pea_moves, p.pea_moves);
        end

        function urban_area_helper(tc)
            c = tc.census();
            z = {tc.sq(5, 5, 1); tc.sq(16.5, 5, 1); zeros(0, 2)};
            tz = s5_tract_zone_rev1(z, c.tracts(:, 2), c.tracts(:, 3));
            a = p4_urban_areas_rev1(z, c, tz, "boundary", true);
            b = p4_urban_areas_rev1(z, c, tz, "boundary");
            tc.verifyEqual(full(a.hit), logical([1 0 0; 0 0 0; 0 0 0; 0 0 0; 0 1 0]));
            tc.verifyEqual(b.hit, a.hit);                   % the quick test gives the same areas
            tc.verifyEqual(full(b.people(1, 1)), 600);      % T1
            tc.verifyError(@() p4_urban_areas_rev1(z, rmfield(c, "ua_boundary"), tz, "boundary"), "p2p:UrbanAreas");
            tc.verifyError(@() p4_urban_areas_rev1(z(1), c, tz, "center"), "p2p:UrbanAreas");
            c.ua_boundary(1, :) = [];                       % Ua A has a tract and no boundary
            tc.verifyError(@() p4_urban_areas_rev1(z, c, tz, "boundary"), "p2p:UrbanAreas");
        end

        function zone_map(tc)
            % L1_B (9,9.5) 1 is over PEAs 1 and 2. It holds the center of T2, with 300 of Pea A's 900
            % people, 33.3%, and no center in Pea B, 0 of 1000. Land: Pea A is lat 8-10, lon 8.5-10 =
            % 3 of 100 square degrees, 3%; Pea B is lon 10-10.5, 1%.
            % Ua B has all 700 people at (9,9), in the zone: 100%. Land: 1.5 of its 2 degrees of
            % longitude, 75%
            f = tc.part4_folder();
            o = p4_zone_map_rev1(f, "L1_B", basemap="none", census=tc.census());
            tc.verifyEqual(o.zone_id, "L1_B");
            tc.verifyEqual(o.peas.name, ["Pea A"; "Pea B"]);
            tc.verifyEqual(o.peas.people_in_zone, [300; 0]);
            tc.verifyEqual(o.peas.percent_of_people_in_zone, [100/3; 0], AbsTol=1e-9);
            tc.verifyEqual(o.peas.percent_of_land_in_zone, [3; 1], AbsTol=1e-6);
            tc.verifyEqual(o.urban_areas.name, "Ua B");
            tc.verifyEqual(o.urban_areas.people_in_zone, 700);
            tc.verifyEqual(o.urban_areas.percent_of_people_in_zone, 100);
            tc.verifyEqual(o.urban_areas.percent_of_land_in_zone, 75, AbsTol=1e-6);
            tc.verifyEqual(o.file, fullfile(f, "zone_map_L1_B.png"));
            % The key beside the map has 8 rows of text: receiver, settings, heading, 2 PEAs, whole zone, heading, 1 urban area
            i = imread(o.file);
            dark = any(min(i(round(end*0.12):end, round(end*0.65):end, :), [], 3) < 120, 2);
            tc.verifyGreaterThanOrEqual(nnz(diff([false; dark]) == 1), 8);   % rows on top of each other leave 1 or 2; a swatch's outline can add one
            % Most urban areas: L1_A, L1_B, L2_A, and L3_A tie at 1; L1_B has the most PEAs, 2
            for id = ["", "most"]
                tc.verifyEqual(p4_zone_map_rev1(f, id, basemap="none", census=tc.census(), out_folder=tc.Tmp + "/maps").zone_id, "L1_B");
            end
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "maps", "zone_map_L1_B.png")));
            % L5_A is over one PEA and no urban area
            o = p4_zone_map_rev1(f, "L5_A", basemap="none", census=tc.census());
            tc.verifyEqual([height(o.peas), height(o.urban_areas)], [1 0]);
        end

        function zone_map_stops(tc)
            f = tc.part4_folder();
            go = @(id, varargin) p4_zone_map_rev1(f, id, "basemap", "none", "census", tc.census(), varargin{:});
            tc.verifyError(@() go("L9_A"), "p2p:ZoneMap");   % not in the run
            tc.verifyError(@() go("L6_A"), "p2p:ZoneMap");   % over no PEA or urban area
            tc.verifyError(@() go("L1_A", "rev_folder", tc.Tmp), "p2p:ZoneMap");   % not a Rev folder
            tc.verifyError(@() p4_zone_map_rev1(tc.Tmp, "L1_A"), "p2p:ZoneMap");   % not a part 4 folder
        end

        function moves_list(tc)
            z = tc.zone_list();
            o = tc.lists(tc.rev(7, z, z.label));
            m = o.pea_moves;
            tc.verifyEqual(m.study_link_id, ["L1"; "L2"; "L3"; "L4"; "L5"; "L6"; "L7"]);
            tc.verifyEqual(m.rank, [1; 1; 2; 2; 4; NaN; NaN]);
            tc.verifyEqual(m.receivers_in_area, ["B"; "A"; "A"; ""; "A"; ""; ""]);   % L1's A zone isn't in Pea B
            tc.verifyEqual(m.receivers_simulated, ["A; B"; "A"; "A"; ""; "A"; "A"; ""]);
            tc.verifyEqual(m.note, [""; ""; ""; "moves with a link that shares its GMF number"; ""; "intersects no area"; "not simulated"]);
            tc.verifyEqual(m.shares_gmf_number_with(3:4), ["L4"; "L3"]);
            tc.verifyEqual(m.b_transmit_mhz(3), "7150 7350");
            tc.verifyEqual(m.b_transmits_in_band, [true; false; true; false; true; true; false]);
            tc.verifyEqual(m.gmf_number_a(1), "DOI 1");
        end

        function receivers_hear_the_other_end(tc)
            z = tc.zone_list();
            o = tc.lists(tc.rev(7, z, z.label));
            a = o.zone_areas;
            tc.verifyEqual(a.gmf_number_heard(1:2), ["DOI 2"; "DOI 1"]);   % at A, B's number
            tc.verifyEqual(a.gmf_number_other(1:2), ["DOI 1"; "DOI 2"]);
            tc.verifyEqual(a.hears_in_band(1:4), [true; true; false; true]); % L2_A hears 7430 only
            tc.verifyEqual(a.pea_names(1:2), ["Pea A"; "Pea B; Pea A"]);
            tc.verifyEqual(a.urban_area_names(2), "Ua B");
            tc.verifyEqual(a.peas, [1; 2; 1; 1; 1; 0]);
            q = o.zone_area_pairs;
            tc.verifyEqual(height(q), 4 + 6);
            % L1_B covers lat 8-10, lon 8.5-10.5: half of 1 degree by 2 in Pea B (1 of 100)
            i = q.data_label1 == "L1_B" & q.area_name == "Pea B";
            tc.verifyEqual([q.percent_of_area_in_zone(i), q.tracts_in_zone(i), q.population_in_zone(i)], [1 0 0], AbsTol=1e-9);
            i = q.data_label1 == "L1_B" & q.area_name == "Pea A";    % T2, 300 people
            tc.verifyEqual([q.tracts_in_zone(i), q.population_in_zone(i)], [1 300]);
            tc.verifyFalse(any(q.hears_in_band(q.data_label1 == "L2_A")));
        end

        function missing_receivers_are_counted(tc)
            % A hears B's frequencies. In 7125-7400: L1_A, L1_B, L2_B, L3_A, L5_A,
            % L5_B, L6_A, L6_B (8). No zone: L2_B, L5_B, L6_B. L7 and L4 hear nothing in band.
            z = tc.zone_list();
            o = tc.lists(tc.rev(7, z, z.label));
            tc.verifyEqual([o.summary.in_band_receivers, o.summary.in_band_receivers_without_zone], [8 3]);
            tc.verifyEqual(o.receivers_without_zone.study_link_id + "_" + o.receivers_without_zone.receiver_end, ["L2_B"; "L5_B"; "L6_B"]);
            tc.verifyEqual(o.summary.in_band_links_without_zone, 0);
            tc.verifyEqual(o.summary.pea_centroid_without_overlap, 0);
            o = tc.lists(tc.rev(8, z(1, :), z.label(1)));            % L1_A alone: L2, L3, L5, L6 have none
            tc.verifyEqual([o.summary.in_band_receivers_without_zone, o.summary.in_band_links_without_zone], [7 4]);
        end

        function band_edges_and_bad_numbers(tc)
            % 7125 and 7400 are in the band. "N/A" and blank numbers tie nothing together.
            z = tc.zone_list();
            links = tc.links();
            links.("B_Original Freq1")([1 2]) = [7125; 7400];
            links.("A_SITE_Serial Number")(5:6) = "N/A";
            links.("B_SITE_Serial Number")(6:7) = ["", missing];
            f = tc.rev(7, z, z.label);
            [~] = evalc("o = part4_clearing_lists_rev1([], f, links, zone_type=""radial"", reliability=50, mitigation_dB=0, census=tc.census());");
            tc.verifyTrue(all(o.zone_areas.hears_in_band([1 3])));
            tc.verifyEqual(o.pea_moves.rank(ismember(o.pea_moves.study_link_id, ["L5", "L6", "L7"])), [4; NaN; NaN]);
            tc.verifyEqual(o.links_to_check.study_link_id, ["L5"; "L6"; "L7"]);
        end

        function files_are_written(tc)
            z = tc.zone_list();
            f = tc.rev(7, z, z.label);
            o = tc.lists(f);
            tc.verifyEqual(o.folder, fullfile(f + "_part4", "radial_50pct_0dB"));
            back = readtable(fullfile(o.folder, "pea_order.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(back.gmf_numbers_to_move(1), "DOI 1; DOI 2; DOI 3; DOI 4");
            tc.verifyEqual(sheetnames(fullfile(o.folder, "clearing_lists.xlsx")), ["Summary"; "PEAs to clear"; ...
                "Urban areas to clear"; "PEAs with no zone"; "PEA moves"; "Urban area moves"; "Zones"; "Links to check"]);
            x = readtable(fullfile(o.folder, "clearing_lists.xlsx"), Sheet="PEAs to clear", TextType="string");
            tc.verifyEqual(x.area_name, ["Pea B"; "Pea A"; "Pea C"]);
            tc.verifyError(@() part4_clearing_lists_rev1([], f, tc.links(), zone_type="radial", reliability=50, mitigation_dB=0, ...
                census=tc.census(), out_folder=fullfile(f, "x")), "p2p:Part4Inputs");
            tc.verifyError(@() part4_clearing_lists_rev1([], f, tc.links(), zone_type="radial", reliability=50, census=tc.census()), "p2p:Part4Inputs");
        end

        function one_link_only(tc)
            % A workbook with one link: L6 meets no area, then L1 meets PEA 1 and UA1
            links = tc.links();
            z = tc.zone_list();
            f = tc.rev(7, z(6, :), z.label(6));
            [~] = evalc("o = part4_clearing_lists_rev1([], f, links(6, :), zone_type=""radial"", reliability=50, mitigation_dB=0, census=tc.census());");
            tc.verifyEqual([o.summary.no_zone_peas, o.summary.links_to_clear_peas], [4 0]);
            tc.verifyEqual(o.pea_order.gmf_numbers_to_move, strings(4, 1));
            f = tc.rev(8, z(1, :), z.label(1));
            [~] = evalc("o = part4_clearing_lists_rev1([], f, links(1, :), zone_type=""radial"", reliability=50, mitigation_dB=0, census=tc.census());");
            tc.verifyEqual([o.summary.no_zone_peas, o.summary.links_to_clear_peas], [3 1]);
            tc.verifyEqual(o.pea_order.gmf_numbers_to_move(2), "DOI 1; DOI 2");   % Pea A is second
            % Both ends have a zone, so no receiver is missing: find returns rows, 1 by 0
            both = startsWith(z.label, "L1_");
            tc.assertEqual(nnz(both), 2);
            f = tc.rev(9, z(both, :), z.label(both));
            [~] = evalc("o = part4_clearing_lists_rev1([], f, links(1, :), zone_type=""radial"", reliability=50, mitigation_dB=0, census=tc.census());");
            tc.verifySize(o.receivers_without_zone, [0 2]);
            tc.verifyEqual(o.summary.receivers, 2);
        end

        function with_and_without_the_fill(tc)
            % Without the fill, L3_A's zone is gone here (a zone far away), so PEA A
            % and UA2 lose it, and one row of comparison.csv shows each version
            z = tc.zone_list();
            f = tc.rev(7, z, z.label);
            file = fullfile(f, "L3_A", "L3_A_ITM_7_zones.mat");
            zones = load(file).zones;
            zones.radial_unfilled = repmat({tc.sq(-40, -40, 1)}, 2, 1);
            save(file, "zones");
            [~] = evalc("o = part4_clearing_lists_rev1([], f, tc.links(), zone_type=[""radial"", ""radial_unfilled""], reliability=50, mitigation_dB=0, census=tc.census());");
            tc.verifyEqual(o(1).pea_order.links_to_clear(2), 3);
            tc.verifyEqual(o(2).pea_order.links_to_clear(2), 1);     % L1 only
            back = readtable(fullfile(f + "_part4", "comparison.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(back.zone_type, ["radial"; "radial_unfilled"]);
            tc.verifyEqual(back.links_to_clear_peas, [o(1).summary.links_to_clear_peas; o(2).summary.links_to_clear_peas]);
            % A run made before the fill has no unfilled zone
            zones.radial_unfilled = [];
            save(file, "zones");
            tc.verifyError(@() s5_read_rev_zones_rev2(f, "radial_unfilled", 50, 0), "p2p:Step5Inputs");
        end

        function two_rev_folders(tc)
            % Rev8 has L3_A and L5_A, which failed in Rev7
            z = tc.zone_list();
            again = ismember(z.label, ["L3_A", "L5_A"]);
            whole = tc.lists(tc.rev(5, z, z.label));
            f7 = tc.rev(7, z(~again, :), z.label);
            tc.verifyError(@() s5_read_rev_zones_rev2(f7, "radial", 50, 0), "p2p:Step5Inputs");
            f8 = tc.rev(8, z(again, :), z.label(again));
            o = tc.lists([f7; f8]);
            tc.verifyEqual(o.pea_order, whole.pea_order);
            tc.verifyEqual(o.pea_moves, whole.pea_moves);
            tc.verifyEqual(o.zone_areas.source_folder(4), f8);
            % Listed twice in one folder, in both folders, or with another setting: an error
            f6 = tc.rev(6, z(1, :), z.label([1 1]));
            tc.verifyError(@() s5_read_rev_zones_rev2(f6, "radial", 50, 0), "p2p:Step5Inputs");
            f9 = tc.rev(9, z(1, :), z.label(1));
            tc.verifyError(@() s5_read_rev_zones_rev2([f7; f8; f9], "radial", 50, 0), "p2p:Step5Inputs");
            cell_sim_data = load(fullfile(f8, "cell_sim_data.mat")).cell_sim_data;
            cell_sim_data{2, 4} = 31;
            save(fullfile(f8, "cell_sim_data.mat"), "cell_sim_data");
            tc.verifyError(@() s5_read_rev_zones_rev2([f7; f8], "radial", 50, 0), "p2p:Step5Inputs");
        end

        function reader_matches_rev1(tc)
            z = tc.zone_list();
            z.polygon{3} = zeros(0, 2);                              % empty: the 1 km circle
            f = tc.rev(7, z, z.label);
            a = s5_read_rev_zones_rev1(f, 7, "radial", 50, 0);
            b = s5_read_rev_zones_rev2(f, "radial", 50, 0);
            tc.verifyEqual(b(:, ["zone_id", "polygon", "circle_1km"]), a);
            tc.verifyTrue(b.circle_1km(3));
            b = s5_read_rev_zones_rev2(f, "radial", 50, 10);         % the other mitigation is empty everywhere
            tc.verifyTrue(all(b.circle_1km));
        end

        function overlap_rule(tc)
            areas = {[0 0; 0 10; 10 10; 10 0; 0 0; NaN NaN]};
            z = {tc.sq(5, 5, 1); tc.sq(5, 11, 1); tc.sq(5, 10, 1); zeros(0, 2); tc.sq(5, 10.9999, 1); tc.sq(5, 5, 20)};
            s = p4_zone_overlap_rev1(z, areas);
            tc.verifyEqual(full(s(1, [1 3 6])), [0.04 0.02 1], AbsTol=1e-9);
            tc.verifyEqual(full(s(1, [2 4])), [0 0]);                % shares an edge only; empty
            tc.verifyGreaterThan(full(s(1, 5)), 0);                  % a sliver counts
            % A hole isn't part of the area
            holed = {[0 0; 0 10; 10 10; 10 0; 0 0; NaN NaN; 3 3; 7 3; 7 7; 3 7; 3 3]};
            tc.verifyEqual(full(p4_zone_overlap_rev1({tc.sq(5, 5, 1)}, holed)), 0);
            over = [0 179; 0 -179; 2 -179; 2 179; 0 179];
            tc.verifyError(@() p4_zone_overlap_rev1({over}, areas), "p2p:Part4Inputs");
        end

        function shared_numbers(tc)
            g = p4_shared_links_rev1(["1" "2"; "3" "4"; "2" "5"; "6" "5"; "4" "7"; "8" "9"]);
            tc.verifyEqual(g, [1; 2; 1; 1; 2; 3]);                   % chained through 2 and 5
            tc.verifyEqual(p4_shared_links_rev1(["N/A" "1"; "N/A" ""; missing ""; "1" "2"]), [1; 2; 3; 1]);
        end

        function different_paths_are_listed(tc)
            % L3 and L4 share a number and a path. Move L4's far end: listed.
            z = tc.zone_list();
            f = tc.rev(7, z, z.label);
            o = tc.lists(f);
            tc.verifyEqual(height(o.links_to_check), 0);
            % The same path with its ends the other way round isn't listed
            links = tc.links();
            links(4, ["A_LAT_WGS84", "A_LON_WGS84", "B_LAT_WGS84", "B_LON_WGS84"]) = {9.1, 9.1, 9, 9};
            [~] = evalc("o = part4_clearing_lists_rev1([], f, links, zone_type=""radial"", reliability=50, mitigation_dB=0, census=tc.census());");
            tc.verifyEqual(height(o.links_to_check), 0);
            links = tc.links();
            links.B_LON_WGS84(4) = 12;
            [~] = evalc("o = part4_clearing_lists_rev1([], f, links, zone_type=""radial"", reliability=50, mitigation_dB=0, census=tc.census());");
            tc.verifyEqual(o.links_to_check.study_link_id, ["L3"; "L4"]);
        end

        function order_matches_a_walk(tc)
            % Random cases against a plain walk down the order, with ties
            s = RandStream("mrg32k3a", Seed=4);
            for k = 1:30
                m = randi(s, 12);
                n = randi(s, 15);
                hit = rand(s, m, n) < 0.15;
                pop = randi(s, 5, m, 1);
                number = randperm(s, m).';
                group = randi(s, max(1, ceil(0.7*n)), n, 1);
                [o, r] = p4_clearing_order_rev1(hit, pop, number, group);
                gone = false(1, n);
                expect = NaN(n, 1);
                left = (1:m).';
                for q = 1:m
                    c = left(pop(left) == max(pop(left)));
                    [~, i] = min(number(c));
                    a = c(i);
                    left(left == a) = [];
                    need = ismember(group, group(hit(a, :))).';
                    tc.verifyEqual(o.area_row(q), a);
                    tc.verifyEqual(o.links_to_clear(q), nnz(need));
                    tc.verifyEqual(o.new_links(q), nnz(need & ~gone));
                    expect(need & ~gone) = q;
                    gone = gone | need;
                    tc.verifyEqual(o.total_links(q), nnz(gone));
                end
                tc.verifyEqual(r, expect);
            end
        end

        function agrees_with_step5(tc)
            % Urban areas and people: step 5's own code on the zones that are left
            z = tc.zone_list();
            o = tc.lists(tc.rev(7, z, z.label));
            c = tc.census();
            for q = 0:height(o.urban_area_order)
                moved = o.urban_area_moves.study_link_id(o.urban_area_moves.rank <= q);
                left = ~ismember(extractBefore(z.label, "_"), moved);
                t = s5_encumbrance_tables_rev1(s5_tract_zone_rev1(z.polygon(left), c.tracts(:, 2), c.tracts(:, 3)), z.label(left), c);
                if q == 0
                    tc.verifyEqual(t.summary.uncovered_population, o.summary.people_outside);
                    hit = o.urban_area_order.area_name(o.urban_area_order.status ~= "no zone");
                    tc.verifyEqual(sort(t.urban_area.ua_name(t.urban_area.zone_ids ~= "")), sort(hit));
                else
                    done = o.urban_area_order.area_name(1:q);
                    tc.verifyTrue(all(t.urban_area.zone_ids(ismember(t.urban_area.ua_name, done)) == ""));
                    tc.verifyEqual(100*t.summary.uncovered_population/t.summary.total_population, ...
                        o.urban_area_order.percent_outside_after(q), AbsTol=1e-9);
                end
            end
        end
    end
end
