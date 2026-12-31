classdef test_argument_checks_shared_rev1 < matlab.unittest.TestCase
    %TEST_ARGUMENT_CHECKS_SHARED_REV1 Arrays that have to match in size stop when they don't, and good calls work.
    %   Run with: runtests('test_argument_checks_shared_rev1')

    methods (TestClassSetup)
        function code(tc)
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(fileparts(fileparts(mfilename("fullpath"))), "src")));
        end
    end

    methods (Test)
        function zone_population(tc)
            % A 1-degree box holds the first tract center, and not the second
            box = [0 0; 0 1; 1 1; 1 0; 0 0];
            [pop, id] = p2_zone_population_rev1(box, [0.5; 5], [0.5; 5], [10; 20], [1; 2]);
            tc.verifyEqual([pop, id], [10 1]);
            tc.verifyEqual(p2_zone_population_rev1(zeros(0, 2), [0.5; 5], [0.5; 5], [10; 20], [1; 2]), 0);
            tc.verifyError(@() p2_zone_population_rev1(box, [0.5; 5], 0.5, [10; 20], [1; 2]), "p2p:Part2Inputs");
            tc.verifyError(@() p2_zone_population_rev1(box, [0.5; 5], [0.5; 5], [10; 20; 30], [1; 2]), "p2p:Part2Inputs");
            tc.verifyError(@() p2_zone_population_rev1(box, [0.5; 5], [0.5; 5], [10; 20], 1), "p2p:Part2Inputs");
        end

        function margins(tc)
            % One margin for two sim points used to count for both
            bs = [39.1 -98; 39.2 -98];
            tc.verifyError(@() p2_radial_zones_rev1([39 -98], bs, 5, 0, 1), "p2p:Part2Inputs");
            tc.verifyError(@() p2_zones_rev2(bs, [39 -98 10], 5, [5; 5], 0, [0 150 20], 1), "p2p:Part2Inputs");
            tc.verifyError(@() p2_zones_rev2(bs, [39 -98 10], [5; 5], 5, 0, [0 150 20], 1), "p2p:Part2Inputs");
        end

        function zone_checks(tc)
            box = [0 0; 0 1; 1 1; 1 0; 0 0];
            c = p2_zone_checks_rev1(box, [0.5 0.5 10]);
            tc.verifyTrue(c.simple && c.contains_rx);
            tc.verifyFalse(p2_zone_checks_rev1([], [0.5 0.5]).contains_rx);
            tc.verifyError(@() p2_zone_checks_rev1(box, zeros(0, 2)), "MATLAB:validators:mustBeNonempty");
            tc.verifyError(@() p2_zone_checks_rev1((1:4).', [0.5 0.5]), "p2p:Part2Inputs");
        end

        function areas_by_zones(tc)
            box = [0 0; 0 1; 1 1; 1 0; 0 0];
            tc.verifyEqual(p7_share_rev1({box}, {box; box + 5}, [true; false]), [1; 0]);
            tc.verifyEqual(full(p7_touch_rev1({box}, {box; box + 5}, false(2, 1))), [true; false]);
            tc.verifyError(@() p7_share_rev1({box}, {box; box + 5}, true), "p2p:Part7Inputs");
            tc.verifyError(@() p7_touch_rev1({box}, {box; box + 5}, false), "p2p:Part7Inputs");
        end

        function join_by(tc)
            tc.verifyEqual(p4_join_by_rev1(["a"; "b"; "c"], [1; 1; 3], 3), ["a; b"; ""; "c"]);
            tc.verifyEqual(p4_join_by_rev1(strings(0, 1), zeros(0, 1), 2), [""; ""]);
            tc.verifyError(@() p4_join_by_rev1(["a"; "b"], [1; 4], 3), "p2p:JoinBy");
            tc.verifyError(@() p4_join_by_rev1(["a"; "b"; "c"], [1; 2], 3), "p2p:JoinBy");
        end

        function modes(tc)
            % Mode 999 is a failed path
            tc.verifyEqual(seadlib_error_level_rev1([100; 120], [1; 999]), [100; 9999]);
            tc.verifyError(@() seadlib_error_level_rev1([100; 120], 1), "p2p:SeadlibError");
        end
    end
end
