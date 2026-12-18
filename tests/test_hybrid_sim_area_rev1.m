classdef test_hybrid_sim_area_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_SIM_AREA_REV1 Tests for hybrid_sim_area_rev1 (synthetic polygons).
    properties
        Buffer
    end
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            [lat, lon] = reckon(38.5, -98.5, 100, (0:5:355).', wgs84Ellipsoid("km"));
            tc.Buffer = [lat, lon];
        end
    end
    methods (Test)
        function one_overlap_is_the_intersection(tc)
            clip = polyshape([-110 -98.5 -98.5 -110], [30 30 45 45]);   % west half
            [p, bb] = hybrid_sim_area_rev1(1, tc.Buffer, clip);
            ref = intersect(polyshape(tc.Buffer(:, 2), tc.Buffer(:, 1)), clip);
            tc.verifyEqual(area(p), area(ref), RelTol=1e-12);
            tc.verifyLessThanOrEqual(max(bb(:, 2)), -98.5 + 1e-12);
            tc.verifyEqual(bb(1, :), bb(end, :), "border_bound is closed");
        end
        function several_overlaps_take_the_convex_hull(tc)
            clip = polyshape({[-110 -99.2 -99.2 -110], [-97.8 -90 -90 -97.8]}, {[30 30 45 45], [30 30 45 45]});
            [p, ~] = hybrid_sim_area_rev1(1, tc.Buffer, clip);
            pieces = intersect(polyshape(tc.Buffer(:, 2), tc.Buffer(:, 1)), clip);
            tc.verifyEqual(pieces.NumRegions, 2);
            tc.verifyEqual(area(p), area(convhull(pieces)), RelTol=1e-12);
            tc.verifyTrue(isinterior(p, -98.5, 38.5), "the hull spans the gap between the pieces");
        end
        function no_overlap_keeps_the_buffer(tc)
            clip = polyshape([0 1 1 0], [0 0 1 1]);
            p = hybrid_sim_area_rev1(1, tc.Buffer, clip);
            tc.verifyEqual(area(p), area(polyshape(tc.Buffer(:, 2), tc.Buffer(:, 1))), RelTol=1e-12);
        end
        function degenerate_buffer_errors(tc)
            tc.verifyError(@() hybrid_sim_area_rev1(1, repmat([38 -98], 4, 1), polyshape([0 1 1], [0 0 1])), ...
                "single_entry:HybridGrid");
        end
    end
end
