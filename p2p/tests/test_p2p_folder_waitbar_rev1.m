classdef test_p2p_folder_waitbar_rev1 < matlab.unittest.TestCase
    %TEST_P2P_FOLDER_WAITBAR_REV1 The multi-folder waitbar of part 1 (Nick, 2026-12-22).
    %   Run with: runtests('test_p2p_folder_waitbar_rev1')

    methods (TestClassSetup)
        function add_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (Test)
        function ticks_after_each_folder(tc)
            h = p2p_folder_waitbar_rev1("start", "Multi-Folder Pathloss", 4, 0);
            tc.addTeardown(@() p2p_folder_waitbar_rev1("close", h));
            tc.assumeTrue(isgraphics(h), "no display");
            tc.verifySubstring(tc.text(h), "0 of 4 folders");
            p2p_folder_waitbar_rev1("tick", h, 0);
            tc.verifySubstring(tc.text(h), "1 of 4 folders");
            tc.verifySubstring(tc.text(h), "Remaining");
            tc.verifyEqual(string(h.Name), "25%");
            p2p_folder_waitbar_rev1("tick", h, 1);
            tc.verifySubstring(tc.text(h), "2 of 4 folders (1 failed)");
            p2p_folder_waitbar_rev1("tick", h, 1);
            p2p_folder_waitbar_rev1("tick", h, 1);
            tc.verifySubstring(tc.text(h), "4 of 4 folders (1 failed)");
            tc.verifyEqual(string(h.Name), "100%");
            tc.verifyTrue(isgraphics(h), "the bar stays until part 1 closes it");
            p2p_folder_waitbar_rev1("close", h);
            tc.verifyFalse(isgraphics(h));
        end

        function restart_counts_finished_folders(tc)
            h = p2p_folder_waitbar_rev1("start", "Multi-Folder Pathloss", 10, 6);
            tc.addTeardown(@() p2p_folder_waitbar_rev1("close", h));
            tc.assumeTrue(isgraphics(h), "no display");
            tc.verifySubstring(tc.text(h), "6 of 10 folders");
            tc.verifyEqual(string(h.Name), "60%");
            % One folder in 100 s this run, 3 left: 300 s = 5 min
            s = getappdata(h, "p2p_folder_waitbar"); s.start = s.start - seconds(100);
            setappdata(h, "p2p_folder_waitbar", s);
            p2p_folder_waitbar_rev1("tick", h, 0);
            tc.verifySubstring(tc.text(h), "7 of 10 folders");
            tc.verifySubstring(tc.text(h), "Remaining about 5 min");
        end

        function closing_the_bar_never_stops_a_run(tc)
            h = p2p_folder_waitbar_rev1("start", "Multi-Folder Pathloss", 2, 0);
            delete(h);                                         % the user closes it
            tc.verifyWarningFree(@() p2p_folder_waitbar_rev1("tick", h, 0));
            tc.verifyWarningFree(@() p2p_folder_waitbar_rev1("close", h));
            tc.verifyWarningFree(@() p2p_folder_waitbar_rev1("tick", [], 0));   % no display: no bar
            tc.verifyWarningFree(@() p2p_folder_waitbar_rev1("close", []));
        end
    end

    methods (Static)
        function t = text(h)
            t = strjoin(string(get(findall(h, "Type", "text"), "String")), " ");
            if t == "", t = strjoin(string(h.CurrentAxes.Title.String), " "); end
        end
    end
end
