classdef test_p2p_receive_sites_rev2 < matlab.unittest.TestCase
    %TEST_P2P_RECEIVE_SITES_REV2 rev1 plus the receive end's antenna manufacturer and model (PLAN_antenna_backlobe.md).
    %   Synthetic links only. Run with: runtests('test_p2p_receive_sites_rev2')

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:SitesSkipped"));
        end
    end

    methods (Test)
        function model_from_the_receive_end(tc)
            % The receiver at site A uses the A antenna; at site B, the B antenna
            links = test_p2p_links_rev1.synthetic_links();
            links.workbook_row = (2:5).';   % read_p2p_links_rev1 adds it
            links.A_ANT_MF = ["MakerA"; "MakerA"; ""; "MakerC"];
            links.A_ANT_MODEL = ["A-1"; "A-2"; ""; "A-4"];
            links.B_ANT_MF = ["MakerB"; "MakerB"; ""; "MakerC"];
            links.B_ANT_MODEL = ["B-1"; "B-2"; ""; "B-4"];
            s = p2p_receive_sites_rev2(1, links);
            tc.verifyEqual(s.ant_model(s.data_label1 == "L1_A"), "A-1");
            tc.verifyEqual(s.ant_model(s.data_label1 == "L1_B"), "B-1");
            tc.verifyEqual(s.ant_manufacturer(s.data_label1 == "L2_B"), "MakerB");
        end

        function columns_optional(tc)
            % RP-02: a workbook without the columns gives blank model and manufacturer
            links = test_p2p_links_rev1.synthetic_links();
            links.workbook_row = (2:5).';   % read_p2p_links_rev1 adds it
            s = p2p_receive_sites_rev2(1, links);
            tc.verifyEqual(unique(s.ant_model), "");
            tc.verifyEqual(unique(s.ant_manufacturer), "");
        end

        function same_as_rev1_otherwise(tc)
            links = test_p2p_links_rev1.synthetic_links();
            links.workbook_row = (2:5).';   % read_p2p_links_rev1 adds it
            [s1, k1] = p2p_receive_sites_rev1(1, links);
            [s2, k2] = p2p_receive_sites_rev2(1, links);
            tc.verifyEqual(s2(:, s1.Properties.VariableNames), s1);
            tc.verifyEqual(k2, k1);
        end
    end
end
