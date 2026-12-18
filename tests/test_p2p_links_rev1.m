classdef test_p2p_links_rev1 < matlab.unittest.TestCase
    %TEST_P2P_LINKS_REV1 Tests for read_p2p_links_rev1 and p2p_receive_sites_rev1.
    %   Synthetic links only; no real link data. Run with:
    %   runtests('test_p2p_links_rev1')

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (Static)
        function links = synthetic_links()
            % L1: B due north of A. L2: B due east of A on the equator.
            % L3: no antenna data. L4: B transmits on 0 MHz.
            n = 4;
            links = table();
            links.("Study LINK ID") = ["L1"; "L2"; "L3"; "L4"];
            links.A_LAT_WGS84 = [40; 0; 35; 30];
            links.A_LON_WGS84 = [-100; 0; -90; -80];
            links.B_LAT_WGS84 = [41; 0; 35.5; 30.5];
            links.B_LON_WGS84 = [-100; 1; -90; -80];
            links.A_RAD_BW = [30; 10; 30; 30];
            links.B_RAD_BW = [30; 10; 30; 30];
            links.("A_Original Freq1") = [7150; 7200; 7250; 7300];
            links.("B_Original Freq1") = [7450; 7500; 7550; 0];
            links.A_ANT_GAIN = [40; 38; NaN; 41];
            links.B_ANT_GAIN = [41; 39; NaN; 41];
            links.A_ANT_DIA = [1.8; 1.2; NaN; 2.4];
            links.B_ANT_DIA = [2.4; 1.2; NaN; 2.4];
            links.A_ANT_HT = [30; 20; NaN; 25];
            links.B_ANT_HT = [40; 20; NaN; 25];
            links.A_ANT_3DBBW = [1.5; 2.4; NaN; 1.2];
            links.B_ANT_3DBBW = [1.2; 2.4; NaN; 1.2];
            links.A_SITE_GND_HT = [100; 5; NaN; 50];
            links.B_SITE_GND_HT = [200; 5; NaN; 50];
            links.Extra_Text = repmat("x", n, 1);
        end

        function file = write_workbook(folder, links, sheet)
            file = fullfile(folder, "links.xlsx");
            writetable(links, file, Sheet=sheet);
        end
    end

    methods (Test)
        function reads_links_and_rows(tc)
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            f = tc.write_workbook(folder, tc.synthetic_links(), "Revised Table for FCC");
            links = read_p2p_links_rev1(1, f);
            tc.verifySize(links, [4, width(tc.synthetic_links()) + 1]);
            tc.verifyEqual(links.("Study LINK ID"), ["L1"; "L2"; "L3"; "L4"]);
            tc.verifyEqual(links.workbook_row, (2:5).', "header in row 1, data from row 2");
        end

        function other_sheet_name(tc)
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            f = tc.write_workbook(folder, tc.synthetic_links(), "Links");
            tc.verifyEqual(height(read_p2p_links_rev1(1, f, sheet="Links")), 4);
        end

        function missing_column_errors(tc)
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            links = removevars(tc.synthetic_links(), "B_ANT_HT");
            f = tc.write_workbook(folder, links, "Revised Table for FCC");
            tc.verifyError(@() read_p2p_links_rev1(1, f), "single_entry:P2PLinks");
        end

        function duplicate_id_errors(tc)
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            links = tc.synthetic_links();
            links.("Study LINK ID")(3) = "L1";
            f = tc.write_workbook(folder, links, "Revised Table for FCC");
            tc.verifyError(@() read_p2p_links_rev1(1, f), "single_entry:P2PLinks");
        end

        function bad_coordinate_errors(tc)
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            links = tc.synthetic_links();
            links.B_LAT_WGS84(2) = 95;
            f = tc.write_workbook(folder, links, "Revised Table for FCC");
            tc.verifyError(@() read_p2p_links_rev1(1, f), "single_entry:P2PLinks");
        end

        function two_sites_with_crossed_frequencies(tc)
            links = tc.synthetic_links();
            links.workbook_row = (2:5).';
            sites = tc.verifyWarning(@() p2p_receive_sites_rev1(1, links), "single_entry:P2PSitesSkipped");
            tc.verifyEqual(sites.data_label1, ["L1_A"; "L2_A"; "L1_B"; "L2_B"; "L4_B"]);
            % Site A receives on B's transmit frequency, site B on A's.
            tc.verifyEqual(sites.rx_freq_mhz, [7450; 7500; 7150; 7200; 7300]);
            tc.verifyEqual(sites.freq_mhz, sites.rx_freq_mhz);
            tc.verifyEqual(sites.rx_height, [30; 20; 40; 20; 25]);
            tc.verifyEqual(sites.rx_ant_gain_mb, [40; 38; 41; 39; 41]);
            tc.verifyEqual(sites.ant_diamter_m, [1.8; 1.2; 2.4; 1.2; 2.4]);
            tc.verifyEqual([sites.far_lat(1), sites.far_lon(1)], [41, -100]);
            tc.verifyEqual(sites.workbook_row, [2; 3; 2; 3; 5]);
        end

        function bearing_points_at_far_site(tc)
            % Known geometry: due north along a meridian, due east on the equator.
            links = tc.synthetic_links();
            links.workbook_row = (2:5).';
            sites = tc.verifyWarning(@() p2p_receive_sites_rev1(1, links), "single_entry:P2PSitesSkipped");
            az = containers.Map(cellstr(sites.data_label1), num2cell(sites.gs_azimuth));
            tc.verifyTrue(az("L1_A") < 1e-9 || az("L1_A") > 360 - 1e-9, "L1_A looks north");
            tc.verifyEqual(az("L1_B"), 180, AbsTol=1e-9);
            tc.verifyEqual(az("L2_A"), 90, AbsTol=1e-9);
            tc.verifyEqual(az("L2_B"), 270, AbsTol=1e-9);
            tc.verifyTrue(all(sites.gs_azimuth >= 0 & sites.gs_azimuth < 360));
        end

        function skipped_sites_listed_with_reason(tc)
            links = tc.synthetic_links();
            links.workbook_row = (2:5).';
            [~, skipped] = tc.verifyWarning(@() p2p_receive_sites_rev1(1, links), "single_entry:P2PSitesSkipped");
            tc.verifyEqual(skipped.data_label1, ["L3_A"; "L4_A"; "L3_B"]);
            tc.verifyEqual(skipped.reason, ["no antenna data"; "no receive frequency"; "no antenna data"]);
            tc.verifyEqual(skipped.workbook_row, [4; 5; 4]);
        end

        function complete_links_no_warning(tc)
            links = tc.synthetic_links();
            links = links(1:2, :);
            links.workbook_row = [2; 3];
            [sites, skipped] = tc.verifyWarningFree(@() p2p_receive_sites_rev1(1, links));
            tc.verifyEqual(height(sites), 4);
            tc.verifyEqual(height(skipped), 0);
        end
    end
end
