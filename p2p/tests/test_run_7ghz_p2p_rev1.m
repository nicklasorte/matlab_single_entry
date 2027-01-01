classdef test_run_7ghz_p2p_rev1 < matlab.unittest.TestCase
    %TEST_RUN_7GHZ_P2P_REV1 Tests for the one-file runner, run_7ghz_p2p_rev1.
    %   The runner downloads the pipeline from this matlab_single_entry copy
    %   (a local path as pipeline_url, so no push is needed) into a temporary
    %   code folder, then runs one made-up Kansas site. Synthetic data only.
    %   The pipeline commit under test must be committed in this copy.
    %   Run with: runtests('test_run_7ghz_p2p_rev1')

    properties
        Repo        % this matlab_single_entry copy
        Head        % its checked-out commit
        Code        % shared code folder (downloads once per test class)
        Tmp
        Opts        % cell_sim_data options for a fast run
    end

    methods (TestClassSetup)
        function setup(tc)
            tc.Repo = string(fileparts(fileparts(fileparts(mfilename("fullpath")))));
            here = path;
            tc.addTeardown(@path, here);         % the runner adds paths
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(tc.Repo));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", ...
                "MATLAB:table:ModifiedAndSavedVarnames", "itm:validity:Distance"]));
            tc.Head = test_run_7ghz_p2p_rev1.head(tc.Repo);
            tc.Code = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            tc.Opts = struct(grid_spacing=20, sim_scale_factor=2, fdr_dB=0, mitigation_dB=[0 10]);
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Static)
        function c = head(repo)
            r = gitrepo(repo);
            c = string(r.LastCommit.ID);
        end

        function wb = workbook(folder, freq)
            % One made-up link in Kansas (test_part0_rev12_e2e's first link)
            links = test_part0_rev12_e2e.links();
            links = links(1, :);
            if nargin > 1
                links.("A_Original Freq1") = freq;
            end
            links.("A_SITE_Serial Number") = "DOI   100001";   % made-up GMF serials
            links.("B_SITE_Serial Number") = "FAA 200002";
            if ~isfolder(folder), mkdir(folder); end
            wb = test_p2p_links_rev1.write_workbook(folder, links, "Revised Table for FCC");
        end
    end

    methods
        function r = run_runner(tc, varargin)
            r = run_7ghz_p2p_rev1("pipeline_url", tc.Repo, "pipeline_ref", tc.Head, "code_folder", tc.Code, ...
                "workers", 0, "locations", "R1_A", "cell_sim_data", tc.Opts, varargin{:});
        end
    end

    methods (Test)
        function clears_functions_after_moving_code(tc)
            % A rerun in the same MATLAB session must run the new commit: after
            % get_pipeline_code, rehash and clear functions (a Windows server on
            % a Z: drive kept the old grid_points_hybrid_rev1, 2026-12-21)
            root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
            L = strtrim(readlines(fullfile(root, "run_7ghz_p2p_rev1.m")));
            k = find(startsWith(L, "[repo, notes] = get_pipeline_code(s);"), 1);
            tc.assertNotEmpty(k, "get_pipeline_code call not found");
            stop = find(startsWith(L, "if s.stop_after == ""code"""), 1);
            tc.assertGreaterThan(stop, k);
            block = L(k+1:stop-1);
            tc.verifyTrue(any(block == "rehash"), "no rehash between moving the code and stop_after code");
            tc.verifyTrue(any(startsWith(block, "clear functions")), "no clear functions between moving the code and stop_after code");
        end
        function settings_checked_first(tc)
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "NotARev")), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", fullfile(tc.Tmp, "none.xlsx"), "rev_folder", fullfile(tc.Tmp, "Rev1")), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), ...
                "code_folder", fullfile(tc.Tmp, "Rev1", "code")), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "no_such", 1), "p2pRun:Settings");
            if ~ispc
                tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "tf_itm_dll", true), "p2pRun:Settings");
            end
            % Nothing was downloaded or built by a failed settings check
            tc.verifyFalse(isfolder(fullfile(tc.Tmp, "Rev1")));
        end

        function code_at_ref(tc)
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            r = tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code");
            tc.verifyEqual(r.status, "stopped after code");
            tc.verifyEqual(r.pipeline_commit, extractBefore(tc.Head, 8));
            tc.verifyTrue(isfile(fullfile(tc.Code, "matlab_single_entry", "ext", "matlab_itm", "itm_pathloss_rev1.m")), "submodules");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code", ...
                "pipeline_ref", "0000000"), "p2pRun:Pipeline");
        end

        function main_on_a_fresh_copy(tc)
            % The default for recipients: pipeline_ref "main" into an empty
            % code folder (the clone is already on main)
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            r = tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code", ...
                "code_folder", fullfile(tc.Tmp, "fresh"), "pipeline_ref", "main");
            tc.verifyEqual(r.pipeline_commit, extractBefore(tc.Head, 8));
            r = tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code", ...
                "code_folder", fullfile(tc.Tmp, "fresh"), "pipeline_ref", "main");          % second run, same copy
            tc.verifyEqual(r.pipeline_commit, extractBefore(tc.Head, 8));
        end

        function changed_copy_not_moved(tc)
            code = fullfile(tc.Tmp, "code");
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code", "code_folder", code);
            f = fullfile(code, "matlab_single_entry", "README.md");
            fid = fopen(f, "a"); fprintf(fid, "\nlocal edit\n"); fclose(fid);
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code", ...
                "code_folder", code), "p2pRun:Pipeline");
        end

        function submodules_move_to_the_pipelines_commits(tc)
            % matlab_itm two commits back, as after an update of its commit,
            % and itu_p2108 missing. The next run puts both right (R2025b has
            % no updateSubmodules, which the runner called before 2027-01-01)
            try
                webread("https://api.github.com/repos/nicklasorte/matlab_single_entry");
            catch
                tc.assumeFail("no network");
            end
            code = fullfile(tc.Tmp, "code");
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            run = @() tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code", "code_folder", code, ...
                "pipeline_url", "https://github.com/nicklasorte/matlab_single_entry.git", "pipeline_ref", "main");
            run();
            ext = fullfile(code, "matlab_single_entry", "ext");
            itm = gitrepo(fullfile(ext, "matlab_itm"));
            want = [string(itm.LastCommit.ID), test_run_7ghz_p2p_rev1.head(fullfile(ext, "itu_p2108"))];
            older = string(log(itm).Properties.RowNames{3});
            createBranch(itm, "older", StartPoint=older);
            switchBranch(itm, "older");
            tc.assertEqual(test_run_7ghz_p2p_rev1.head(fullfile(ext, "matlab_itm")), older);
            rmdir(fullfile(ext, "itu_p2108"), "s");
            mkdir(fullfile(ext, "itu_p2108"));
            run();
            tc.verifyEqual([test_run_7ghz_p2p_rev1.head(fullfile(ext, "matlab_itm")), test_run_7ghz_p2p_rev1.head(fullfile(ext, "itu_p2108"))], want);
            f = fullfile(ext, "matlab_itm", "itm_pathloss_rev1.m");
            writelines("% local edit", f, WriteMode="append");
            tc.verifyError(run, "p2pRun:Pipeline");          % an edit is never thrown away
            tc.verifySubstring(fileread(f), "% local edit");
        end

        function newer_code_reported_and_main_moves(tc)
            % A local remote one commit ahead of the commit under test
            remote = fullfile(tc.Tmp, "remote");
            gitclone(tc.Repo, remote);
            fid = fopen(fullfile(remote, "NEWER.txt"), "w"); fprintf(fid, "newer\n"); fclose(fid);
            g = gitrepo(remote);
            add(g, fullfile(remote, "NEWER.txt"));
            commit(g, Message="A newer commit");
            newer = test_run_7ghz_p2p_rev1.head(remote);
            code = fullfile(tc.Tmp, "code");
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            r = tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code", ...
                "pipeline_url", remote, "code_folder", code);
            tc.verifyEqual(r.pipeline_commit, extractBefore(tc.Head, 8));
            tc.verifyTrue(any(contains(r.notes, "Newer pipeline code exists")), "no note about newer code");
            r = tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev1"), "stop_after", "code", ...
                "pipeline_url", remote, "code_folder", code, "pipeline_ref", "main");
            tc.verifyEqual(r.pipeline_commit, extractBefore(newer, 8));
        end

        function rev_folder_refused_at_another_commit(tc)
            % Red team RT-03 (2026-12-21): a Rev folder built at one pipeline
            % commit isn't reused at another, even with the same workbook
            % and settings: its cell_sim_data came from the other commit's
            % defaults (for example the old 100 MHz carrier at 7350 MHz).
            remote = fullfile(tc.Tmp, "remote");
            gitclone(tc.Repo, remote);
            fid = fopen(fullfile(remote, "NEWER.txt"), "w"); fprintf(fid, "newer\n"); fclose(fid);
            g = gitrepo(remote);
            add(g, fullfile(remote, "NEWER.txt"));
            commit(g, Message="A newer commit");
            newer = test_run_7ghz_p2p_rev1.head(remote);
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            rev = fullfile(tc.Tmp, "Rev5");
            code = fullfile(tc.Tmp, "code");
            tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder", ...
                "pipeline_url", remote, "code_folder", code);                          % built at tc.Head
            tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder", ...
                "pipeline_url", remote, "code_folder", code);                          % same commit: reused
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder", ...
                "pipeline_url", remote, "code_folder", code, "pipeline_ref", newer), "p2pRun:RevFolderInputs");
        end

        function rev_folder_built_reused_or_refused(tc)
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            rev = fullfile(tc.Tmp, "Rev3");
            r = tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder");
            tc.verifyEqual(r.status, "stopped after the Rev folder");
            tc.verifyTrue(isfile(fullfile(rev, "cell_sim_data.mat")));
            tc.verifyTrue(isfile(fullfile(rev, "run_inputs.mat")));
            d = dir(rev);
            tc.verifyEmpty(setdiff(string({d([d.isdir]).name}), [".", ".."]), "the runner made a subfolder in the Rev folder");
            tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder");      % reused
            wb2 = tc.workbook(fullfile(tc.Tmp, "wb2"), 7175);                           % a different workbook
            tc.verifyError(@() tc.run_runner("workbook", wb2, "rev_folder", rev, "stop_after", "rev_folder"), "p2pRun:RevFolderInputs");
            other = fullfile(tc.Tmp, "Rev4");
            mkdir(other); fclose(fopen(fullfile(other, "notes.txt"), "w"));
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", other, "stop_after", "rev_folder"), "p2pRun:Settings");
        end

        function fb_table_contents_in_the_reuse_key(tc)
            % Red team RT-06: the Rev folder records the F/B table's contents,
            % not only its path; an edited table refuses the old folder
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            rev = fullfile(tc.Tmp, "Rev7");
            f = fullfile(tc.Tmp, "fb.csv");
            hdr = "model,workbook_manufacturer,manufacturer,fb_db,band_mhz,source,url,verify_flag,note";
            writelines([hdr; "SYN1,ACME,Acme,60,7125-8500,synthetic,https://example.com,1,"], f);
            o = tc.Opts; o.antenna_pattern = "manufacturer_fb"; o.fb_table = f;
            tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder", "cell_sim_data", o);
            tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder", "cell_sim_data", o);   % reused
            writelines([hdr; "SYN1,ACME,Acme,65,7125-8500,synthetic,https://example.com,1,"], f);
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder", ...
                "cell_sim_data", o), "p2pRun:RevFolderInputs");
        end

        function handoff_carries_the_fb_table(tc)
            % RT-09: a handoff goes to another computer, so it holds a copy of
            % the F/B table; the original path isn't needed, and a changed copy
            % is refused. SYN1 isn't in the workbook, so every end gets the mean, 60 dB.
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            hand = fullfile(tc.Tmp, "handoff_fb");
            f = fullfile(tc.Tmp, "fb.csv");
            lines = ["model,workbook_manufacturer,manufacturer,fb_db,band_mhz,source,url,verify_flag,note"; ...
                "SYN1,ACME,Acme,60,7125-8500,synthetic,https://example.com,1,"];
            writelines(lines, f);
            o = tc.Opts; o.antenna_pattern = "manufacturer_fb"; o.fb_table = f;
            r = tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev8"), "cell_sim_data", o, "make_handoff", hand);
            tc.verifyEqual(r.status, "done");
            delete(f);
            again = @(rev) run_7ghz_p2p_rev1("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, rev), ...
                "pipeline_url", tc.Repo, "code_folder", tc.Code, "workers", 0, "stop_after", "rev_folder");
            again("Rev9");
            c = load(fullfile(tc.Tmp, "Rev9", "cell_sim_data.mat")).cell_sim_data;
            tc.verifyEqual(cell2mat(c(2:end, strcmp(c(1, :), 'ant_fb_db'))), 60);
            copy = dir(fullfile(hand, "*fb*.csv"));
            tc.assertNumElements(copy, 1);
            writelines(replace(lines, ",60,", ",65,"), fullfile(hand, copy.name));
            tc.verifyError(@() again("Rev10"), "p2pRun:Handoff");
        end

        function channel_table_in_the_key_and_the_handoff(tc)
            % As the F/B table (red team RT-06, RT-09; plan review CP-08)
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            rev = fullfile(tc.Tmp, "Rev11");
            hand = fullfile(tc.Tmp, "handoff_ch");
            f = fullfile(tc.Tmp, "channels.csv");
            lines = ["channel_id,freq_mhz,bandwidth_mhz,pair_freq_mhz,source_table,source_issue"; "Q1,1010,30,,made up,"];
            writelines(lines, f);
            o = tc.Opts; o.channel_table = f;
            r = tc.run_runner("workbook", wb, "rev_folder", rev, "cell_sim_data", o, "make_handoff", hand);
            tc.verifyEqual(r.status, "done");
            rf = fullfile(rev, dir(fullfile(rev, "run_record_*.csv")).name);
            rec = split(erase(readlines(rf, EmptyLineRule="skip"), '"'), ",", 2);   % red team CR-06
            tc.verifyEqual(rec(rec(:, 1) == "freq_rule", 2), "lowest_fdr");
            tc.verifyEqual(rec(rec(:, 1) == "max_rx_freq_mhz", 2), "7450");
            tc.verifyEqual(strlength(rec(rec(:, 1) == "channel_table_sha256", 2)), 64);
            writelines(replace(lines, "Q1", "Q2"), f);
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder", ...
                "cell_sim_data", o), "p2pRun:RevFolderInputs");
            delete(f);
            again = @(name) run_7ghz_p2p_rev1("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, name), ...
                "pipeline_url", tc.Repo, "code_folder", tc.Code, "workers", 0, "stop_after", "rev_folder");
            tc.verifyEqual(again("Rev12").status, "stopped after the Rev folder");
            writelines(replace(lines, "Q1", "Q3"), fullfile(hand, "channel_table.csv"));
            tc.verifyError(@() again("Rev13"), "p2pRun:Handoff");
        end

        function record_names_the_limit_that_was_used(tc)
            % Red team 2026-12-23 RT-01: a commit from before the limit runs a
            % 7600 MHz receiver, so the record can't say 7450
            links = test_part0_rev12_e2e.links();
            links = links(1, :);
            links.("B_Original Freq1") = 7600;
            mkdir(fullfile(tc.Tmp, "wb"));
            wb = test_p2p_links_rev1.write_workbook(fullfile(tc.Tmp, "wb"), links, "Revised Table for FCC");
            function v = limit(rev)
                f = dir(fullfile(tc.Tmp, rev, "run_record_*.csv"));
                rec = split(erase(readlines(fullfile(f(1).folder, f(1).name), EmptyLineRule="skip"), '"'), ",", 2);
                v = rec(rec(:, 1) == "max_rx_freq_mhz", 2);
            end
            o = tc.Opts;
            o.max_rx_freq_mhz = Inf;
            tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev21"), "cell_sim_data", o);
            tc.verifyEqual(limit("Rev21"), "Inf");
            tc.run_runner("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev22"), ...
                "pipeline_ref", "4a4ed80", "code_folder", fullfile(tc.Tmp, "old"));
            tc.verifyTrue(startsWith(limit("Rev22"), "not applied"));
        end

        function full_run_handoff_and_check(tc)
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            rev = fullfile(tc.Tmp, "Rev5");
            hand = fullfile(tc.Tmp, "handoff");
            r = tc.run_runner("workbook", wb, "rev_folder", rev, "make_handoff", hand);
            tc.verifyEqual(r.status, "done");
            % 2 mitigations by 1 reliability for the one site
            tc.verifyEqual(height(r.summary), 2);
            tc.verifyEqual(unique(r.summary.data_label1), "R1_A");
            tc.verifyTrue(isfile(fullfile(rev, "results_summary.csv")));
            tc.verifyNotEmpty(dir(fullfile(rev, "run_record_*.csv")));
            rf = fullfile(rev, dir(fullfile(rev, "run_record_*.csv")).name);
            % Plain text: readcell reads a commit such as 31d9312 as 31e9312 (Inf)
            rec = split(erase(readlines(rf, EmptyLineRule="skip"), '"'), ",", 2);
            tc.verifyEqual(rec(rec(:, 1) == "matlab_single_entry", 2), extractBefore(tc.Head, 8));
            for f = ["run_settings.csv", "reference_summary.csv"]
                tc.verifyTrue(isfile(fullfile(hand, f)), f);
            end
            tc.verifyNumElements(dir(fullfile(hand, "*.xlsx")), 1);

            % A rerun recomputes nothing
            z = fullfile(rev, "R1_A", "R1_A_ITM_5_zones.mat");
            t0 = dir(z).datenum;
            pause(1.1)
            tc.run_runner("workbook", wb, "rev_folder", rev);
            tc.verifyEqual(dir(z).datenum, t0, "the rerun recomputed part 2");

            % Recreate from the handoff alone (new Rev folder): results match
            r2 = run_7ghz_p2p_rev1("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, "Rev6"), ...
                "pipeline_url", tc.Repo, "code_folder", tc.Code, "workers", 0);
            tc.verifyEqual(r2.pipeline_commit, extractBefore(tc.Head, 8), "the handoff's commit wasn't used");
            tc.verifyTrue(r2.match, "a recreated run didn't match its reference summary");

            % A changed reference value is reported, row by row
            ref = readtable(fullfile(hand, "reference_summary.csv"), TextType="string");
            ref.pop_convex(1) = ref.pop_convex(1) + 1;
            writetable(ref, fullfile(hand, "reference_summary.csv"));
            r3 = run_7ghz_p2p_rev1("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, "Rev6"), ...
                "pipeline_url", tc.Repo, "code_folder", tc.Code, "workers", 0);
            tc.verifyFalse(r3.match);
            tc.verifyEqual(height(r3.differences), 1);

            % A different workbook in the handoff folder is refused
            x = dir(fullfile(hand, "*.xlsx"));
            delete(fullfile(hand, x.name));
            copyfile(tc.workbook(fullfile(tc.Tmp, "wb3"), 7175), fullfile(hand, x.name));
            tc.verifyError(@() run_7ghz_p2p_rev1("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, "Rev7"), ...
                "pipeline_url", tc.Repo, "code_folder", tc.Code, "workers", 0), "p2pRun:Handoff");
        end

        function step5_settings_checked(tc)
            % Step 5 needs all three of zone type, reliability, and mitigation;
            % a bad value stops the run before anything is downloaded or built
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            rev = fullfile(tc.Tmp, "Rev1");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "step5_zone_type", "convex"), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "step5_zone_type", "square", ...
                "step5_reliability", 50, "step5_mitigation_dB", 0), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "step5_zone_type", "convex", ...
                "step5_reliability", 50, "step5_mitigation_dB", 0, "step5_folder", fullfile(rev, "s5")), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "kml_reliability", 50), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "tf_part5", true, ...
                "part5_folder", fullfile(rev, "p5")), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "part4_zone_type", "radial"), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "part4_zone_type", "radial", ...
                "part4_reliability", 50, "part4_mitigation_dB", 0, "part4_folder", fullfile(rev, "p4")), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "zone_maps", "most"), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "part6_reliability", 50), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "part7_zone_type", "radial"), "p2pRun:Settings");
            tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "part6_reliability", 50, "part6_mitigation_dB", 0, ...
                "part6_folder", fullfile(rev, "p6")), "p2pRun:Settings");
            for bad = {{"part6_channels_mhz", 300}, {"part6_channels_mhz", [25 25]}, {"part6_channels_mhz", [7000 7150]}, {"part6_step_mhz", 0}, {"part6_range_mhz", [7225 7125]}, {"part6_range_mhz", [7000 7225]}, {"part6_compare_dB", [40 45]}, ...
                    {"part6_limits", [-Inf 7200 -13; 7300 Inf -13]}, {"part6_mitigation_dB", -5}}
                tc.verifyError(@() tc.run_runner("workbook", wb, "rev_folder", rev, "part6_reliability", 50, "part6_mitigation_dB", 0, ...
                    bad{1}{:}), "p2pRun:Settings");
            end
            tc.verifyFalse(isfolder(rev));
            % Valid step 5 settings pass the check (an unknown setting would also raise p2pRun:Settings)
            r = tc.run_runner("workbook", wb, "rev_folder", rev, "stop_after", "code", "step5_zone_type", "convex", ...
                "step5_reliability", 50, "step5_mitigation_dB", [0 10]);
            tc.verifyEqual(r.status, "stopped after code");
        end

        function step5_after_the_run(tc)
            % Two zone types by two mitigations at 50%: four step 5 folders next
            % to the Rev folder (a subfolder of it would be read as a site)
            wb = tc.workbook(fullfile(tc.Tmp, "wb"));
            rev = fullfile(tc.Tmp, "Rev8");
            hand = fullfile(tc.Tmp, "handoff");
            o = rmfield(tc.Opts, "fdr_dB");              % part 6 needs the calculated FDR
            r = tc.run_runner("workbook", wb, "rev_folder", rev, "cell_sim_data", o, "make_handoff", hand, ...
                "step5_zone_type", ["convex", "radial"], "step5_reliability", 50, "step5_mitigation_dB", [0 10], ...
                "kml_reliability", 50, "kml_mitigation_dB", 10, "tf_part5", true, ...
                "part4_zone_type", "radial", "part4_reliability", 50, "part4_mitigation_dB", [0 10], "zone_maps", "most", ...
                "part6_reliability", 50, "part6_mitigation_dB", 0, "part6_channels_mhz", [7125 7225; 7200 7300], "part6_compare_dB", [], ...
                "part6_range_mhz", [7200 7300; 7300 7400], "part7_zone_type", "radial", "part7_reliability", 50, "part7_mitigation_dB", 0);
            tc.verifyNotEmpty(dir(fullfile(tc.Tmp, "Rev8_part4", "radial_50pct_0dB", "zone_map_*.png")));
            % Part 7: the same encumbered PEAs as part 4, from one receiver
            tc.verifyEqual([r.part7.receivers, r.part7.peas], [1 416]);
            tc.verifyEqual(r.part7.peas_encumbered, r.part4.peas_with_zones(r.part4.mitigation_dB == 0));
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "Rev8_part7", "radial_50pct_0dB", "encumbrance.xlsx")));
            % Part 6: with and without the fill, one limit case (no 45 dB comparison) for the one receiver, with its figures
            tc.verifyEqual(r.part6.zone_type, ["radial"; "radial_unfilled"]);
            tc.verifyEqual(r.part6.receivers, [1; 1]);
            % Open areas: 10 for each of 2 tests and 2 area types. Only the radial set, which
            % part 4 made too
            tc.verifyEqual(height(r.open_areas), 40);
            tc.verifyEqual(r.open_areas.place(1:10), (1:10).');
            tc.verifyTrue(all(diff(r.open_areas.population(1:10)) <= 0));
            % Free ranges: two for each zone type; no channels cover 7300-7400 MHz here
            tc.verifyEqual(r.part6_range.low_mhz, [7200; 7300; 7200; 7300]);
            tc.verifyEqual(isnan(r.part6_range.peas_range_free), logical([0; 1; 0; 1]));
            p6 = dir(fullfile(tc.Tmp, "Rev8_part6", "custom_*_limits_radial_50pct_0dB"));
            tc.assertNumElements(p6, 1);
            p6 = fullfile(p6.folder, p6.name);
            tc.verifyTrue(isfile(fullfile(p6, "V19_free_mhz_map.png")));
            tc.verifyTrue(isfile(fullfile(p6, "links_by_channel.xlsx")));
            % Its whole-band row is the run's own zone: step 5's people
            cs = readtable(fullfile(p6, "channel_summary.csv"));
            m = r.step5.zone_type == "radial" & r.step5.mitigation_dB == 0;
            tc.verifyEqual(cs.percent_people_outside(1), 100*r.step5.uncovered_population(m)/r.step5.total_population(m), AbsTol=1e-9);
            % Part 4: one row for each mitigation, one receiver in each
            tc.verifyEqual(r.part4.mitigation_dB, [0; 10]);
            tc.verifyEqual(r.part4.receivers, [1; 1]);
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "Rev8_part4", "radial_50pct_0dB", "pea_moves.csv")));
            % Part 5: the one site, its people counted once, next to the Rev folder
            tc.verifyEqual(r.part5.receivers, 1);
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "Rev8_part5", "V1_stack.png")));
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "Rev8_part5", "V7_people_by_angle.png")));
            % Part 4 or 5 failing (its folder is a file) keeps the rest of the run
            blocked = fullfile(tc.Tmp, "p5_is_a_file");
            writelines("x", blocked);
            rf = tc.verifyWarning(@() tc.run_runner("workbook", wb, "rev_folder", rev, "cell_sim_data", o, "part4_zone_type", "radial", ...
                "part4_reliability", 50, "part4_mitigation_dB", 0, "part4_folder", blocked), "p2pRun:Part4");
            tc.verifyEqual(rf.status, "done");
            tc.verifyTrue(any(startsWith(rf.notes, "Part 4 failed")));
            rf = tc.verifyWarning(@() tc.run_runner("workbook", wb, "rev_folder", rev, "cell_sim_data", o, "tf_part5", true, ...
                "part5_folder", blocked), "p2pRun:Part5");
            tc.verifyEqual(rf.status, "done");
            tc.verifyEqual(height(rf.part5), 0);
            tc.verifyTrue(any(startsWith(rf.notes, "Part 5 failed")));
            % Zone KML files: convex hull and concave (radial), one polygon per
            % GMF serial; the one site run here is R1_A, serial "DOI 100001"
            tc.verifyEqual(height(r.kml), 3);
            for k = 1:3
                tc.verifyTrue(startsWith(r.kml.file(k), fullfile(tc.Tmp, "Rev8_kml")), r.kml.file(k));
                T = readgeotable(r.kml.file(k));
                tc.verifyEqual(string(T.Name), "DOI 100001");
            end
            tc.verifyEqual(sort(extractAfter(r.kml.file, "10dB_")), ["concave.kml"; "concave_unfilled.kml"; "convex_hull.kml"]);
            tc.verifyEqual(height(r.step5), 4);
            names = ["zone_population", "tract_encumbrance", "urban_area_encumbrance", "pea_encumbrance", "encumbrance_summary"];
            for k = 1:height(r.step5)
                f = r.step5.folder(k);
                tc.verifyTrue(startsWith(f, fullfile(tc.Tmp, "Rev8_step5")), f);
                for n = names
                    tc.verifyTrue(isfile(fullfile(f, n + ".csv")), f + " " + n);
                end
            end
            % Step 5's zone population is part 2's population for that zone
            row = r.step5.zone_type == "convex" & r.step5.mitigation_dB == 10;
            z = readtable(fullfile(r.step5.folder(row), "zone_population.csv"), TextType="string");
            tc.verifyEqual(z.zone_id, "R1_A");
            tc.verifyEqual(z.population, r.summary.pop_convex(r.summary.mitigation_dB == 10));
            d = dir(rev);
            tc.verifyEmpty(setdiff(string({d([d.isdir]).name}), [".", "..", "R1_A"]), "step 5 wrote inside the Rev folder");
            % The handoff carries the step 5 settings and results; a recreated
            % run repeats step 5 and matches
            tc.verifyTrue(isfile(fullfile(hand, "reference_step5.csv")));
            r2 = run_7ghz_p2p_rev1("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, "Rev9"), ...
                "pipeline_url", tc.Repo, "code_folder", tc.Code, "workers", 0);
            tc.verifyEqual(height(r2.step5), 4);
            tc.verifyTrue(r2.step5_match, "a recreated step 5 didn't match the reference");
            % It repeats part 4, the KML files, and part 5 too, with the same results
            tc.verifyEqual(r2.part4, r.part4);
            tc.verifyEqual(r2.part7, r.part7);
            tc.verifyEqual(height(r2.kml), 3);
            tc.verifyEqual(r2.part5.receivers, 1);
            tc.verifyEqual(r2.part6_range, r.part6_range);
            tc.verifyEqual(r2.open_areas(:, 2:end), r.open_areas(:, 2:end));
            tc.verifyEqual(r2.part6, r.part6);           % one case: the handoff kept part6_compare_dB = []
            % The same settings on another links list: it runs, with nothing to compare
            wb2 = tc.workbook(fullfile(tc.Tmp, "wb2"), 7175);
            r3 = run_7ghz_p2p_rev1("handoff_folder", hand, "workbook", wb2, "locations", "R1_A", ...
                "rev_folder", fullfile(tc.Tmp, "Rev10"), "pipeline_url", tc.Repo, "code_folder", tc.Code, "workers", 0);
            tc.verifyEqual(r3.status, "done");
            tc.verifyTrue(ismissing(r3.match) && ismissing(r3.step5_match));
            tc.verifyEqual([height(r3.step5), height(r3.part4), height(r3.kml), r3.part5.receivers, height(r3.part6)], [4 2 3 1 2]);
        end
    end
end
