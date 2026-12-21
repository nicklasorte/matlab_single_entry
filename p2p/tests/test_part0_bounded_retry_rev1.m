classdef test_part0_bounded_retry_rev1 < matlab.unittest.TestCase
    %TEST_PART0_BOUNDED_RETRY_REV1 Part 0 rev13 retries a fixed number of times and doesn't sleep after a success.
    %   The red team review of 2026-12-21 found unbounded while loops around
    %   cd, mkdir, save, and saveas in part 0 rev13 (an unattended server can
    %   hang in them), and the 2026-12-21 profile found a pause(0.1) after
    %   each success (about 2 s a location). These checks read the source.
    %   Run with: runtests('test_part0_bounded_retry_rev1')

    properties
        Lines
    end

    methods (TestClassSetup)
        function read_source(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            file = fullfile(root, "src", "part0_grid_pts_azi_pathloss_folders_rev13_custant.m");
            txt = readlines(file);
            code = strtrim(extractBefore(txt + "%", "%"));   % drop comments
            tc.Lines = code;
        end
    end

    methods (Test)
        function no_unbounded_retry_loops(tc)
            % Before the change: 16 while(retry_...==1) loops and 2 while status==0 loops
            hits = tc.Lines(~cellfun(@isempty, regexp(tc.Lines, "^while\s*\(?\s*(retry_\w+\s*==\s*1|status\s*==\s*0)", "once")));
            tc.verifyEmpty(hits, "unbounded retry loops remain");
        end

        function every_while_loop_is_gone(tc)
            % Part 0 rev13 has no other while loop, so none should remain
            tc.verifyEqual(nnz(startsWith(tc.Lines, "while")), 0);
        end

        function pause_only_after_a_failure(tc)
            % A pause must sit in a catch block (wait before the next try),
            % never in a try block or after the block ends
            stack = strings(0);
            bad = [];
            opener = "^(if|for|parfor|while|switch|try|function)\>";
            for k = 1:numel(tc.Lines)
                L = tc.Lines(k);
                if L == "catch" || startsWith(L, "catch ")
                    stack(end) = "catch";
                elseif ~isempty(regexp(L, opener, "once")) && isempty(regexp(L, "\<end;?$", "once"))
                    stack(end + 1) = extractBefore(L + " ", " ");   %#ok<AGROW>
                    stack(end) = regexprep(stack(end), "\W.*", "");
                elseif ~isempty(regexp(L, "^end;?$", "once"))
                    stack(end) = [];
                elseif startsWith(L, "pause(") && k > 1 && startsWith(tc.Lines(k - 1), "geobasemap")
                    % waits for the basemap tiles before a figure is saved; allowed
                elseif startsWith(L, "pause(")
                    tc_stack = stack(ismember(stack, ["try", "catch"]));
                    if isempty(tc_stack) || tc_stack(end) ~= "catch"
                        bad(end + 1) = k; %#ok<AGROW>
                    end
                end
            end
            tc.verifyEmpty(bad, "pause outside a catch block at lines " + strjoin(string(bad), ", "));
        end

        function no_wait_for_a_key(tc)
            % A bare pause waits for a key press, which never comes on a server
            hits = find(matches(tc.Lines, ["pause", "pause;"]));
            tc.verifyEmpty(hits, "bare pause at lines " + strjoin(string(hits), ", "));
        end
    end
end
