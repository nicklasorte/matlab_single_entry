classdef test_part7_rev1 < matlab.unittest.TestCase
    %TEST_PART7_REV1 Part 7: the links over each census tract, urban area, and PEA, as a workbook.
    %   Uses test_part4_rev1's made-up tracts, areas, and links. Zones:
    %     L1_A holds T1, in PEA 1. L1_B holds T2 and crosses into PEA 2, with no tract of it
    %     L2_A holds T3, in PEA 2. L3_A holds T2, in PEA 1. L5_A is in PEA 3, with no tract
    %     L6_A is in no area. L4 (shares a GMF number with L3) and L7 aren't simulated
    %   Run with: runtests('test_part7_rev1')

    properties
        Tmp
        Rev
    end

    methods (TestClassSetup)
        function paths(tc)
            here = fileparts(mfilename("fullpath"));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture({char(fullfile(fileparts(here), "src")), char(here)}));
        end
    end

    methods (TestMethodSetup)
        function rev_folder(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            tc.Rev = fullfile(tc.Tmp, "Rev7");
            mkdir(tc.Rev);
            label = ["L1_A"; "L1_B"; "L2_A"; "L3_A"; "L5_A"; "L6_A"];
            sq = @test_part4_rev1.sq;
            polygon = {sq(5, 5, 1); sq(9, 9.5, 1); sq(5, 15, 1); sq(9, 9, 0.5); sq(5, 28, 1); sq(-20, -20, 1)};
            cell_sim_data = [{'data_label1', 'latitude', 'longitude', 'rx_height'}; cellstr(label), repmat({5, 5, 30}, 6, 1)];
            save(fullfile(tc.Rev, "cell_sim_data.mat"), "cell_sim_data");
            for k = 1:6
                mkdir(fullfile(tc.Rev, label(k)));
                zones = table(0, 50, 1, polygon(k), polygon(k), polygon(k), ...
                    VariableNames=["mitigation_dB", "reliability", "n_kept", "convex", "radial", "radial_unfilled"]);
                save(fullfile(tc.Rev, label(k), label(k) + "_ITM_7_zones.mat"), "zones");
            end
        end
    end

    methods
        function o = part7(tc, links, varargin)
            [~] = evalc("o = part7_encumbrance_workbook_rev1([], tc.Rev, links, ""zone_type"", ""radial"", ""reliability"", 50, ""mitigation_dB"", 0, ""census"", test_part4_rev1.census(), varargin{:});");
        end
    end

    methods (Test)
        function worked_out_by_hand(tc)
            o = tc.part7(test_part4_rev1.links());
            % Every tract has a row, with or without a link; geo IDs keep their leading zero
            tc.verifyEqual(o.tracts.geo_id, ["01001000001"; "01001000002"; "01001000003"; "01001000004"; "72001000005"]);
            tc.verifyEqual(o.tracts.links, [1; 2; 1; 0; 0]);
            tc.verifyEqual(o.tracts.link_gmf_numbers, ["DOI 1 / DOI 2"; "DOI 1 / DOI 2; DOI 5 / DOI 6"; "DOI 3 / DOI 4"; ""; ""]);
            tc.verifyEqual(o.tracts.study_link_ids, ["L1"; "L1; L3"; "L2"; ""; ""]);
            tc.verifyEqual(o.tracts.pea_number, [1; 1; 2; 3; 4]);
            tc.verifyEqual(o.tracts.urban_area_number, [1; 2; 3; NaN; 4]);
            % Urban areas by the published count: C 1000 (T3), B 700 (T2), A 500 (T1), D 300 (T5)
            tc.verifyEqual(o.urban_areas.urban_area_name, ["Ua C"; "Ua B"; "Ua A"; "Ua D"; "Ua E"]);
            tc.verifyEqual(o.urban_areas.study_link_ids, ["L2"; "L1; L3"; "L1"; ""; ""]);
            tc.verifyEqual(o.urban_areas.links, [1; 2; 1; 0; 0]);
            % PEAs: B 1000 has L1 too, which holds none of its tracts, and C 50 has L5 the same way
            tc.verifyEqual(o.peas.pea_name, ["Pea B"; "Pea A"; "Pea D"; "Pea C"]);
            tc.verifyEqual(o.peas.study_link_ids, ["L1; L2"; "L1; L3"; ""; "L5"]);
            tc.verifyEqual(o.peas.link_gmf_numbers(4), "DOI 9 / DOI 10");
            % Links: L1 holds T1 and T2 (600 + 300), in 2 urban areas, and meets 2 PEAs
            tc.verifyEqual(o.links{:, ["receivers_simulated", "tracts", "people", "urban_areas", "peas"]}, ...
                [2 2 900 2 2; 1 1 1000 1 1; 1 1 300 1 1; 0 0 0 0 0; 1 0 0 0 1; 1 0 0 0 0; 0 0 0 0 0]);
            tc.verifyEqual(o.links.shares_gmf_number_with(3:4), ["L4"; "L3"]);
            % A transmits at 7300 MHz in L1, L2, L5, and L6, and at 7600 in the rest. B is in
            % the band at 7200 (L1, L5, L6) and 7150 (L3), not at 7430 (L2)
            tc.verifyEqual(double(o.links{:, ["a_center_in_band", "b_center_in_band"]}), [1 1; 1 0; 0 1; 0 0; 1 1; 1 1; 0 0]);
            % L4 shares a number with L3, so it moves wherever L3 does: T2, Ua B, and Pea A
            tc.verifyEqual(o.tracts.links_to_move, [1; 3; 1; 0; 0]);
            tc.verifyEqual(o.tracts.also_move_study_link_ids, [""; "L4"; ""; ""; ""]);
            tc.verifyEqual(o.urban_areas.links_to_move, [1; 3; 1; 0; 0]);
            tc.verifyEqual(o.peas.links_to_move, [2; 3; 0; 1]);
            tc.verifyEqual(o.peas.also_move_gmf_numbers, [""; "DOI 5 / DOI 7"; ""; ""]);
            s = o.summary;
            tc.verifyEqual([s.receivers, s.links_in_workbook, s.links_simulated, s.links_over_a_pea], [6 7 5 4]);
            tc.verifyEqual([s.tracts, s.tracts_encumbered, s.urban_areas_encumbered, s.peas_encumbered], [5 3 3 3]);
        end

        function the_workbook_reads_back(tc)
            o = tc.part7(test_part4_rev1.links());
            tc.verifyEqual(o.folder, fullfile(tc.Rev + "_part7", "radial_50pct_0dB"));
            f = fullfile(o.folder, "encumbrance.xlsx");
            tc.verifyEqual(sheetnames(f), ["Census tracts"; "Urban areas"; "PEAs"; "Links"; "Read me"]);
            x = readtable(f, Sheet="Census tracts", TextType="string");
            tc.verifyEqual(height(x), 5);
            tc.verifyEqual(string(x.geo_id), o.tracts.geo_id);    % text, so the leading zero stays
            tc.verifyEqual(x.links, o.tracts.links);
            tc.verifyEqual(x.link_gmf_numbers(2), "DOI 1 / DOI 2; DOI 5 / DOI 6");
            x = readtable(f, Sheet="PEAs", TextType="string");
            tc.verifyEqual(x.study_link_ids(1:2), ["L1; L2"; "L1; L3"]);
            x = readtable(fullfile(o.folder, "encumbrance_urban_areas.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(x.links, o.urban_areas.links);
            % The same areas and links as part 4's lists
            [~] = evalc("p = part4_clearing_lists_rev1([], tc.Rev, test_part4_rev1.links(), zone_type=""radial"", reliability=50, mitigation_dB=0, census=test_part4_rev1.census());");
            q = p.zone_area_pairs(p.zone_area_pairs.area_type == "PEA", :);
            q = unique(table(extractBefore(q.data_label1, "_"), q.area_number, VariableNames=["link", "pea"]));
            tc.verifyEqual(sum(o.peas.links), height(q));
            [~, at] = ismember(o.peas.pea_number, p.pea_order.area_number);
            tc.verifyEqual(o.peas.links_to_move, p.pea_order.links_to_clear(at));
            % The Read me sheet says what it is and what it was made from
            x = readtable(f, Sheet="Read me", TextType="string");
            tc.verifyTrue(startsWith(x.meaning(x.item == "Status"), "DRAFT//PRE-DECISIONAL"));
            tc.verifyEqual(x.meaning(x.item == "Rev folders"), "Rev7");
            tc.verifyEqual(x.meaning(x.item == "peas_encumbered"), "3");
        end

        function simple_workbook(tc)
            % links_by_area.xlsx: one row per area, one list of links, and names, not numbers
            links = test_part4_rev1.links();
            links.("A_SITE_Serial Number")(3) = "DOI 1";               % L3 has L1's two numbers
            links.("B_SITE_Serial Number")(3) = "DOI 2";
            o = tc.part7(links);
            f = fullfile(o.folder, "links_by_area.xlsx");
            tc.verifyEqual(sheetnames(f), ["Read me"; "PEAs"; "Urban areas"; "Census tracts"; "Links in several areas"; "Links, both ends"]);
            tail = ["Links", "P2P links (GMF numbers)", "Study link numbers"];
            place = ["Latitude", "Longitude", "Population"];
            share = ["Land encumbered", "People encumbered"];
            P = readcell(f, Sheet="PEAs");
            tc.verifyEqual(string(P(1, :)), ["PEA number", "PEA", place, share, tail]);
            % L1 is over PEAs A and B, so it's in both rows. In A, L1 and L3 have the same numbers
            tc.verifyEqual(string(P(2:3, [1 2 8 9 10])), ["2", "Pea B", "2", "DOI 1 / DOI 2; DOI 3 / DOI 4", "L1; L2"; ...
                "1", "Pea A", "2", "DOI 1 / DOI 2 (2 links)", "L1; L3"]);
            tc.verifyEqual(cell2mat(P(2:5, 3:4)), [5 15; 5 5; 25 5; 5 25]);     % B, A, D, C
            tc.verifyTrue(ismissing(P{4, 9}) && ismissing(P{4, 10}) && P{4, 8} == 0);
            U = readcell(f, Sheet="Urban areas");
            tc.verifyEqual(string(U(1, :)), ["Urban area number", "Urban area", place, share, tail]);
            tc.verifyEqual(cell2mat(U(2:6, 3:4)), [5 15; 9 9; 5 5; 25 5; 15 5]);   % C, B, A, D, E
            T = readcell(f, Sheet="Census tracts");
            tc.verifyEqual(string(T(1, :)), ["Census tract", "PEA number", "PEA", "Urban area number", "Urban area", place, share(1), tail]);
            tc.verifyTrue(all(cellfun(@(v) isa(v, "missing"), T(2:end, 9))));          % no share with the center rule
            tc.verifyEqual(string(T(2, 1:5)), ["01001000001", "1", "Pea A", "1", "Ua A"]);
            tc.verifyEqual(cell2mat(T(2:6, 6:7)), [5 5; 9 9; 5 15; 5 25; 25 5]);
            tc.verifyTrue(ismissing(T{5, 4}) && ismissing(T{5, 5}));                          % T4 is in no urban area
            % L1 is over PEAs B and A, urban areas B and A, and T1 and T2. L2, L3, and L5 have one
            % PEA each; L5 has no urban area or tract. So only L1 is over two or more
            S = readcell(f, Sheet="Links in several areas");
            tc.verifyEqual(string(S(1, 1:4)), ["Links over", "At least one", "Two or more", "Most for one link"]);
            tc.verifyEqual(string(S(2:4, 1)), ["PEAs"; "Urban areas"; "Census tracts"]);
            tc.verifyEqual(cell2mat(S(2:4, 2:4)), [4 1 2; 3 1 2; 3 1 2]);
            tc.verifyEqual(string(S(6, :)), ["Study link number", "GMF numbers", "PEAs", "Urban areas", "Census tracts", "PEA numbers", "Urban area numbers", "Census tract numbers"]);
            tc.verifySize(S, [7 8]);
            tc.verifyEqual(string(S(7, :)), ["L1", "DOI 1 / DOI 2", "2", "2", "2", "2; 1", "2; 1", "01001000001; 01001000002"]);
        end

        function shares_and_link_ends(tc)
            % Land is measured on longitude and the sine of latitude. In Pea A (0 to 10 by 0 to
            % 10), L1_A is 4 to 6 by 4 to 6. L1_B is 8 to 10 by 8.5 to 10, and L3_A is 8.5 to
            % 9.5 by 8.5 to 9.5, inside it. The union counts L3_A once
            links = test_part4_rev1.links();
            links.("A_Original Freq1")(6) = 7500;                      % B of L6 listens at 7500 only
            links.("B_Original Freq1")(5) = NaN;                       % A of L5 has no frequency
            o = tc.part7(links, "max_rx_freq_mhz", 7450);
            w = @(a, b) sind(b) - sind(a);
            all_of = 10*w(0, 10);
            near = @(got, want) tc.verifyEqual(got, want, AbsTol=1e-9);
            % Order: Pea B, A, D, C. B has L2 (4 to 6 by 14 to 16) and 0.5 of L1_B
            near(o.peas.land_encumbered, [(2*w(4, 6) + 0.5*w(8, 10))/all_of; (2*w(4, 6) + 1.5*w(8, 10))/all_of; 0; 2*w(4, 6)/all_of]);
            % T3 is in L2, T1 and T2 are in L1, and T4 (Pea C, 5 by 25) isn't in L5 (27 to 29)
            near(o.peas.people_encumbered, [1; 1; 0; 0]);
            % Ua C and A are inside their zones; B is 8 to 10 by 8 to 10, under L1_B from 8.5
            near(o.urban_areas.land_encumbered, [1; 0.75; 1; 0; 0]);
            near(o.urban_areas.people_encumbered, [1; 1; 1; 0; 0]);    % by the points of the blocks
            f = fullfile(o.folder, "links_by_area.xlsx");
            P = readcell(f, Sheet="PEAs");
            near(cell2mat(P(2:5, 6:7)), [o.peas.land_encumbered, o.peas.people_encumbered]);
            % Every link, over an area or not, with both ends. A end listens to what B sends
            E = readcell(f, Sheet="Links, both ends");
            tc.verifyEqual(string(E(1, :)), ["Study link number", "GMF number, end A", "GMF number, end B", "End A listens at (MHz)", ...
                "End B listens at (MHz)", "Zone at end A", "Zone at end B", "PEAs", "Urban areas", "Census tracts"]);
            tc.verifySize(E, [8 10]);
            tc.verifyEqual(string(E(2, :)), ["L1", "DOI 1", "DOI 2", "7200", "7300", "Yes", "Yes", "2", "2", "2"]);
            tc.verifyEqual(string(E(4, 4:7)), ["7150 7350", "7600", "Yes", "No: listens above 7450 MHz"]);
            tc.verifyEqual(string(E(6, 6:7)), ["Yes", "No: not in the run"]);   % L5: its B end hears 7300
            tc.verifyTrue(ismissing(E{6, 4}));
            tc.verifyEqual(string(E(5, 6:7)), ["No: listens above 7450 MHz", "No: listens above 7450 MHz"]);   % L4: 7650 and 7600
            % The Read me says which rules were used, and names no files
            R = readcell(f, Sheet="Read me");
            txt = join(string(R(~cellfun(@(v) isa(v, "missing"), R))));
            tc.verifyTrue(contains(txt, "2 of the 7 links"));          % L4 and L7 have no zone
            tc.verifyTrue(contains(txt, "overlaps any part of the urban area"));
            tc.verifyTrue(contains(txt, "center point of the tract"));
            tc.verifyFalse(contains(txt, [".xlsx", ".csv", ".mat"]));
        end

        function boundary_and_center_options(tc)
            % A zone at (9, 9.5) with half a degree of reach would miss a center at (9, 9) but
            % touch the boundary. Here L5_A, 4 to 6 by 27 to 29, moves to 25.5 to 27.5: it misses
            % T4's center (5, 25) and overlaps its boundary (24 to 26)
            file = fullfile(tc.Rev, "L5_A", "L5_A_ITM_7_zones.mat");
            zones = load(file).zones;
            zones.radial{1} = test_part4_rev1.sq(5, 26.5, 1);
            save(file, "zones");
            % L6_A moves over Ua E, which has no tract: 14 to 16 by 5.5 to 7.5
            file = fullfile(tc.Rev, "L6_A", "L6_A_ITM_7_zones.mat");
            zones.radial{1} = test_part4_rev1.sq(15, 6.5, 1);
            save(file, "zones");
            links = test_part4_rev1.links();
            o = tc.part7(links);                                       % urban areas by boundary, tracts by center
            tc.verifyEqual(o.urban_areas.study_link_ids(5), "L6");
            tc.verifyEqual(o.tracts.study_link_ids(4), "");
            o = tc.part7(links, "tract_test", "boundary", "ua_test", "center");
            tc.verifyEqual(height(o.urban_areas), 4);                  % Ua E has no tract to test
            tc.verifyEqual(o.tracts.study_link_ids(4), "L5");
            % T2 is 8 to 10 by 8 to 10. L2 (4 to 6 by 14 to 16) is exactly T3. T5 has no
            % boundary, so its center decides, and no zone holds it
            tc.verifyEqual(o.tracts.study_link_ids([1 2 3 5]), ["L1"; "L1; L3"; "L2"; ""]);
            % L5_A covers 25.5 to 26 of T4's 24 to 26. L1_B covers T2 from 8.5. T5 has no shape
            tc.verifyEqual(o.tracts.land_encumbered, [1; 0.75; 1; 0.25; NaN], AbsTol=1e-9);
            f = fullfile(o.folder, "links_by_area.xlsx");
            T = readcell(f, Sheet="Census tracts");
            tc.verifyEqual(cell2mat(T(2:5, 9)), [1; 0.75; 1; 0.25], AbsTol=1e-9);
            tc.verifyTrue(ismissing(T{6, 9}));
            R = readcell(f, Sheet="Read me");
            txt = join(string(R(~cellfun(@(v) isa(v, "missing"), R))));
            tc.verifyTrue(contains(txt, "overlaps any part of the tract, or covers its center point"));
            tc.verifyTrue(contains(txt, "don't add up tract populations"));
            % L6_A simulated with nothing to protect: the 1 km circle stands in, and the tab says so
            file = fullfile(tc.Rev, "L6_A", "L6_A_ITM_7_zones.mat");
            zones = load(file).zones;
            zones.n_kept(1) = 0;
            save(file, "zones");
            q = tc.part7(links);
            tc.verifyEqual(q.links.a_zone_is_1km_circle, [false(5, 1); true; false]);
            E = readcell(fullfile(q.folder, "links_by_area.xlsx"), Sheet="Links, both ends");
            tc.verifyEqual(string(E{7, 6}), "Yes: 1 km circle only");
            tc.verifyTrue(all(contains(o.maps.notes, "whole tracts that the zone overlaps")));   % not tract centers
        end

        function simple_lists(tc)
            % A repeat isn't always next to its twin; the study links follow the order of the pairs
            c = test_part4_rev1.census();
            o = tc.part7(test_part4_rev1.links());
            f = fullfile(tc.Tmp, "simple.xlsx");
            o.peas.links(1) = 3;
            o.peas.link_gmf_numbers(1) = "A 1 / A 2; B 1 / B 2; A 1 / A 2";
            o.peas.study_link_ids(1) = "L1; L2; L3";
            o.links.peas(3) = 2;                                       % L3 is over PEA A too
            o.urban_areas.urban_area_number = o.urban_areas.urban_area_number + 10;   % not the PEAs' numbers
            o.tracts.urban_area_number = o.tracts.urban_area_number + 10;
            c.ua_boundary(:, 2) = num2cell(cell2mat(c.ua_boundary(:, 2)) + 10);
            s = p7_simple_links_rev1(o, c, f);
            tc.verifyEqual(s.shared_links.("PEA numbers")(1), "2; 1");
            tc.verifyEqual(s.shared_links.("Urban area numbers")(1), "12; 11");
            tc.verifyEqual(s.peas.("P2P links (GMF numbers)")(1), "A 1 / A 2 (2 links); B 1 / B 2");
            tc.verifyEqual(s.peas.("Study link numbers")(1), "L1; L3; L2");
            tc.verifyEqual(s.shared_links.("Study link number"), ["L1"; "L3"]);
            tc.verifyEqual(s.shared{1, 2:4}, [4 2 2]);
            % 2,501 tracts of one link go on in a second column
            big = o;
            big.tracts = repmat(o.tracts(1, :), 2501, 1);              % T1: only L1
            big.tracts.geo_id = compose("%011d", (1:2501).');
            big.links.tracts = [2501; zeros(6, 1)];
            s = p7_simple_links_rev1(big, c, f);
            tc.verifyEqual(strlength(s.shared_links.("Census tract numbers")(1)), 2500 * 13 - 2);
            tc.verifyEqual(s.shared_links.("Census tract numbers, continued 1")(1), "00000002501");
            bad = o;
            bad.peas.links(1) = 2;                                     % the count and the list differ
            tc.verifyError(@() p7_simple_links_rev1(bad, c, f), "p2p:Part7Simple");
            bad = o;
            bad.links.peas(2) = 5;                                     % the links table disagrees
            tc.verifyError(@() p7_simple_links_rev1(bad, c, f), "p2p:Part7Simple");
            bad = o;
            bad.tracts.pea_number(1) = 99;                             % no such PEA
            tc.verifyError(@() p7_simple_links_rev1(bad, c, f), "p2p:Part7Simple");
        end

        function maps_of_the_link_over_the_most_peas(tc)
            links = test_part4_rev1.links();
            o = tc.part7(links);
            m = o.maps;
            tc.verifyEqual(m.link, "L1");                              % 2 PEAs; the others have 1 at most
            tc.verifyEqual(m.files, fullfile(o.folder, ["most_PEAs_link_map_PEAs.png"; "most_PEAs_link_map_urban_areas.png"]));
            tc.verifyTrue(all(isfile(m.files)));
            tc.verifyTrue(all(contains(m.notes, "tracts whose center is in the zone")));
            % L1_A is 2 by 2 degrees, all in Pea A (10 by 10). L1_B is 8 to 10 by 8.5 to 10.5: 1.5
            % wide in A and 0.5 in B. T1 and T2 (600 + 300) are in A, and no tract of B is in the zone
            w = @(a, b) sind(b) - sind(a);                             % equal-area height
            tc.verifyEqual(m.peas.number, [1; 2]);
            tc.verifyEqual(m.peas.people_in_zone, [900; 0]);
            tc.verifyEqual(m.peas.covered_pct, 100*[2*w(4, 6) + 1.5*w(8, 10); 0.5*w(8, 10)] / (10*w(0, 10)), RelTol=1e-9);
            % Ua A is under L1_A whole. Ua B is 8 to 10 by 8 to 10: 1.5 of 2 wide
            tc.verifyEqual(m.urban_areas.number, [1; 2]);
            tc.verifyEqual(m.urban_areas.covered_pct, [100; 75], RelTol=1e-9);
            tc.verifyEqual(m.urban_areas.people_in_zone, [600; 300]);
            % A link by name, over a PEA and no urban area: one map
            zones = s5_read_rev_zones_rev2(tc.Rev, "radial", 50, 0);
            c = test_part4_rev1.census();
            n = p7_link_maps_rev1(o, c, zones, links, tc.Tmp, link="L5");
            tc.verifyEqual(n.files, fullfile(tc.Tmp, "L5_map_PEAs.png"));
            wide = imfinfo(n.files).Width;
            p7_link_maps_rev1(o, c, zones, links, tc.Tmp, link="L5", map_only=true);
            tc.verifyLessThan(imfinfo(n.files).Width, 0.75*wide);      % no table beside it
            tc.verifyError(@() p7_link_maps_rev1(o, c, zones, links, tc.Tmp, link="L6"), "p2p:Part7Map");   % over no PEA
            tc.verifyError(@() p7_link_maps_rev1(o, c, zones, links, tc.Tmp, link="L9"), "p2p:Part7Map");
            % The most PEAs first, then urban areas; no link over a PEA draws nothing
            o.links.peas(:) = 1;
            o.links.urban_areas(:) = [1 0 2 0 0 0 0];
            tc.verifyEqual(p7_link_maps_rev1(o, c, zones, links, tc.Tmp).link, "L3");
            o.links.peas(:) = 0;
            tc.verifyEmpty(p7_link_maps_rev1(o, c, zones, links, tc.Tmp).files);
            % A failed map leaves the workbooks and warns
            links.A_LAT_WGS84(1) = NaN;
            [~] = evalc("tc.verifyWarning(@() part7_encumbrance_workbook_rev1([], tc.Rev, links, zone_type=""radial"", reliability=50, mitigation_dB=0, census=c), ""p2p:Part7Map"")");
            tc.verifyTrue(isfile(fullfile(o.folder, "links_by_area.xlsx")));
        end

        function reruns_folders_and_mitigations(tc)
            % A rerun replaces the workbook: with no L5 zone, only 2 PEAs are encumbered, and
            % a sheet that someone added is gone
            links = test_part4_rev1.links();
            o = tc.part7(links, "source", "links.xlsx");
            f = fullfile(o.folder, "encumbrance.xlsx");
            writetable(table(1), f, Sheet="Old");
            o = tc.part7(links);
            tc.verifyFalse(any(sheetnames(f) == "Old"));
            % Two Rev folders: L2_B, over PEA 4 and T5, is in the second
            rev8 = fullfile(tc.Tmp, "Rev8");
            mkdir(fullfile(rev8, "L2_B"));
            cell_sim_data = {'data_label1', 'latitude', 'longitude', 'rx_height'; 'L2_B', 5, 5, 30};
            save(fullfile(rev8, "cell_sim_data.mat"), "cell_sim_data");
            sq = @test_part4_rev1.sq;
            % At 10 dB its zone moves off T5 (25, 5) but stays in PEA 4
            polygon = {sq(25, 5, 1); sq(22, 5, 1)};
            zones = table([0; 10], [50; 50], [1; 1], polygon, polygon, polygon, ...
                VariableNames=["mitigation_dB", "reliability", "n_kept", "convex", "radial", "radial_unfilled"]);
            save(fullfile(rev8, "L2_B", "L2_B_ITM_8_zones.mat"), "zones");
            [~] = evalc("p = part7_encumbrance_workbook_rev1([], [tc.Rev; rev8], links, zone_type=""radial"", reliability=50, mitigation_dB=0, census=test_part4_rev1.census());");
            tc.verifyEqual(p.summary.receivers, 7);
            tc.verifyEqual(p.peas.study_link_ids(3), "L2");        % Pea D
            tc.verifyEqual(p.links.receivers_simulated(2), 2);
            tc.verifyEqual(o.peas.links(3), 0);
            [~] = evalc("p = part7_encumbrance_workbook_rev1([], rev8, links, zone_type=""radial"", reliability=50, mitigation_dB=[0 10], census=test_part4_rev1.census());");
            tc.verifyEqual(arrayfun(@(q) q.tracts.links(5), p), [1; 0]);
            tc.verifyEqual(arrayfun(@(q) q.peas.links(3), p), [1; 1]);
            c = readtable(fullfile(rev8 + "_part7", "comparison.csv"));
            tc.verifyEqual(c.mitigation_dB, [0; 10]);
        end

        function long_cells_and_bad_inputs(tc)
            % A cell over Excel's limit points to the CSV file, which has it whole
            links = test_part4_rev1.links();
            links.("A_SITE_Serial Number")(2) = "DOI " + join(repmat("9", 1, 33000), "");
            [~, w] = evalc("tc.verifyWarning(@() part7_encumbrance_workbook_rev1([], tc.Rev, links, zone_type=""radial"", reliability=50, mitigation_dB=0, census=test_part4_rev1.census()), ""p2p:Part7Cell"")");
            x = readtable(fullfile(w.folder, "encumbrance.xlsx"), Sheet="Census tracts", TextType="string");
            tc.verifyEqual(x.link_gmf_numbers(3), "Too long for Excel: see the CSV file");
            tc.verifyGreaterThan(strlength(w.tracts.link_gmf_numbers(3)), 33000);
            links = test_part4_rev1.links();
            tc.verifyError(@() part7_encumbrance_workbook_rev1([], tc.Rev, links, zone_type="radial", reliability=50), "p2p:Part7Inputs");
            tc.verifyError(@() tc.part7(links, "out_folder", fullfile(tc.Rev, "x")), "p2p:Part7Inputs");
            tc.verifyError(@() tc.part7(links([1 2 4:7], :)), "p2p:Part7Inputs");   % L3 ran but isn't listed
            % Numbers with no digit read as none; a separator inside a number is an error
            links.("B_SITE_Serial Number")(1:2) = ["N/A"; missing];
            o = tc.part7(links);
            tc.verifyEqual(o.tracts.link_gmf_numbers([1 3]), ["DOI 1 / (none)"; "DOI 3 / (none)"]);
            links.("A_SITE_Serial Number")(1) = "DOI 1; DOI 2";
            tc.verifyError(@() tc.part7(links), "p2p:Part7Inputs");
            c = test_part4_rev1.census();
            c.tracts(2, 1) = c.tracts(1, 1);
            tc.verifyError(@() part7_encumbrance_workbook_rev1([], tc.Rev, test_part4_rev1.links(), zone_type="radial", reliability=50, mitigation_dB=0, census=c), "p2p:Part7Inputs");
        end
    end
end
