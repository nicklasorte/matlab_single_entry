classdef test_sector_gain_rev1 < matlab.unittest.TestCase
    %TEST_SECTOR_GAIN_REV1 The swept beam's gain, against values worked by hand and a brute-force sweep.
    %   DRAFT//PRE-DECISIONAL.

    properties (Constant)
        Off = [0; 5; 10; 40; 180]
        G = [30; 10; -5; 5; -10]        % a null at 10 degrees, then a side lobe at 40
    end
    methods (TestClassSetup)
        function paths(tc)
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(fileparts(fileparts(mfilename("fullpath"))), "src")));
        end
    end
    methods
        function g = at(tc, az, start, width)
            g = sector_gain_rev1(1, az, start, width, tc.Off, tc.G);
        end
    end
    methods (Test)
        function across_north(tc)
            % 300 through 15 (75 wide). Edges, inside, and 5 degrees past each edge
            tc.verifyEqual(tc.at([300 0 15 340; 295 20 292.5 22.5], 300, 75), [30 30 30 30; 10 10 5 5], AbsTol=1e-9);
            % 7.5 past: the pattern is 2.5 dBi there, but the lobe past it is 5 dBi
        end
        function null_is_filled_by_the_lobe_past_it(tc)
            % 10 degrees out the beam at the edge has a null (-5), and a beam
            % 30 degrees farther in puts its 5 dBi lobe there
            tc.verifyEqual(tc.at([25 55 125], 300, 75), [5 5 5 - 15*70/140], AbsTol=1e-9);
        end
        function far_side_is_symmetric(tc)
            % The middle of the outside is 157.5 + 7.5: 142.5 degrees from both edges
            g = tc.at([157.5 157.4 157.6], 300, 75);
            tc.verifyEqual(g(1), 5 - 15*102.5/140, AbsTol=1e-9);
            tc.verifyEqual(g(2), g(3), AbsTol=1e-9);
        end
        function fractional_edge(tc)
            tc.verifyEqual(tc.at([10.5 12.5 7.5 13.5], 10.5, 2), [30 30 18 26], AbsTol=1e-9);
        end
        function fixed_beam_is_the_pattern(tc)
            tc.verifyEqual(tc.at([350 355 0 20 170], 350, 0), [30 10 -5 1 -10] + [0 0 0 2/3 0], AbsTol=1e-9);
        end
        function full_sweep_is_flat(tc)
            tc.verifyEqual(tc.at(0:0.5:360, 123.4, 360), repmat(30, 1, 721));
        end
        function same_as_a_brute_force_sweep(tc)
            % Point the beam at each 0.25 degree of the sector and keep the
            % largest gain. Every angle of the pattern falls on a 0.25 degree
            % step, so the two are equal
            az = 0:0.25:359.75;
            for c = [300 10.5 200 0 90; 75 2 180 0 359]
                aim = c(1) + (0:0.25:c(2)).';
                x = abs(mod(az - aim + 180, 360) - 180);
                brute = max(reshape(interp1(tc.Off, tc.G, x(:)), size(x)), [], 1);
                tc.verifyEqual(tc.at(az, c(1), c(2)), brute, AbsTol=1e-9);
            end
        end
        function bad_inputs_stop(tc)
            id = "single_entry:SectorGain";
            tc.verifyError(@() tc.at(0, 360, 10), id);
            tc.verifyError(@() tc.at(0, -1, 10), id);
            tc.verifyError(@() tc.at(0, 0, 361), id);
            tc.verifyError(@() sector_gain_rev1(1, 0, 0, 10, [0; 90], [1; 0]), id);
            tc.verifyError(@() sector_gain_rev1(1, 0, 0, 10, [1; 180], [1; 0]), id);
            tc.verifyError(@() sector_gain_rev1(1, 0, 0, 10, [0; 5; 180], [1; 2; 0]), id);
            tc.verifyError(@() sector_gain_rev1(1, 0, 0, 10, [0; 90; 90; 180], [1; 0; 0; 0]), id);
        end
    end
end
