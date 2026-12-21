classdef test_p2p_trace_rev1 < matlab.unittest.TestCase
    %TEST_P2P_TRACE_REV1 The past text area breadcrumbs: caller's function and real line number.
    %   Nick's compiled apps show "<function>: Line <n>" in the past text
    %   area to debug a run on a server. p2p_trace_rev1 reads the name and
    %   line from dbstack, so they can't go stale. The source checks make
    %   sure every part of the run leaves breadcrumbs.
    %   Run with: runtests('test_p2p_trace_rev1')

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(fileparts(root), "lib")));
        end
    end

    methods (Test)
        function label_names_the_caller_and_its_line(tc)
            here = dbstack;
            line = here(1).line + 2;                        % the helper is called two lines below dbstack
            label = p2p_trace_rev1([], "loading");
            % dbstack names a test method test_p2p_trace_rev1.<method>
            tc.verifyEqual(label, string(here(1).name) + ": Line " + line + ": loading");
        end

        function no_message(tc)
            here = dbstack;
            line = here(1).line + 2;                        % two lines below dbstack
            label = p2p_trace_rev1([]);
            tc.verifyEqual(label, string(here(1).name) + ": Line " + line);
        end

        function every_part_leaves_breadcrumbs(tc)
            % Each function the app's run goes through calls p2p_trace_rev1
            % at least this many times (part 0 rev13 has its own labels)
            need = ["p2p_app_run_rev1", 3
                    "wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev20", 6
                    "part1_calc_pathloss_clutter2108_dist_max64_rev17", 10
                    "pathloss_chunk_cache_rev1", 4
                    "part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16", 10];
            for k = 1:size(need, 1)
                file = which(need(k, 1));
                tc.assertNotEmpty(file, need(k, 1));
                code = readlines(file);
                code = strtrim(extractBefore(code + "%", "%"));
                n = nnz(contains(code, "p2p_trace_rev1("));
                tc.verifyGreaterThanOrEqual(n, double(need(k, 2)), need(k, 1));
            end
        end
    end
end
