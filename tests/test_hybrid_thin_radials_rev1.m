classdef test_hybrid_thin_radials_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_THIN_RADIALS_REV1 Tests for hybrid_thin_radials_rev1.
    %   Grid 5 km, radials every 1 degree: all radials kept past
    %   5/(pi/180) = 286.5 km, every m-th radial closer in.
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end
    methods (Static)
        function [az, d] = all_points(anchor)
            [k, d] = ndgrid(0:359, 5:5:450);
            az = mod(anchor + k(:), 360);
            d = d(:);
        end
    end
    methods (Test)
        function anchor_radial_always_kept(tc)
            [az, d] = tc.all_points(42.5);
            keep = hybrid_thin_radials_rev1(az, d, 42.5, 1, 5, 0);
            tc.verifyTrue(all(keep(abs(az - 42.5) < 1e-9)));
        end
        function all_kept_far_out(tc)
            [az, d] = tc.all_points(10);
            keep = hybrid_thin_radials_rev1(az, d, 10, 1, 5, 0);
            tc.verifyTrue(all(keep(d >= 290)));
            tc.verifyLessThan(nnz(keep(d == 5)), 10, "only a few radials at 5 km");
        end
        function every_mth_radial(tc)
            % At 100 km the need is ceil(5/(100*pi/180)) = 3; the chain of 360
            % (1 2 4 8 24 72 360) gives m = 4: radials 0, 4, 8, ...
            az = mod(10 + (0:359).', 360);
            keep = hybrid_thin_radials_rev1(az, repmat(100, 360, 1), 10, 1, 5, 0);
            tc.verifyEqual(find(keep).' - 1, 0:4:356);
        end
        function step_not_one_degree(tc)
            % 2 degree step: 180 radials, chain 1 2 4 12 36 180; at 100 km the
            % need is ceil(5/(100*2*pi/180)) = 2: every 2nd radial (4 degrees)
            az = mod(10 + (0:2:358).', 360);
            keep = hybrid_thin_radials_rev1(az, repmat(100, 180, 1), 10, 2, 5, 0);
            tc.verifyEqual(az(keep).', mod(10 + (0:4:356), 360));
        end
        function arc_spacing_at_least_grid(tc)
            [az, d] = tc.all_points(0);
            keep = hybrid_thin_radials_rev1(az, d, 0, 1, 5, 0);
            for r = [5 20 50 100 200]
                kept = sort(az(keep & d == r));
                gap = diff([kept; kept(1) + 360]);           % includes the wrap
                tc.verifyGreaterThanOrEqual(min(gap) * pi/180 * r, 5 - 1e-9, sprintf("arc between kept radials at %g km", r));
                tc.verifyEqual(max(gap), min(gap), sprintf("even spacing at %g km", r));
            end
        end
        function nested(tc)
            % A radial kept at one distance is kept at every larger distance.
            [az, d] = tc.all_points(0);
            keep = reshape(hybrid_thin_radials_rev1(az, d, 0, 1, 5, 0), 360, []);
            tc.verifyTrue(all(diff(keep, 1, 2) >= 0, "all"));
        end
        function sector_kept(tc)
            [az, d] = tc.all_points(42.5);
            keep = hybrid_thin_radials_rev1(az, d, 42.5, 1, 5, 3);
            off = abs(mod(az - 42.5 + 180, 360) - 180);
            tc.verifyTrue(all(keep(off <= 3 + 1e-9)));
            tc.verifyFalse(all(keep(off > 3 & d < 100)));
        end
        function off_step_radials_only_in_sector(tc)
            az = [42.6; 42.6; 50.3];
            keep = hybrid_thin_radials_rev1(az, [5; 400; 400], 42.5, 1, 5, 3);
            tc.verifyEqual(keep, [true; true; false]);
        end
        function size_mismatch(tc)
            tc.verifyError(@() hybrid_thin_radials_rev1([1 2], 5, 0, 1, 5, 0), "single_entry:HybridGrid");
        end
    end
end
