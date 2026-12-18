classdef test_hybrid_radial_reach_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_RADIAL_REACH_REV1 Tests for hybrid_radial_reach_rev1.
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end
    methods (Test)
        function nearest_row(tc)
            kh = [(0:1:359).', zeros(360, 1), (0:1:359).' + 100];      % reach = 100 + azimuth
            tc.verifyEqual(hybrid_radial_reach_rev1(kh, [10.2 10.7 200]), [110 111 300]);
        end
        function wraps_across_zero(tc)
            kh = [(0:1:359).', zeros(360, 1), (0:1:359).' + 100];
            tc.verifyEqual(hybrid_radial_reach_rev1(kh, 359.8), 100, "0 is 0.2 degrees away, 359 is 0.8");
            tc.verifyEqual(hybrid_radial_reach_rev1(kh, 359.4), 459);
        end
        function table_with_0_and_360(tc)
            kh = [(0:90:360).', zeros(5, 1), [1; 2; 3; 4; 5]];
            r = hybrid_radial_reach_rev1(kh, [0 359 1]);
            % 0 and 360 are the same azimuth: every query ties between rows 1
            % and 5, and a tie takes the larger reach, 5
            tc.verifyEqual(r, [5 5 5]);
        end
        function tie_takes_larger_reach(tc)
            % 42.5 is 0.5 from rows 42 (reach 60) and 43 (reach 260): 260
            % whichever row comes first
            kh = [(0:359).', zeros(360, 1), repmat(60, 360, 1)];
            kh(44, 3) = 260;                                    % row 44 is azimuth 43
            tc.verifyEqual(hybrid_radial_reach_rev1(kh, 42.5), 260);
            kh = [(0:359).', zeros(360, 1), repmat(60, 360, 1)];
            kh(43, 3) = 260;                                    % row 43 is azimuth 42
            tc.verifyEqual(hybrid_radial_reach_rev1(kh, 42.5), 260);
        end
        function unsorted_table(tc)
            kh = [(0:1:359).', zeros(360, 1), (0:1:359).' + 100];
            perm = kh(randperm(RandStream("mt19937ar", "Seed", 1), 360), :);
            az = [0.3 45.6 180 270.2 359.9];
            tc.verifyEqual(hybrid_radial_reach_rev1(perm, az), hybrid_radial_reach_rev1(kh, az));
        end
        function shape_kept(tc)
            kh = [(0:1:359).', zeros(360, 1), ones(360, 1)];
            tc.verifySize(hybrid_radial_reach_rev1(kh, [1 2; 3 4]), [2 2]);
        end
        function bad_tables(tc)
            tc.verifyError(@() hybrid_radial_reach_rev1([0 1; 90 1], 5), "single_entry:HybridGrid");
            tc.verifyError(@() hybrid_radial_reach_rev1([0 0 NaN; 90 0 1], 5), "single_entry:HybridGrid");
            tc.verifyError(@() hybrid_radial_reach_rev1([0 0 -1; 90 0 1], 5), "single_entry:HybridGrid");
        end
    end
end
