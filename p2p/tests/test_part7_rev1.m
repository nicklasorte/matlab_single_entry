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
            tc.verifyEqual(o.urban_areas.urban_area_name, ["Ua C"; "Ua B"; "Ua A"; "Ua D"]);
            tc.verifyEqual(o.urban_areas.study_link_ids, ["L2"; "L1; L3"; "L1"; ""]);
            tc.verifyEqual(o.urban_areas.links, [1; 2; 1; 0]);
            % PEAs: B 1000 has L1 too, which holds none of its tracts, and C 50 has L5 the same way
            tc.verifyEqual(o.peas.pea_name, ["Pea B"; "Pea A"; "Pea D"; "Pea C"]);
            tc.verifyEqual(o.peas.study_link_ids, ["L1; L2"; "L1; L3"; ""; "L5"]);
            tc.verifyEqual(o.peas.link_gmf_numbers(4), "DOI 9 / DOI 10");
            % Links: L1 holds T1 and T2 (600 + 300), in 2 urban areas, and meets 2 PEAs
            tc.verifyEqual(o.links{:, ["receivers_simulated", "tracts", "people", "urban_areas", "peas"]}, ...
                [2 2 900 2 2; 1 1 1000 1 1; 1 1 300 1 1; 0 0 0 0 0; 1 0 0 0 1; 1 0 0 0 0; 0 0 0 0 0]);
            tc.verifyEqual(o.links.shares_gmf_number_with(3:4), ["L4"; "L3"]);
            s = o.summary;
            tc.verifyEqual([s.receivers, s.links_in_workbook, s.links_simulated, s.links_over_a_pea], [6 7 5 4]);
            tc.verifyEqual([s.tracts, s.tracts_encumbered, s.urban_areas_encumbered, s.peas_encumbered], [5 3 3 3]);
        end

        function the_workbook_reads_back(tc)
            o = tc.part7(test_part4_rev1.links());
            tc.verifyEqual(o.folder, fullfile(tc.Rev + "_part7", "radial_50pct_0dB"));
            f = fullfile(o.folder, "encumbrance.xlsx");
            tc.verifyEqual(sheetnames(f), ["Census tracts"; "Urban areas"; "PEAs"; "Links"; "Summary"]);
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
        end
    end
end
