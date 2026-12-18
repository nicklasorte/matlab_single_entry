classdef test_hybrid_merge_points_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_MERGE_POINTS_REV1 Tests for hybrid_merge_points_rev1.
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end
    methods (Test)
        function square_kept_in_order(tc)
            sq = [1 1; 2 2; 1 1];                       % a repeat inside the square grid stays
            [g, isr] = hybrid_merge_points_rev1(sq, [5 5], 25, 1e-5);
            tc.verifyEqual(g(1:3, 1:2), sq);
            tc.verifyEqual(isr, [false; false; false; true]);
            tc.verifyEqual(g(:, 3), repmat(25, 4, 1));
        end
        function radial_repeat_of_square_dropped(tc)
            [g, isr] = hybrid_merge_points_rev1([1 1; 2 2], [1 + 5e-6, 1 - 5e-6; 3 3], 25, 1e-5);
            tc.verifyEqual(g(:, 1:2), [1 1; 2 2; 3 3]);
            tc.verifyEqual(isr, [false; false; true]);
        end
        function radial_repeat_keeps_first(tc)
            [g, ~] = hybrid_merge_points_rev1(zeros(0, 2), [3 3; 4 4; 3 + 2e-6, 3; 5 5], 25, 1e-5);
            tc.verifyEqual(g(:, 1:2), [3 3; 4 4; 5 5]);
        end
        function chain_leaves_no_near_pair(tc)
            % 1.0000075, 1, 1.000015: in input order the first is kept, the
            % second is 7.5e-6 from it (dropped), the third 7.5e-6 (dropped)
            [g, ~] = hybrid_merge_points_rev1(zeros(0, 2), [1 + 0.75e-5, 1; 1 1; 1 + 1.5e-5, 1], 25, 1e-5);
            tc.verifyEqual(g(:, 1:2), [1 + 0.75e-5, 1]);
        end
        function tolerance_is_degrees(tc)
            [g, ~] = hybrid_merge_points_rev1([1 1], [1 + 2e-5, 1], 25, 1e-5);
            tc.verifySize(g, [2 3], "2e-5 degrees apart is not a repeat at 1e-5");
        end
        function empty_inputs(tc)
            [g, isr] = hybrid_merge_points_rev1([1 1], zeros(0, 2), 25, 1e-5);
            tc.verifyEqual(g, [1 1 25]); tc.verifyEqual(isr, false);
            [g, isr] = hybrid_merge_points_rev1(zeros(0, 2), [2 2], 25, 1e-5);
            tc.verifyEqual(g, [2 2 25]); tc.verifyEqual(isr, true);
        end
        function overlap_drops_near_radials(tc)
            % Square lattice 5 km apart; radial points 0.9, 1.6 and 2.4 km from a square point
            ell = wgs84Ellipsoid("km");
            [la, lo] = ndgrid(38 + (0:4)*5/111.0, -98 + (0:4)*5/87.4);
            sq = [la(:), lo(:)];
            [rl, ro] = reckon(sq(13, 1), sq(13, 2), [0.9; 1.6; 2.4], 30, ell);
            [g, isr] = hybrid_merge_points_rev1(sq, [rl, ro], 25, 1e-5, 1.25);
            tc.verifyEqual(g(isr, 1:2), [rl(2:3), ro(2:3)], "AbsTol", 1e-12, "only the 0.9 km point dropped");
            [g, ~] = hybrid_merge_points_rev1(sq, [rl, ro], 25, 1e-5);
            tc.verifySize(g, [28 3], "overlap off by default");
        end
        function overlap_spares_protected(tc)
            ell = wgs84Ellipsoid("km");
            [la, lo] = ndgrid(38 + (0:2)*5/111.0, -98 + (0:2)*5/87.4);
            sq = [la(:), lo(:)];
            [rl, ro] = reckon(sq(5, 1), sq(5, 2), [0.5; 0.5], [0; 180], ell);
            [~, isr] = hybrid_merge_points_rev1(sq, [rl, ro], 25, 1e-5, 1.25, [true; false]);
            tc.verifyEqual(nnz(isr), 1, "the boresight-sector point stays");
        end
        function overlap_with_few_square_points(tc)
            ell = wgs84Ellipsoid("km");
            [rl, ro] = reckon(38, -98, [1; 2], 0, ell);
            [~, isr] = hybrid_merge_points_rev1([38 -98], [rl, ro], 25, 1e-5, 1.5);
            tc.verifyEqual(nnz(isr), 1);
            [~, isr] = hybrid_merge_points_rev1([38 -98; 38 -97.9], [rl, ro], 25, 1e-5, 1.5);
            tc.verifyEqual(nnz(isr), 1, "collinear square points");
        end
        function protect_size_checked(tc)
            tc.verifyError(@() hybrid_merge_points_rev1([1 1], [2 2; 3 3], 25, 1e-5, 1, true), "single_entry:HybridGrid");
        end
    end
end
