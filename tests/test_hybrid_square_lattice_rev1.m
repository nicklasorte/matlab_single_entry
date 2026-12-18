classdef test_hybrid_square_lattice_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_SQUARE_LATTICE_REV1 Tests for hybrid_square_lattice_rev1.
    %   It must give the points of grid_points_app (lib) without the loops.
    properties
        Ell
    end
    properties (TestParameter)
        shape = struct('circle_40km', "circle", 'keyhole', "keyhole", 'square', "square")
        spacing = struct('s5', 5, 's10', 10)
    end
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            for p = ["lib", "src"]
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, p)));
            end
            tc.Ell = wgs84Ellipsoid("km");
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("MATLAB:polyshape:repairedBySimplify"));
        end
    end
    methods
        function b = bound(tc, shape)
            switch shape
                case "circle"
                    [la, lo] = reckon(38.5, -98.5, 40, (0:10:350).', tc.Ell);
                case "keyhole"
                    kaz = (0:0.1:359.9).';
                    r = 60 + 240*(abs(mod(kaz - 42.5 + 180, 360) - 180) <= 2);
                    [la, lo] = reckon(38.5, -98.5, r, kaz, tc.Ell);
                case "square"
                    la = [38; 38; 38.6; 38.6]; lo = [-99; -98.2; -98.2; -99];
            end
            b = [la, lo; la(1), lo(1)];
        end
    end
    methods (Test)
        function matches_grid_points_app(tc, shape, spacing)
            b = tc.bound(shape);
            [~, ref] = evalc("grid_points_app(1, b, spacing)");   % lib prints
            got = hybrid_square_lattice_rev1(b, spacing);
            tc.verifyEqual(got, ref, AbsTol=1e-9);
        end
        function single_point_bound(tc)
            tc.verifyEqual(hybrid_square_lattice_rev1([38 -98], 5), [38 -98]);
        end
    end
end
