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
            root = fileparts(fileparts(mfilename("fullpath")));
            for p = [fullfile(root, "ext", "FDR_itu_337", "src"), fullfile(root, "lib"), ...
                    fullfile(root, "tests"), fullfile(root, "src")]
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.Workbook = test_p2p_links_rev1.write_workbook(folder, test_p2p_links_rev1.synthetic_links(), ...
                "Revised Table for FCC");
        end
    end

    methods (Test)
        function builds_all_sites(tc)
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev3");
            [c, skipped, files] = tc.verifyWarning(@() init_p2p_rev_folder_rev1(1, tc.Workbook, rev, ...
                tf_array_dist_pl=false), "single_entry:P2PSitesSkipped");
            tc.verifyEqual(size(c, 1) - 1, 5);
            tc.verifyEqual(height(skipped), 3);
            tc.verifyTrue(all(isfile(files)));
            s = load(fullfile(rev, "cell_sim_data.mat"));
            tc.verifyEqual(s.cell_sim_data, c);
            g = @(name) c(2:end, strcmp(c(1, :), name));
            tc.verifyEqual(unique(cell2mat(g('bs_eirp_reductions'))), 62.5, AbsTol=1e-12);  % 42.5 + 10log10(100)
            tc.verifyTrue(all(strcmp(g('Antenna_Pattern_Str'), 'itu_antenna_f1245')));
            tc.verifyTrue(all(cell2mat(g('fdr_dB')) > 0));
            % Same 30 MHz receiver, farther from 7350 MHz, more FDR:
            % L1_A receives 7450 MHz (100 MHz away), L1_B 7150 MHz (200 MHz away).
            lab = string(g('data_label1'));
            fdr = cell2mat(g('fdr_dB'));
            tc.verifyGreaterThan(fdr(lab == "L1_B"), fdr(lab == "L1_A"));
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
                grid_spacing=20, tf_array_dist_pl=false), "single_entry:P2PSitesSkipped");
            tc.verifySize(c, [2, size(c, 2)]);
            tc.verifyEqual(c{2, 1}, 'L1_A');
            s = load(fullfile(rev, "grid_spacing.mat"));
            tc.verifyEqual(s.grid_spacing, 20);
            s = load(fullfile(rev, "tf_itm_dll.mat"));
            tc.verifyEqual(s.tf_itm_dll, 1);
        end

        function co_channel_fdr(tc)
            % fdr_dB=0: every site gets 0 dB, and required path loss rises by
            % the mask FDR it replaces (within the ceil rounding).
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("single_entry:P2PSitesSkipped"));
            c_mask = init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev8"), tf_array_dist_pl=false);
            c_zero = init_p2p_rev_folder_rev1(1, tc.Workbook, fullfile(tmp, "Rev9"), fdr_dB=0, tf_array_dist_pl=false);
            g = @(c, name) cell2mat(c(2:end, strcmp(c(1, :), name)));
            tc.verifyEqual(g(c_zero, 'fdr_dB'), zeros(size(c_zero, 1) - 1, 1));
            tc.verifyEqual(g(c_zero, 'required_pathloss') - g(c_mask, 'required_pathloss'), ...
                g(c_mask, 'fdr_dB'), AbsTol=1);
        end

        function unknown_label_errors(tc)
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev5");
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("single_entry:P2PSitesSkipped"));
            tc.verifyError(@() init_p2p_rev_folder_rev1(1, tc.Workbook, rev, data_label1="L3_A", ...
                tf_array_dist_pl=false), "single_entry:InitP2P");
        end

        function seadlib_area_table(tc)
            tc.assumeTrue(ispc && isfile("C:\USGS\SEADLib.dll"), "SEADLib.dll is not in C:\USGS");
            rev = fullfile(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder, "Rev6");
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("single_entry:P2PSitesSkipped"));
            init_p2p_rev_folder_rev1(1, tc.Workbook, rev, data_label1="L1_A", grid_spacing=20, max_itm_dist_km=50);
            s = load(fullfile(rev, "Rev6_array_dist_pl.mat"));
            d = s.array_dist_pl;
            tc.verifyEqual(size(d, 2), 2);
            tc.verifyTrue(all(isfinite(d(:, 2))));
            tc.verifyFalse(any(d(:, 2) >= 999), "SEADLib failure values (999, 1000 dB)");
            % Bound: ITM line of sight can be below free space (ground reflection
            % adds up to 6 dB when the two rays are in phase), never more.
            fspl = 20*log10(d(:, 1)) + 20*log10(7125) + 32.45;
            tc.verifyTrue(all(d(:, 2) >= fspl - 6.03));
            tc.verifyGreaterThan(d(end, 2), d(find(d(:, 1) >= 1, 1), 2), "loss grows with distance");
        end
    end
end
