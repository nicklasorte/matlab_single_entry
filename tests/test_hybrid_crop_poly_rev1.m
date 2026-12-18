classdef test_hybrid_crop_poly_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_CROP_POLY_REV1 Tests for hybrid_crop_poly_rev1.
    properties
        Clip
    end
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            for p = ["data", "src"]
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, p)));
            end
            tc.Clip = load("ds_poly_us_cont_50km.mat").ds_poly_us_cont_50km;
        end
    end
    methods (Test)
        function same_answer_fewer_vertices(tc)
            % Points straddling the coast, so some are outside
            [lon, lat] = meshgrid(linspace(-125.5, -121, 40), linspace(36, 39, 30));
            local = hybrid_crop_poly_rev1(tc.Clip, lat(:), lon(:));
            tc.verifyLessThan(size(local.Vertices, 1), size(tc.Clip.Vertices, 1) / 5);
            full = isinterior(tc.Clip, lon(:), lat(:));
            tc.assumeTrue(any(full) && ~all(full), "points on both sides of the edge");
            tc.verifyEqual(isinterior(local, lon(:), lat(:)), full);
        end
        function no_points_returns_poly(tc)
            tc.verifyEqual(hybrid_crop_poly_rev1(tc.Clip, [], []), tc.Clip);
        end
        function points_at_every_box_edge(tc)
            % Kansas, far inside the clip: every point is inside, including
            % the ones on the box's west, east, south and north edges
            [lon, lat] = meshgrid(linspace(-100, -97, 7), linspace(37.5, 39.5, 5));
            local = hybrid_crop_poly_rev1(tc.Clip, lat(:), lon(:));
            tc.verifyTrue(all(isinterior(local, lon(:), lat(:))));   % expected: 35 of 35
        end
    end
end
