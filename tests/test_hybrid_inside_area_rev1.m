classdef test_hybrid_inside_area_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_INSIDE_AREA_REV1 Tests for hybrid_inside_area_rev1 (synthetic polygons).
    %   The function must return exactly what grid_points_hybrid_rev1 used
    %   before, isinterior(polybuffer(sim_poly, tol_deg), lon, lat), for
    %   points inside, on the edge, inside the tolerance band, past it, and
    %   in a hole.
    %   Run with: runtests('test_hybrid_inside_area_rev1')

    properties
        Square
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.Square = polyshape([0 1 1 0], [0 0 1 1]);   % 1 by 1 degree, x = lon, y = lat
        end
    end

    methods (Test)
        function hand_worked_points(tc)
            % Square [0,1] x [0,1] degrees, tolerance 0.1 degree, round joins
            lon = [0.5; 1.0; 1.05; 1.2; 1.06; 1.08];
            lat = [0.5; 0.5; 0.5;  0.5; 1.06; 1.08];
            % 0.5,0.5 inside -> true; on the edge -> true;
            % 0.05 past the edge (< 0.1) -> true; 0.2 past -> false;
            % corner offset 0.06,0.06 is 0.085 from the corner (< 0.1) -> true;
            % corner offset 0.08,0.08 is 0.113 from the corner (> 0.1) -> false
            expected = [true; true; true; false; true; false];
            tc.verifyEqual(hybrid_inside_area_rev1(tc.Square, 0.1, lat, lon), expected);
        end

        function matches_the_buffered_test(tc)
            % Random points over and around a polygon with two regions and a hole
            outer = polyshape({[0 3 3 0], [1 2 2 1], [4 5 5 4]}, {[0 0 3 3], [1 1 2 2], [0 0 1 1]});
            rs = RandStream("mrg32k3a", Seed=11);
            lon = -0.5 + 6 * rand(rs, 4000, 1);
            lat = -0.5 + 4 * rand(rs, 4000, 1);
            for tol = [1e-6, 0.05, 0.3]
                ref = isinterior(polybuffer(outer, tol), lon, lat);
                tc.verifyEqual(hybrid_inside_area_rev1(outer, tol, lat, lon), ref, "tol " + tol);
                tc.verifyTrue(any(~ref) && any(ref), "the points fall both inside and outside");
            end
        end

        function hole_point_inside_the_band_counts(tc)
            % A point in a hole, 0.05 from the hole's edge, is inside the
            % buffered area (the buffer shrinks the hole by 0.1)
            p = polyshape({[0 3 3 0], [1 2 2 1]}, {[0 0 3 3], [1 1 2 2]});
            tc.verifyFalse(isinterior(p, 1.05, 1.5));
            tc.verifyTrue(hybrid_inside_area_rev1(p, 0.1, 1.5, 1.05));
            tc.verifyFalse(hybrid_inside_area_rev1(p, 0.1, 1.5, 1.5), "the hole's center stays out");
        end

        function no_points(tc)
            tc.verifyEqual(hybrid_inside_area_rev1(tc.Square, 0.1, zeros(0, 1), zeros(0, 1)), false(0, 1));
        end
    end
end
