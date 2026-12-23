classdef test_p2p_antenna_fb_join_rev1 < matlab.unittest.TestCase
    %TEST_P2P_ANTENNA_FB_JOIN_REV1 F/B ratios joined to receive sites by model; the table mean for the rest.
    %   Synthetic models and values only. Run with: runtests('test_p2p_antenna_fb_join_rev1')

    properties
        Tmp
    end

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods
        function f = write_table(tc, T, name)
            f = fullfile(tc.Tmp, name);
            writetable(T, f);
        end
        function T = fb_rows(~)
            T = table(["M1"; "m2 "], ["ACME CORP"; "Acme Corporation"], ["Acme"; "Acme"], [60; 70], ...
                ["7125-8500"; "7125-8500"], ["sheet 1"; "sheet 2"], ["https://example.com/1"; "https://example.com/2"], ...
                [0; 1], [""; ""], VariableNames=["model", "workbook_manufacturer", "manufacturer", "fb_db", ...
                "band_mhz", "source", "url", "verify_flag", "note"]);
        end
        function s = sites(~)
            s = table(["S1"; "S2"; "S3"; "S4"; "S5"], ["M1"; " M2"; "X9"; ""; "M1"], ...
                ["ACME CORP"; "ACME CORPORATION"; "ZED"; ""; "ACME CORP INC"], VariableNames=["data_label1", "ant_model", "ant_manufacturer"]);
        end
    end

    methods (Test)
        function joins_on_model(tc)
            % M1 and " M2" match (trimmed, case-insensitive); X9 and blank get
            % the mean of the table's models, (60 + 70)/2 = 65 dB
            f = tc.write_table(tc.fb_rows(), "fb.csv");
            [s, r] = p2p_antenna_fb_join_rev1(tc.sites(), f);
            tc.verifyEqual(s.ant_fb_db, [60; 70; 65; 65; 60]);
            tc.verifyEqual(s.ant_fb_source, ["table"; "table"; "table_mean"; "table_mean"; "table"]);
            tc.verifyEqual(r.fb_mean_db, 65);
            tc.verifyEqual([r.n_table r.n_mean], [3 2]);
            tc.verifyEqual(sort(r.unmatched.model), ["(blank)"; "X9"]);
        end

        function manufacturer_suffix_still_matches(tc)
            % S5's manufacturer differs from the table's by a suffix: matched on
            % the model, and the mismatch is reported
            f = tc.write_table(tc.fb_rows(), "fb.csv");
            [s, r] = p2p_antenna_fb_join_rev1(tc.sites(), f);
            tc.verifyEqual(s.ant_fb_db(5), 60);
            tc.verifyEqual(r.manufacturer_mismatch.data_label1, "S5");
        end

        function model_text_kept(tc)
            % A model that looks like a number stays text
            T = tc.fb_rows();
            T.model(1) = "123E4";
            f = tc.write_table(T, "fb_num.csv");
            s = tc.sites();
            s.ant_model(1) = "123E4";
            out = p2p_antenna_fb_join_rev1(s, f);
            tc.verifyEqual(out.ant_fb_db(1), 60);
        end

        function cell_sim_data_options(tc)
            % p2p_cell_sim_data_rev1 with fb_table: every row carries the
            % pattern name, the base, fb_from_deg 140, and its F/B; a blank
            % F/B arrives as [] (RP-03) only when no table is given
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:SitesSkipped"));
            links = test_p2p_links_rev1.synthetic_links();
            links.A_ANT_MF = ["ACME CORP"; "ACME CORP"; ""; "ACME CORP"];
            links.A_ANT_MODEL = ["M1"; "Q7"; ""; "M1"];
            links.B_ANT_MF = links.A_ANT_MF;
            links.B_ANT_MODEL = ["m2"; "M1"; ""; "M1"];
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, links, "Revised Table for FCC");
            f = tc.write_table(tc.fb_rows(), "fb_cell.csv");
            c = p2p_cell_sim_data_rev1(1, wb, fdr_dB=0, max_rx_freq_mhz=Inf, antenna_pattern="manufacturer_fb", fb_table=f);
            col = @(n) c(2:end, strcmp(c(1, :), n));
            lab = string(col('data_label1'));
            fb = cell2mat(col('ant_fb_db'));
            tc.verifyEqual(fb(lab == "L1_A"), 60);
            tc.verifyEqual(fb(lab == "L1_B"), 70);
            tc.verifyEqual(fb(lab == "L2_A"), 65);          % Q7: the table mean
            tc.verifyEqual(unique(string(col('Antenna_Pattern_Str'))), "manufacturer_fb");
            tc.verifyEqual(unique(string(col('pattern_base'))), "itu_antenna_f1245");
            tc.verifyEqual(unique(cell2mat(col('fb_from_deg'))), 140);
            c0 = p2p_cell_sim_data_rev1(1, wb, fdr_dB=0, max_rx_freq_mhz=Inf);
            tc.verifyEqual(unique(string(c0(2:end, strcmp(c0(1, :), 'Antenna_Pattern_Str')))), "itu_antenna_f1245");
            % Red team RT-01 and RT-08: bad options stop the build, not part 0 on the servers
            rf = fullfile(tc.Tmp, "RevBad");
            for v = [0 4 180]
                tc.verifyError(@() p2p_cell_sim_data_rev1(1, wb, fb_from_deg=v), "MATLAB:validators:mustBeInRange");
                tc.verifyError(@() init_p2p_rev_folder_rev1(1, wb, rf, fb_from_deg=v), "MATLAB:validators:mustBeInRange");
            end
            tc.verifyError(@() p2p_cell_sim_data_rev1(1, wb, antenna_pattern="manufacturer_FB"), "MATLAB:validators:mustBeMember");
            tc.verifyError(@() init_p2p_rev_folder_rev1(1, wb, rf, antenna_pattern="ntia"), "MATLAB:validators:mustBeMember");
            tc.verifyError(@() p2p_cell_sim_data_rev1(1, wb, pattern_base="itu_antenna_appendix8_annex3"), "MATLAB:validators:mustBeMember");
            tc.verifyError(@() init_p2p_rev_folder_rev1(1, wb, rf, pattern_base="fcc_101_115_cat_a"), "MATLAB:validators:mustBeMember");
            tc.verifyFalse(isfolder(rf));
            c5 = p2p_cell_sim_data_rev1(1, wb, fdr_dB=0, max_rx_freq_mhz=Inf, antenna_pattern="itu_antenna_appendix8_annex3", fb_from_deg=5);
            tc.verifyEqual(unique(cell2mat(c5(2:end, strcmp(c5(1, :), 'fb_from_deg')))), 5);
        end

        function errors(tc)
            T = tc.fb_rows();
            T2 = T; T2.model(2) = "M1";
            tc.verifyError(@() p2p_antenna_fb_join_rev1(tc.sites(), tc.write_table(T2, "dup.csv")), "p2p:FbTable");
            T3 = T; T3.fb_db(1) = 10;
            tc.verifyError(@() p2p_antenna_fb_join_rev1(tc.sites(), tc.write_table(T3, "low.csv")), "p2p:FbTable");
            T4 = removevars(T, "fb_db");
            tc.verifyError(@() p2p_antenna_fb_join_rev1(tc.sites(), tc.write_table(T4, "nocol.csv")), "p2p:FbTable");
            tc.verifyError(@() p2p_antenna_fb_join_rev1(tc.sites(), fullfile(tc.Tmp, "missing.csv")), "p2p:FbTable");
        end
    end
end
