classdef test_hybrid_square_points_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_SQUARE_POINTS_REV1 Tests for hybrid_square_points_rev1 (synthetic area).
    properties
        Bound
        Clip
    end
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            for p = ["data", "lib", "src"]
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, p)));
            end
            [lat, lon] = reckon(38.5, -98.5, 40, (0:10:350).', wgs84Ellipsoid("km"));
            tc.Bound = [lat, lon; lat(1), lon(1)];
            tc.Clip = load("ds_poly_us_cont_50km.mat").ds_poly_us_cont_50km;
        end
    end
    methods (Test)
        function spacing_and_inside(tc)
            [sq, used] = hybrid_square_points_rev1(1, tc.Bound, 10, tc.Clip);
            tc.verifyTrue(used);
            tc.verifyTrue(all(isinterior(polyshape(tc.Bound(:, 2), tc.Bound(:, 1)), sq(:, 2), sq(:, 1))));
            % nearest neighbor of interior lattice points is about 10 km
            d = distance(sq(1, 1), sq(1, 2), sq(2:end, 1), sq(2:end, 2), wgs84Ellipsoid("km"));
            tc.verifyEqual(min(d), 10, RelTol=0.15);
            tc.verifySize(sq, [size(sq, 1) 2]);
        end
        function clip_cuts_points(tc)
            clip = polyshape([-110 -98.5 -98.5 -110], [30 30 45 45]);
            sq = hybrid_square_points_rev1(1, tc.Bound, 10, clip);
            tc.verifyTrue(all(sq(:, 2) <= -98.5 + 1e-12));
        end
        function fallback_when_nothing_in_clip(tc)
            [sq_all, ~] = hybrid_square_points_rev1(1, tc.Bound, 10, polyshape([-110 -90 -90 -110], [30 30 45 45]));
            [sq, used] = hybrid_square_points_rev1(1, tc.Bound, 10, polyshape([0 1 1 0], [0 0 1 1]));
            tc.verifyFalse(used);
            tc.verifyEqual(sq, sq_all, "all points kept, as the wrapper does");
        end
        function repeated_point_kept_once(tc)
            % This keyhole buffer makes grid_points_app repeat a point
            ell = wgs84Ellipsoid("km");
            kaz = (0:0.1:359.9).';
            reach = 60 + 240*(abs(mod(kaz - 42.5 + 180, 360) - 180) <= 2);
            [bl, bo] = reckon(38.5, -98.5, reach, kaz, ell);
            [~, bb] = hybrid_sim_area_rev1(1, [bl, bo; bl(1), bo(1)], tc.Clip);
            [~, raw] = evalc("grid_points_app(1, bb, 10)");   % lib prints
            raw = raw(isinterior(tc.Clip, raw(:, 2), raw(:, 1)), 1:2);
            n_raw = size(uniquetol(raw, 1e-5, ByRows=true, DataScale=1), 1);
            tc.assumeLessThan(n_raw, size(raw, 1), "the lib grid has a repeat here");
            sq = hybrid_square_points_rev1(1, bb, 10, tc.Clip);
            tc.verifySize(sq, [n_raw, 2]);
            [~, ia] = ismembertol(sq, raw, 1e-5, ByRows=true, DataScale=1);
            tc.verifyTrue(issorted(ia), "first copy kept, order kept");
        end
    end
    methods (Test, TestTags = {'Slow'})
        function matches_lib_wrapper(tc)
            % The same points as wrapper_grid_points_rev2_outside_USA (lib)
            folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(folder));
            ref = wrapper_grid_points_rev2_outside_USA(1, 'T1', 40, 10, tc.Bound, tc.Bound, 25);
            sq = hybrid_square_points_rev1(1, tc.Bound, 10, tc.Clip);
            ref = uniquetol(ref(:, 1:2), 1e-5, ByRows=true, DataScale=1);   % this function drops repeats
            tc.verifyEqual(sortrows(round(sq, 9)), sortrows(round(ref, 9)), AbsTol=1e-8);   % round: rows tie in latitude
        end
    end
end
