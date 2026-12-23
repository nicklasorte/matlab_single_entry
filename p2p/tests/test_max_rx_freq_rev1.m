classdef test_max_rx_freq_rev1 < matlab.unittest.TestCase
    %TEST_MAX_RX_FREQ_REV1 Receivers above 7450 MHz aren't run (Nick, 2026-12-23).
    %   Synthetic links only. Run with: runtests('test_max_rx_freq_rev1')

    properties
        Workbook
        Links
    end

    methods (TestMethodSetup)
        function make_links(tc)
            import matlab.unittest.fixtures.*
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(PathFixture(root));
            tc.applyFixture(PathFixture(fullfile(root, "tests")));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(PathFixture(p));
            end
            tc.applyFixture(SuppressedWarningsFixture("p2p:LaterFrequencyUsed"));
            tc.applyFixture(SuppressedWarningsFixture("p2p:SitesSkipped"));
            % B's transmit frequencies are what the A sites receive.
            % L1_A: 7450 (at the limit). L2_A: 7450.1 (just above).
            % L3 has no antenna data. L4_A: 7600, then 7300.
            % B sites: L1_B 7150, L2_B 7500 and 7440, L4_B 0 (blank).
            links = test_p2p_links_rev1.synthetic_links();
            links.("A_Original Freq1") = [7150; 7500; 7250; 0];
            links.("A_Original Freq2") = [NaN; 7440; NaN; NaN];
            links.("B_Original Freq1") = [7450; 7450.1; 7550; 7600];
            links.("B_Original Freq2") = [NaN; NaN; NaN; 7300];
            tc.Workbook = fullfile(string(tc.applyFixture(TemporaryFolderFixture).Folder), "links.xlsx");
            writetable(links, tc.Workbook, Sheet="Revised Table for FCC");
            links.workbook_row = (2:5).';
            tc.Links = links;
        end
    end

    methods (Test)
        function sites_above_the_limit_are_left_out(tc)
            [s, k] = p2p_receive_sites_rev3(1, tc.Links, max_rx_freq_mhz=7450);
            tc.verifyEqual(sort(s.data_label1), ["L1_A"; "L1_B"; "L2_B"; "L4_A"]);
            why = @(l) k.reason(k.data_label1 == l);
            tc.verifyEqual(why("L2_A"), "receive frequency above 7450 MHz");
            tc.verifyEqual(why("L4_B"), "no receive frequency");
            tc.verifyTrue(startsWith(why("L3_A"), "no antenna"));
        end
        function mixed_sites_run_on_the_lower_frequency(tc)
            s = p2p_receive_sites_rev3(1, tc.Links, max_rx_freq_mhz=7450);
            f = @(l) s.freq_mhz(s.data_label1 == l);
            tc.verifyEqual([f("L4_A") f("L2_B") f("L1_A")], [7300 7440 7450]);
            tc.verifyTrue(all(s.rx_freq_all_mhz(isfinite(s.rx_freq_all_mhz)) <= 7450));
        end
        function first_rule_looks_only_at_freq1(tc)
            [s, k] = p2p_receive_sites_rev3(1, tc.Links, max_rx_freq_mhz=7450, freq_rule="first");
            tc.verifyEqual(sort(s.data_label1), ["L1_A"; "L1_B"]);
            tc.verifyEqual(k.reason(k.data_label1 == "L4_A"), "receive frequency above 7450 MHz");
        end
        function limit_is_the_pipeline_default(tc)
            [c, k] = p2p_cell_sim_data_rev1(1, tc.Workbook);
            h = string(c(1, :));
            tc.verifyEqual(sort(string(c(2:end, h == "data_label1"))), ["L1_A"; "L1_B"; "L2_B"; "L4_A"]);
            tc.verifyLessThanOrEqual(cell2mat(c(2:end, h == "fdr_freq_mhz")), 7450);
            tc.verifyTrue(any(k.data_label1 == "L2_A"));
            c = p2p_cell_sim_data_rev1(1, tc.Workbook, max_rx_freq_mhz=Inf);
            tc.verifyTrue(any(string(c(:, h == "data_label1")) == "L2_A"));
        end
        function asking_for_a_left_out_site_says_why(tc)
            out = fullfile(fileparts(tc.Workbook), "Rev1");
            try
                init_p2p_rev_folder_rev1(1, tc.Workbook, out, data_label1=["L1_A" "L2_A"]);
                tc.verifyFail("expected p2p:Init");
            catch err
                tc.verifyEqual(err.identifier, 'p2p:Init');
                tc.verifySubstring(err.message, "L2_A (receive frequency above 7450 MHz)");
            end
        end
        function warning_counts_match_skipped(tc)
            % L1_A: no antenna and above the limit, counted once, as no antenna.
            % L1_B: 7500 above. R2_A: 0, none. R2_B: 7150 runs.
            links = test_part0_rev12_e2e.links();
            links.workbook_row = [2; 3];
            links.("A_Original Freq1") = [7500; 7150];
            links.("B_Original Freq1") = [7500; 0];
            links.A_ANT_GAIN(1) = NaN;
            warning("on", "p2p:SitesSkipped");
            lastwarn("");
            [s, k] = p2p_receive_sites_rev3(1, links, max_rx_freq_mhz=7450);
            tc.verifyEqual([height(s) height(k)], [1 3]);
            tc.verifySubstring(string(lastwarn), "1 with no antenna data, 1 with no receive frequency, 1 that receive only above 7450 MHz");
        end
        function first_rule_reason_ignores_later_frequencies(tc)
            links = test_part0_rev12_e2e.links();
            links.workbook_row = [2; 3];
            links.("B_Original Freq1") = [0; 7300];
            links.("B_Original Freq2") = [7600; NaN];
            [~, k] = p2p_receive_sites_rev3(1, links, max_rx_freq_mhz=7450, freq_rule="first");
            tc.verifyEqual(k.reason(k.data_label1 == "R1_A"), "no receive frequency");
        end
        function sites_that_stay_keep_their_result(tc)
            % FDR can move by under 0.01 dB (its integration grid depends on
            % the receivers in the call); the frequency used and the required
            % path loss don't
            a = p2p_cell_sim_data_rev1(1, tc.Workbook, max_rx_freq_mhz=Inf);
            b = p2p_cell_sim_data_rev1(1, tc.Workbook);
            h = string(a(1, :));
            [~, i] = ismember(string(b(2:end, 1)), string(a(:, 1)));
            for name = ["fdr_freq_mhz" "required_pathloss"]
                tc.verifyEqual(b(2:end, h == name), a(i, h == name), name);
            end
            tc.verifyEqual(cell2mat(b(2:end, h == "fdr_dB")), cell2mat(a(i, h == "fdr_dB")), AbsTol=0.01);
        end
        function near_ties_take_the_first_frequency(tc)
            % 7440 is out of the band; 7300 and 7150 are both co-channel, so
            % their FDRs are within 0.01 dB: 7300 is listed first
            links = test_part0_rev12_e2e.links();
            links.("B_Original Freq1") = [7440; 7300];
            links.("B_Original Freq2") = [7300; NaN];
            links.("B_Original Freq3") = [7150; NaN];
            wb = test_p2p_links_rev1.write_workbook(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, links, "Revised Table for FCC");
            c = p2p_cell_sim_data_rev1(1, wb);
            tc.verifyEqual(c{string(c(:, 1)) == "R1_A", string(c(1, :)) == "fdr_freq_mhz"}, 7300);
        end
        function every_site_left_out_says_why(tc)
            links = test_part0_rev12_e2e.links();
            links.("A_Original Freq1") = [7500; 7600];
            links.("B_Original Freq1") = [7500; 7600];
            folder = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            wb = test_p2p_links_rev1.write_workbook(folder, links, "Revised Table for FCC");
            try
                init_p2p_rev_folder_rev1(1, wb, fullfile(folder, "Rev2"), data_label1="R1_A");
                tc.verifyFail("expected p2p:NoSites");
            catch err
                tc.verifyEqual(err.identifier, 'p2p:NoSites');
                tc.verifySubstring(err.message, "4 with receive frequency above 7450 MHz");
            end
        end
        function left_out_and_unknown_labels_are_both_named(tc)
            for want = {["L2_A" "NOPE"], ["NOPE"; "L2_A"]}
                try
                    init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(fileparts(tc.Workbook), "Rev3"), data_label1=want{1});
                    tc.verifyFail("expected p2p:Init");
                catch err
                    tc.verifySubstring(err.message, "L2_A (receive frequency above 7450 MHz)");
                    tc.verifySubstring(err.message, "NOPE (not a receive site in the workbook)");
                end
            end
        end
    end
end
