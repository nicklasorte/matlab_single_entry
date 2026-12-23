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
    end
end
