classdef test_hybrid_radial_azimuths_rev1 < matlab.unittest.TestCase
    %TEST_HYBRID_RADIAL_AZIMUTHS_REV1 Tests for hybrid_radial_azimuths_rev1.
    properties (TestParameter)
        anchor = struct('zero', 0, 'small', 0.04, 'mid', 179.9, 'half', 180, 'near360', 359.96, ...
            'full', 360, 'negative', -5, 'over720', 725)
    end
    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end
    methods (Test)
        function anchor_is_a_radial(tc, anchor)
            az = hybrid_radial_azimuths_rev1(anchor, 1);
            tc.verifyNumElements(az, 360);
            tc.verifyTrue(any(abs(az - mod(anchor, 360)) < 1e-9 | abs(az - mod(anchor, 360) + 360) < 1e-9 ...
                | abs(az - mod(anchor, 360) - 360) < 1e-9));
            tc.verifyTrue(all(az >= 0 & az < 360));
            tc.verifyTrue(issorted(az));
        end
        function evenly_spaced(tc)
            az = hybrid_radial_azimuths_rev1(42.5, 5);
            tc.verifyNumElements(az, 72);
            gaps = diff([az, az(1) + 360]);
            tc.verifyEqual(gaps, repmat(5, 1, 72), AbsTol=1e-9);
        end
        function step_must_divide_360(tc)
            tc.verifyError(@() hybrid_radial_azimuths_rev1(0, 7), "single_entry:HybridGrid");
        end
        function fine_sector(tc)
            az = hybrid_radial_azimuths_rev1(42.5, 1, 1, 0.1);
            % 360 radials plus 21 fine ones, of which 3 (41.5, 42.5, 43.5) are radials already
            tc.verifyNumElements(az, 360 + 21 - 3);
            tc.verifyTrue(all(ismembertol(42.5 + (-1:0.1:1), az, 1e-9, DataScale=1)));
        end
        function fine_sector_across_zero(tc)
            az = hybrid_radial_azimuths_rev1(0.2, 1, 0.5, 0.1);
            tc.verifyTrue(all(ismembertol(mod(0.2 + (-0.5:0.1:0.5), 360), az, 1e-9, DataScale=1)));
            tc.verifyTrue(all(az >= 0 & az < 360));
        end
        function anchor_just_below_zero(tc)
            % mod(-1e-15, 360) rounds to 360 in double; it must come back as 0
            az = hybrid_radial_azimuths_rev1(-1e-15, 90);
            tc.verifyEqual(az, [0 90 180 270], AbsTol=1e-12);
        end
    end
end
