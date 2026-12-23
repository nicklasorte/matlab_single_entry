classdef test_init_p2p_rev_folder_rev1 < matlab.unittest.TestCase
    %TEST_INIT_P2P_REV_FOLDER_REV1 Tests for init_p2p_rev_folder_rev1.
    %   Synthetic links only. The SEADLib area-table test is filtered when
    %   C:\USGS\SEADLib.dll isn't there. Run with:
    %   runtests('test_init_p2p_rev_folder_rev1')

    properties
        Workbook
    end

    methods (TestClassSetup)
        function setup(tc)
            % matlab_single_entry (pinned in p2p/config/dependencies_p2p_rev1.csv) and src/
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.Workbook = test_p2p_links_rev1.write_workbook(folder, test_p2p_links_rev1.synthetic_links(), ...
                "Revised Table for FCC");
        end
    end

    methods (Test)
        function builds_all_sites(tc)
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev3");
            [c, skipped, files] = tc.verifyWarning(@() init_p2p_rev_folder_rev1(1, tc.Workbook, rev, ...
                max_rx_freq_mhz=Inf, tf_array_dist_pl=false), "p2p:SitesSkipped");
            tc.verifyEqual(size(c, 1) - 1, 5);
            tc.verifyEqual(height(skipped), 3);
            tc.verifyTrue(all(isfile(files)));
            s = load(fullfile(rev, "cell_sim_data.mat"));
            tc.verifyEqual(s.cell_sim_data, c);
            g = @(name) c(2:end, strcmp(c(1, :), name));
            % 42.5 + 10log10(275) = 66.8933: the default emission is all of 7125-7400 MHz
            tc.verifyEqual(unique(cell2mat(g('bs_eirp_reductions'))), 42.5 + 10*log10(275), AbsTol=1e-12);
            tc.verifyTrue(all(strcmp(g('Antenna_Pattern_Str'), 'itu_antenna_f1245')));
            tc.verifyTrue(all(cell2mat(g('fdr_dB')) > 0));
            % Same 30 MHz receiver: L1_B receives 7150 MHz, inside 7125-7400 MHz,
            % so it is co-channel, FDR = 10log10(275/30) = 9.62 dB (SM.337 eq. 6,
            % within 1 dB); L1_A receives 7450 MHz, 50 MHz past the 7400 MHz edge,
            % and gets more.
            lab = string(g('data_label1'));
            fdr = cell2mat(g('fdr_dB'));
            tc.verifyEqual(fdr(lab == "L1_B"), 10*log10(275/30), AbsTol=1);
            tc.verifyGreaterThan(fdr(lab == "L1_A"), fdr(lab == "L1_B") + 20);
            csv = readtable(fullfile(rev, "skipped_sites.csv"), TextType="string");
            tc.verifyEqual(csv.data_label1, ["L3_A"; "L4_A"; "L3_B"]);
            % No subfolders: check_rev_folders (lib) would take one for a location
            % and part 1 of the rev17 wrapper would wait on it forever.
            sub = dir(rev);
            tc.verifyEmpty(setdiff({sub([sub.isdir]).name}, {'.', '..'}), "the Rev folder has no subfolders before a run");
        end

        function single_site(tc)
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev4");
            c = tc.verifyWarning(@() init_p2p_rev_folder_rev1(1, tc.Workbook, rev, data_label1="L1_A", ...
                grid_spacing=20, tf_array_dist_pl=false), "p2p:SitesSkipped");
            tc.verifySize(c, [2, size(c, 2)]);
            tc.verifyEqual(c{2, 1}, 'L1_A');
            s = load(fullfile(rev, "grid_spacing.mat"));
            tc.verifyEqual(s.grid_spacing, 20);
            s = load(fullfile(rev, "tf_itm_dll.mat"));
            tc.verifyEqual(s.tf_itm_dll, 0);   % matlab_itm is the default
        end

        function defaults_are_the_7125_7400_band(tc)
            % Red team RT-02 (2026-12-21): the defaults of both builders equal
            % an explicit call for base stations on all of 7125-7400 MHz:
            % 275 MHz at 7262.5 MHz, 37.5 + 10log10(275/100) = 41.893 dBm.
            % FDR and bs_eirp_reductions must match exactly.
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", "single_entry:OOBEOverlap"]));
            band = {"tx_bw_mhz", 275, "tx_center_mhz", 7262.5, "cond_pwr_dbm", 37.5 + 10*log10(275/100)};
            g = @(c, name) cell2mat(c(2:end, strcmp(c(1, :), name)));
            c_def = init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev10"), tf_array_dist_pl=false);
            c_exp = init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev11"), band{:}, tf_array_dist_pl=false);
            tc.verifyEqual(g(c_def, 'fdr_dB'), g(c_exp, 'fdr_dB'), "init_p2p_rev_folder_rev1 FDR");
            tc.verifyEqual(g(c_def, 'bs_eirp_reductions'), g(c_exp, 'bs_eirp_reductions'), "init_p2p_rev_folder_rev1 EIRP");
            d_def = p2p_cell_sim_data_rev1(1, tc.Workbook);
            d_exp = p2p_cell_sim_data_rev1(1, tc.Workbook, band{:});
            tc.verifyEqual(g(d_def, 'fdr_dB'), g(d_exp, 'fdr_dB'), "p2p_cell_sim_data_rev1 FDR");
            tc.verifyEqual(g(d_def, 'bs_eirp_reductions'), g(d_exp, 'bs_eirp_reductions'), "p2p_cell_sim_data_rev1 EIRP");
            % And the explicit call isn't the old carrier (100 MHz at 7350 MHz, 37.5 dBm)
            d_old = p2p_cell_sim_data_rev1(1, tc.Workbook, tx_bw_mhz=100, tx_center_mhz=7350, cond_pwr_dbm=37.5);
            tc.verifyGreaterThan(max(abs(g(d_old, 'fdr_dB') - g(d_exp, 'fdr_dB'))), 1);
        end

        function default_scale_factor_is_7(tc)
            % PLAN_sim_size.md 2026-12-22 (Nick: factor 7): both builders put
            % sim_scale_factor 7 in every row when it isn't given
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", "single_entry:OOBEOverlap"]));
            g = @(c, name) cell2mat(c(2:end, strcmp(c(1, :), name)));
            c = init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev12"), tf_array_dist_pl=false);
            tc.verifyEqual(unique(g(c, 'sim_scale_factor')), 7);
            d = p2p_cell_sim_data_rev1(1, tc.Workbook);
            tc.verifyEqual(unique(g(d, 'sim_scale_factor')), 7);
        end

        function co_channel_fdr(tc)
            % fdr_dB=0: every site gets 0 dB, and required path loss rises by
            % the mask FDR it replaces (within the ceil rounding).
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:SitesSkipped"));
            c_mask = init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev8"), tf_array_dist_pl=false);
            c_zero = init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev9"), fdr_dB=0, tf_array_dist_pl=false);
            g = @(c, name) cell2mat(c(2:end, strcmp(c(1, :), name)));
            tc.verifyEqual(g(c_zero, 'fdr_dB'), zeros(size(c_zero, 1) - 1, 1));
            tc.verifyEqual(g(c_zero, 'required_pathloss') - g(c_mask, 'required_pathloss'), ...
                g(c_mask, 'fdr_dB'), AbsTol=1);
        end

        function unknown_label_errors(tc)
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev5");
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:SitesSkipped"));
            tc.verifyError(@() init_p2p_rev_folder_rev1(1, tc.Workbook, rev, data_label1="L3_A", ...
                tf_array_dist_pl=false), "p2p:Init");
        end

        function area_table_matlab_itm(tc)
            % Default engine: matlab_itm area mode, no DLL needed.
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev6");
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:SitesSkipped"));
            init_p2p_rev_folder_rev1(1, tc.Workbook, rev, data_label1="L1_A", grid_spacing=20, max_itm_dist_km=50);
            d = load(fullfile(rev, "Rev6_array_dist_pl.mat")).array_dist_pl;
            tc.verifyEqual(size(d, 2), 2);
            tc.verifyTrue(all(isfinite(d(:, 2))));
            % Bound: ITM line of sight can be below free space (ground reflection
            % adds up to 6 dB when the two rays are in phase), never more.
            fspl = 20*log10(d(:, 1)) + 20*log10(7125) + 32.45;
            tc.verifyTrue(all(d(:, 2) >= fspl - 6.03));
            tc.verifyGreaterThan(d(end, 2), d(find(d(:, 1) >= 1, 1), 2), "loss grows with distance");
        end

        function area_table_matches_seadlib(tc)
            % matlab_itm with the default settings reproduces the SEADLib table.
            tc.assumeTrue(ispc && isfile("C:\USGS\SEADLib.dll"), "SEADLib.dll is not in C:\USGS");
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("p2p:SitesSkipped"));
            init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev7"), data_label1="L1_A", max_itm_dist_km=50);
            init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev8"), data_label1="L1_A", max_itm_dist_km=50, ...
                area_engine="seadlib");
            a = load(fullfile(tmp, "Rev7", "Rev7_array_dist_pl.mat")).array_dist_pl;
            s = load(fullfile(tmp, "Rev8", "Rev8_array_dist_pl.mat")).array_dist_pl;
            tc.verifyEqual(a(:, 1), s(:, 1));
            tc.verifyFalse(any(s(:, 2) >= 999), "SEADLib failure values (999, 1000 dB)");
            k = a(:, 1) >= 1;   % ITM's valid range
            tc.verifyEqual(a(k, 2), s(k, 2), AbsTol=0.05);
        end
    end
end
