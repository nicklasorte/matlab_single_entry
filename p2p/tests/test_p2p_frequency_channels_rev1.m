classdef test_p2p_frequency_channels_rev1 < matlab.unittest.TestCase
    %TEST_P2P_FREQUENCY_CHANNELS_REV1 Every assigned frequency of a link in cell_sim_data.
    %   A link can have two transmit frequencies at each end (Original Freq1
    %   and Freq2; Freq3 and Freq4 are rare). Each end receives the other
    %   end's (Nick, 2026-12-22). Synthetic links only. Run with:
    %   runtests('test_p2p_frequency_channels_rev1')

    properties
        Tmp
    end

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "tests")));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
        end
    end

    methods (TestMethodSetup)
        function tmp(tc)
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:LaterFrequencyUsed"));
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:SitesSkipped"));
        end
    end

    methods (Static)
        function links = links4()
            % L1: A sends 7465 and 8400; B sends 7600 and 7300 (B's second is in the band).
            % L2: one frequency each way. L3: no antenna data.
            % L4: A sends 7300; B sends 0 first and 7500 second.
            links = test_p2p_links_rev1.synthetic_links();
            links.("A_Original Freq1") = [7465; 7200; 7250; 7300];
            links.("B_Original Freq1") = [7600; 7500; 7550; 0];
            links.("A_Original Freq2") = [8400; NaN; NaN; NaN];
            links.("B_Original Freq2") = [7300; NaN; NaN; 7500];
        end
        function v = value(c, label, name)
            v = c{string(c(:, strcmp(c(1, :), 'data_label1'))) == label, strcmp(c(1, :), name)};
        end
    end

    methods (Test)
        function each_end_receives_the_other_ends_frequencies(tc)
            links = tc.links4(); links.workbook_row = (2:5).';
            s = p2p_receive_sites_rev3(1, links);
            f = @(l) s.rx_freq_all_mhz(s.data_label1 == l, :);
            tc.verifyEqual(f("L1_A"), [7600 7300 NaN NaN]);
            tc.verifyEqual(f("L1_B"), [7465 8400 NaN NaN]);
            tc.verifyEqual(f("L2_A"), [7500 NaN NaN NaN]);
            tc.verifyEqual(f("L4_A"), [NaN 7500 NaN NaN]);         % 0 is blank
            tc.verifyEqual(s.freq_mhz(s.data_label1 == "L4_A"), 7500);   % runs on its second frequency
            % freq_rule "first": rev2's sites, exactly
            s1 = p2p_receive_sites_rev3(1, links, freq_rule="first");
            s2 = p2p_receive_sites_rev2(1, links);
            tc.verifyEqual(removevars(s1, "rx_freq_all_mhz"), s2);
        end

        function lowest_fdr_sets_the_site(tc)
            % L1_A: 7600 MHz is out of the band; 7300 MHz is in it:
            % FDR = 10 log10(275/30) = 9.62 dB
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, tc.links4(), "Revised Table for FCC");
            c = p2p_cell_sim_data_rev1(1, wb, max_rx_freq_mhz=Inf);
            tc.verifyEqual(tc.value(c, "L1_A", 'fdr_dB'), 9.62, AbsTol=0.1);
            tc.verifyEqual(tc.value(c, "L1_A", 'fdr_freq_mhz'), 7300);
            tc.verifyEqual(tc.value(c, "L1_A", 'gmf_freq_mhz'), 7600);      % still Original Freq1
            tc.verifyEqual(string(tc.value(c, "L1_A", 'gmf_freq_all_mhz')), "7600 7300");
            tc.verifyEqual(tc.value(c, "L1_B", 'fdr_freq_mhz'), 7465);      % 8400 is farther out
            tc.verifyEqual(tc.value(c, "L2_B", 'fdr_freq_mhz'), 7200);
            tc.verifyEqual(tc.value(c, "L4_A", 'fdr_freq_mhz'), 7500);
            tc.verifyFalse(any(strcmp(c(1, :), 'rx_freq_all_mhz')));
            % Never above the Original Freq1 FDR
            c1 = p2p_cell_sim_data_rev1(1, wb, max_rx_freq_mhz=Inf, freq_rule="first");
            for l = ["L1_A" "L1_B" "L2_A" "L2_B" "L4_B"]
                tc.verifyLessThanOrEqual(tc.value(c, l, 'fdr_dB'), tc.value(c1, l, 'fdr_dB'));
            end
            tc.verifyEqual(tc.value(c, "L1_B", 'fdr_dB'), tc.value(c1, "L1_B", 'fdr_dB'));   % kept Freq1: exactly as before
            tc.verifyGreaterThan(tc.value(c1, "L1_A", 'fdr_dB'), 80);
            tc.verifyFalse(any(strcmp(c1(:, 1), 'L4_A')));                  % "first" skips it, as before
            % The lower FDR reaches the required path loss
            d = tc.value(c, "L1_A", 'required_pathloss') - tc.value(c1, "L1_A", 'required_pathloss');
            tc.verifyEqual(d, tc.value(c1, "L1_A", 'fdr_dB') - tc.value(c, "L1_A", 'fdr_dB'), AbsTol=1.01);   % ceil
        end

        function one_frequency_unchanged(tc)
            % A workbook without the Freq2 columns: both rules give the same
            % values in every column (the plan's pass conditions 3 and 6)
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, test_p2p_links_rev1.synthetic_links(), "Revised Table for FCC");
            a = p2p_cell_sim_data_rev1(1, wb, max_rx_freq_mhz=Inf);
            b = p2p_cell_sim_data_rev1(1, wb, max_rx_freq_mhz=Inf, freq_rule="first");
            tc.verifyEqual(a, b);
        end

        function near_tie_keeps_the_first(tc)
            % Two co-channel frequencies: the FDRs differ by under 0.01 dB
            links = tc.links4();
            links.("B_Original Freq1")(1) = 7300; links.("B_Original Freq2")(1) = 7250;
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, links, "Revised Table for FCC");
            c = p2p_cell_sim_data_rev1(1, wb, max_rx_freq_mhz=Inf);
            tc.verifyEqual(tc.value(c, "L1_A", 'fdr_freq_mhz'), 7300);
        end

        function fixed_fdr(tc)
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, tc.links4(), "Revised Table for FCC");
            c = p2p_cell_sim_data_rev1(1, wb, max_rx_freq_mhz=Inf, fdr_dB=5);
            tc.verifyEqual(tc.value(c, "L1_A", 'fdr_dB'), 5);
            tc.verifyEqual(tc.value(c, "L1_A", 'fdr_freq_mhz'), 7600);
        end

        function reader_checks_the_optional_columns(tc)
            % Freq3 has one value, late in the column, and Freq2 holds a
            % quarter-MHz center: read as exact numbers. Text stops the read.
            links = tc.links4();
            links = links([1 2 2 2 2 2 2 2 2 4], :);
            links.("Study LINK ID") = "K" + (1:10).';
            links.("A_Original Freq2")(1) = 8401.875;
            links.("A_Original Freq3") = [NaN(9, 1); 7333.125];
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, links, "Revised Table for FCC");
            t = read_p2p_links_rev1(1, wb);
            tc.verifyEqual(t.("A_Original Freq2")(1), 8401.875);
            tc.verifyEqual(t.("A_Original Freq3"), [NaN(9, 1); 7333.125]);
            links.("A_Original Freq2") = string(links.("A_Original Freq2"));
            links.("A_Original Freq2")(2) = "7300/7400";
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, links, "Revised Table for FCC");
            tc.verifyError(@() read_p2p_links_rev1(1, wb), "p2p:Links");
        end

        function bad_frequency_cells_stop_the_read(tc)
            % Red team CR-01 and CR-02: str2double reads "7300,7400" as
            % 73007400 and "7300i" as complex; "7300 MHz" in Freq1 was blank
            for name = ["B_Original Freq1", "B_Original Freq2"]
                for v = ["7300,7400" "7300,5" "7300i" "-7300" "Inf" "7.3" "7300 MHz" "7300/7400"]
                    links = tc.links4();
                    links.(name) = string(links.(name));
                    links.(name)(1) = v;
                    wb = test_p2p_links_rev1.write_workbook(tc.Tmp, links, "Revised Table for FCC");
                    tc.verifyError(@() read_p2p_links_rev1(1, wb), "p2p:Links", name + " = " + v);
                end
            end
            % Numbers stored as text, with spaces, are read; 0 is allowed
            links = tc.links4();
            links.("B_Original Freq1") = [" 7600 "; "7500"; "7550.125"; "0"];
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, links, "Revised Table for FCC");
            t = read_p2p_links_rev1(1, wb);
            tc.verifyEqual(t.("B_Original Freq1"), [7600; 7500; 7550.125; 0]);
        end

        function blank_first_frequency_is_reported(tc)
            links = tc.links4(); links.workbook_row = (2:5).';
            warning("on", "p2p:LaterFrequencyUsed");      % the setup silences it; its fixture restores the state
            tc.verifyWarning(@() p2p_receive_sites_rev3(1, links), "p2p:LaterFrequencyUsed");   % L4_A
            % A one-way link (the far end transmits on 0 MHz only) isn't counted
            links = links([1 2 4], :); links.("B_Original Freq2") = [NaN; NaN; NaN];
            [~, skipped] = tc.verifyWarningFree(@() p2p_receive_sites_rev3(1, links));   % p2p:SitesSkipped is silenced
            tc.verifyEqual(skipped.reason, "no receive frequency");
        end

        function report_counts_overlap(tc)
            % Red team CR-03: 7410 MHz at 30 MHz spans 7395 to 7425, so it
            % reaches the band (7125 to 7400) though its center doesn't.
            % 7415 MHz spans 7400 to 7430: it only touches the edge.
            links = tc.links4();
            links = links(1, :);
            links.("A_Original Freq1") = 7410; links.("B_Original Freq1") = 7415;
            links.("A_Original Freq2") = NaN; links.("B_Original Freq2") = NaN;
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, links, "Revised Table for FCC");
            f = fullfile(tc.Tmp, "channels.csv");
            writelines(["channel_id,freq_mhz,bandwidth_mhz,pair_freq_mhz,source_table,source_issue"; "Q7,7300,30,,made up,"], f);
            rev = fullfile(tc.Tmp, "Rev2");
            init_p2p_rev_folder_rev1(1, wb, rev, max_rx_freq_mhz=Inf, channel_table=f, tf_array_dist_pl=false);
            r = readtable(fullfile(rev, "channel_report.csv"), TextType="string");
            tc.verifyEqual([sum(r.receivers(r.overlaps_band == 1)) sum(r.receivers(r.overlaps_band == 0))], [1 1]);
        end

        function channel_table_columns_and_report(tc)
            % A made-up table: 7300 at 30 MHz is Q7; 7465 is a center at 10 MHz only
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, tc.links4(), "Revised Table for FCC");
            f = fullfile(tc.Tmp, "channels.csv");
            writelines(["channel_id,freq_mhz,bandwidth_mhz,pair_freq_mhz,source_table,source_issue"; ...
                "Q7,7300,30,,made up,"; "Q8,7465,10,,made up,"], f);
            rev = fullfile(tc.Tmp, "Rev1");
            c = init_p2p_rev_folder_rev1(1, wb, rev, max_rx_freq_mhz=Inf, channel_table=f, tf_array_dist_pl=false);
            tc.verifyEqual(string(tc.value(c, "L1_A", 'channel_id')), "Q7");
            tc.verifyEqual(string(tc.value(c, "L1_A", 'channel_match')), "channel");
            tc.verifyEqual(string(tc.value(c, "L1_B", 'channel_match')), "center_only");
            tc.verifyEqual(string(tc.value(c, "L2_A", 'channel_match')), "none");
            % Sites by fdr_freq_mhz: L1_A 7300, L1_B 7465, L2_A 7500, L2_B 7200, L4_A 7500, L4_B 7300
            r = readtable(fullfile(rev, "channel_report.csv"), TextType="string");
            n = @(m, b) sum(r.receivers(r.channel_match == m & r.overlaps_band == b));
            tc.verifyEqual([n("channel", 1) n("center_only", 0) n("none", 0) n("none", 1)], [2 1 2 1]);
            tc.verifyEqual(sum(r.receivers), 6);
            tc.verifyFalse(any(strcmp(p2p_cell_sim_data_rev1(1, wb, max_rx_freq_mhz=Inf), 'channel_id'), "all"));
        end
    end
end
