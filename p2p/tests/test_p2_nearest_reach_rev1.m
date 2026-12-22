classdef test_p2_nearest_reach_rev1 < matlab.unittest.TestCase
    %TEST_P2_NEAREST_REACH_REV1 Vectorized nearest-row reach, equal to the grid's rule.
    %   p2_nearest_reach_rev1 must return exactly what
    %   hybrid_radial_reach_rev1 (part 0's grid) returns: the reach of the
    %   table row nearest on the circle, ties to the larger reach.
    %   DRAFT//PRE-DECISIONAL.

    methods (TestClassSetup)
        function add_paths(tc)
            here = fileparts(mfilename("fullpath"));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(here, "..", "..", "src")));
        end
    end

    methods (Test)
        function equals_the_grids_rule(tc)
            % Random tables: integer-degree, 0.1 degree, and scattered rows,
            % with repeated azimuths and both 0 and 360; queries at random,
            % on every table azimuth, and on every midpoint (ties).
            s = RandStream("mrg32k3a", Seed=11);
            tables = {(0:359).', (0:0.1:359.9).', sort(360*rand(s, 40, 1)), [0; 90; 90; 180; 270; 360]};
            for k = 1:numel(tables)
                a = tables{k};
                r = round(300*rand(s, numel(a), 1), 1);
                tbl = [a, zeros(numel(a), 1), r];
                u = unique(mod(a, 360));
                mid = (u + [u(2:end); u(1) + 360]) / 2;
                q = [360*rand(s, 2000, 1); a; mid; -0.5; 720.3];
                tc.verifyEqual(p2_nearest_reach_rev1(tbl, q), hybrid_radial_reach_rev1(tbl, q), sprintf("table %d", k));
            end
        end

        function shape_and_errors(tc)
            tbl = [(0:359).', zeros(360, 1), (1:360).'];
            tc.verifyEqual(size(p2_nearest_reach_rev1(tbl, zeros(3, 4))), [3 4]);
            tc.verifyEqual(p2_nearest_reach_rev1(tbl, 359.6), 1);       % row 0 (0.4 away), not 359
            tc.verifyError(@() p2_nearest_reach_rev1(tbl(:, 1:2), 1), "p2p:NearestReach");
            bad = tbl; bad(5, 3) = -1;
            tc.verifyError(@() p2_nearest_reach_rev1(bad, 1), "p2p:NearestReach");
        end
    end
end
