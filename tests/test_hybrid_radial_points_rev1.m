classdef test_hybrid_radial_points_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_RADIAL_POINTS_REV1 Tests for hybrid_radial_points_rev1.
    properties (Constant)
        Pt = [38.5 -98.5]
    end
    properties
        Ell
    end
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.Ell = wgs84Ellipsoid("km");
        end
    end
    methods (Test)
        function spacing_reach_and_geometry(tc)
            [p, az, d] = hybrid_radial_points_rev1(1, tc.Pt, [0 90], [30 25], 10, 1, thin=false);
            tc.verifyEqual(d, [10; 20; 30; 10; 20], "reach is inclusive (30) and floors (25 -> 20)");
            tc.verifyEqual(az, [0; 0; 0; 90; 90]);
            dd = distance(tc.Pt(1), tc.Pt(2), p(:, 1), p(:, 2), tc.Ell);
            aa = azimuth(tc.Pt(1), tc.Pt(2), p(:, 1), p(:, 2), tc.Ell);
            tc.verifyEqual(dd, d, AbsTol=1e-6);
            tc.verifyEqual(abs(mod(aa - az + 180, 360) - 180), zeros(5, 1), AbsTol=1e-6);
        end
        function min_distance(tc)
            [~, ~, d] = hybrid_radial_points_rev1(1, tc.Pt, 0, 3, 0.5, 1, thin=false);
            tc.verifyEqual(d, (1:0.5:3).', "AbsTol", 1e-12, "0.5 km dropped, 1 km kept");
        end
        function edge_point_when_no_step_fits(tc)
            % reach 4 km < first step 5 km on every radial: one point at the
            % area's edge (4 km) on each radial
            [p, az, d] = hybrid_radial_points_rev1(1, tc.Pt, [0 90], [4 4], 5, 1, thin=false);
            tc.verifyEqual(d, [4; 4]);
            tc.verifyEqual(az, [0; 90]);
            dd = distance(tc.Pt(1), tc.Pt(2), p(:, 1), p(:, 2), tc.Ell);
            tc.verifyEqual(dd, [4; 4], AbsTol=1e-6);
        end
        function edge_point_skips_radials_inside_min_distance(tc)
            % reach 0.5 km < min_dist 1 km: no point on that radial
            [~, az, d] = hybrid_radial_points_rev1(1, tc.Pt, [0 90], [4 0.5], 5, 1, thin=false);
            tc.verifyEqual(d, 4); tc.verifyEqual(az, 0);
        end
        function no_edge_point_when_a_step_fits(tc)
            % radial 0 has steps 10, 20, 30; radial 90 (4 km) stays empty
            [~, az, d] = hybrid_radial_points_rev1(1, tc.Pt, [0 90], [30 4], 10, 1, thin=false);
            tc.verifyEqual(d, [10; 20; 30]); tc.verifyEqual(az, [0; 0; 0]);
        end
        function edge_only_option(tc)
            % edge_only=true: one point at each radial's reach even when steps fit
            [~, az, d] = hybrid_radial_points_rev1(1, tc.Pt, [0 90], [30 4], 10, 1, thin=false, edge_only=true);
            tc.verifyEqual(d, [30; 4]); tc.verifyEqual(az, [0; 90]);
        end
        function all_inside_min_distance_gives_none(tc)
            [p, az, d] = hybrid_radial_points_rev1(1, tc.Pt, [0 90], [0.5 0.5], 5, 1);
            tc.verifyEmpty(p); tc.verifyEmpty(az); tc.verifyEmpty(d);
        end
        function thinned_edge_ring_keeps_the_anchor_sector(tc)
            % 360 radials of 1.2 km, 10 km step: thinning needs
            % ceil(10/(1.2*pi/180)) = 478 > 360, so off-sector radials keep
            % only k = 0 (the anchor); the +-3 deg sector keeps 357..3 deg: 7 points
            [~, az, d] = hybrid_radial_points_rev1(1, tc.Pt, 0:359, repmat(1.2, 1, 360), 10, 1, ...
                anchor_deg=0, step_deg=1, sector_halfwidth_deg=3);
            tc.verifyEqual(sort(az), [0; 1; 2; 3; 357; 358; 359]);
            tc.verifyEqual(d, repmat(1.2, 7, 1));
        end
        function thinning_applied(tc)
            az = 0:359; reach = repmat(50, 1, 360);
            [p_all, ~, ~] = hybrid_radial_points_rev1(1, tc.Pt, az, reach, 5, 1, thin=false);
            [p_thin, a_thin, ~] = hybrid_radial_points_rev1(1, tc.Pt, az, reach, 5, 1, anchor_deg=0, step_deg=1, ...
                sector_halfwidth_deg=0);
            tc.verifyEqual(size(p_all, 1), 3600);
            tc.verifyLessThan(size(p_thin, 1), size(p_all, 1));
            tc.verifyEqual(nnz(a_thin == 0), 10, "the anchor radial is complete");
        end
        function two_protection_points(tc)
            pts = [tc.Pt; tc.Pt + [0.1 0]];
            [p, az, d] = hybrid_radial_points_rev1(1, pts, 0, 20, 10, 1, thin=false);
            tc.verifySize(p, [4 2]); tc.verifySize(az, [4 1]); tc.verifySize(d, [4 1]);
            d2 = distance(pts(2, 1), pts(2, 2), p(3:4, 1), p(3:4, 2), tc.Ell);
            tc.verifyEqual(d2, [10; 20], AbsTol=1e-6);
        end
        function errors(tc)
            tc.verifyError(@() hybrid_radial_points_rev1(1, tc.Pt, [0 90], 20, 10, 1), "single_entry:HybridGrid");
            tc.verifyError(@() hybrid_radial_points_rev1(1, 38.5, 0, 20, 10, 1), "single_entry:HybridGrid");
            tc.verifyError(@() hybrid_radial_points_rev1(1, tc.Pt, 0, -1, 10, 1), "MATLAB:validators:mustBeNonnegative");
        end
    end
end
