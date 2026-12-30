classdef test_p2p_waitbar_rev1 < matlab.unittest.TestCase
    %TEST_P2P_WAITBAR_REV1 The waitbars of part 1 (Nick, 2026-12-22).
    %   Run with: runtests('test_p2p_waitbar_rev1')

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture("P2P_WAITBAR_IN_BATCH", "1"));
        end
    end

    methods (Test)
        function ticks_after_each_folder(tc)
            h = p2p_waitbar_rev1("start", "Multi-Folder Pathloss", 4, 0);
            tc.addTeardown(@() p2p_waitbar_rev1("close", h));
            tc.assumeTrue(isgraphics(h), "no display");
            tc.verifySubstring(tc.text(h), "0 of 4 folders");
            p2p_waitbar_rev1("tick", h, 0);
            tc.verifySubstring(tc.text(h), "1 of 4 folders");
            tc.verifySubstring(tc.text(h), "Remaining");
            tc.verifyEqual(string(h.Name), "Multi-Folder Pathloss 25%");
            p2p_waitbar_rev1("tick", h, 1);
            tc.verifySubstring(tc.text(h), "2 of 4 folders (1 failed)");
            p2p_waitbar_rev1("tick", h, 1);
            p2p_waitbar_rev1("tick", h, 1);
            tc.verifySubstring(tc.text(h), "4 of 4 folders (1 failed)");
            tc.verifyEqual(string(h.Name), "Multi-Folder Pathloss 100%");
            tc.verifyTrue(isgraphics(h), "the bar stays until part 1 closes it");
            p2p_waitbar_rev1("close", h);
            tc.verifyFalse(isgraphics(h));
        end

        function restart_counts_finished_folders(tc)
            h = p2p_waitbar_rev1("start", "Multi-Folder Pathloss", 10, 6);
            tc.addTeardown(@() p2p_waitbar_rev1("close", h));
            tc.assumeTrue(isgraphics(h), "no display");
            tc.verifySubstring(tc.text(h), "6 of 10 folders");
            tc.verifyEqual(string(h.Name), "Multi-Folder Pathloss 60%");
            % One folder in 100 s this run, 3 left: 300 s = 5 min
            s = getappdata(h, "p2p_waitbar"); s.start = s.start - seconds(100);
            setappdata(h, "p2p_waitbar", s);
            p2p_waitbar_rev1("tick", h, 0);
            tc.verifySubstring(tc.text(h), "7 of 10 folders");
            tc.verifySubstring(tc.text(h), "Remaining about 5 min");
        end

        function two_bars_have_different_names(tc)
            % Nick, 2026-12-22: the multi-folder bar and the single-folder ITM bar
            a = p2p_waitbar_rev1("start", "Multi-Folder Pathloss", 3, 0);
            b = p2p_waitbar_rev1("start", "Single-Folder ITM", 64, 0, "unit", "chunks", "detail", "X_1_A", "slot", 2);
            tc.addTeardown(@() p2p_waitbar_rev1("close", a));
            tc.addTeardown(@() p2p_waitbar_rev1("close", b));
            tc.assumeTrue(isgraphics(a) && isgraphics(b), "no display");
            tc.verifyNotEqual(a, b);
            p2p_waitbar_rev1("tick", b, 0);
            tc.verifyEqual([string(a.Name), string(b.Name)], ["Multi-Folder Pathloss 0%", "Single-Folder ITM 2%"]);
            tc.verifySubstring(tc.text(b), "Single-Folder ITM: X_1_A: 1 of 64 chunks");
            tc.verifySubstring(tc.text(a), "0 of 3 folders");       % its own count
            tc.verifyLessThanOrEqual(b.Position(2) + b.Position(4), a.Position(2));   % below, no overlap
        end

        function closing_the_bar_never_stops_a_run(tc)
            h = p2p_waitbar_rev1("start", "Multi-Folder Pathloss", 2, 0);
            delete(h);                                         % the user closes it
            tc.verifyWarningFree(@() p2p_waitbar_rev1("tick", h, 0));
            tc.verifyWarningFree(@() p2p_waitbar_rev1("close", h));
            tc.verifyWarningFree(@() p2p_waitbar_rev1("tick", [], 0));   % no display: no bar
            tc.verifyWarningFree(@() p2p_waitbar_rev1("close", []));
        end

        function batch_runs_have_no_bar(tc)
            % waitbar froze two unattended runs on a busy Mac (2026-12-29)
            tc.assumeTrue(batchStartupOptionUsed, "only in matlab -batch");
            tc.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture("P2P_WAITBAR_IN_BATCH", ""));
            h = p2p_waitbar_rev1("start", "Multi-Folder Pathloss", 4, 0);
            tc.verifyEmpty(h);
            tc.verifyWarningFree(@() p2p_waitbar_rev1("tick", h, 0));
            tc.verifyWarningFree(@() p2p_waitbar_rev1("close", h));
        end
    end

    methods (Static)
        function t = text(h)
            t = strjoin(string(get(findall(h, "Type", "text"), "String")), " ");
            if t == "", t = strjoin(string(h.CurrentAxes.Title.String), " "); end
        end
    end
end
