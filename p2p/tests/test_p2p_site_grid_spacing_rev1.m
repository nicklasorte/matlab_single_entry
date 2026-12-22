classdef test_p2p_site_grid_spacing_rev1 < matlab.unittest.TestCase
    %TEST_P2P_SITE_GRID_SPACING_REV1 Each site's grid spacing from its area-mode distance (PLAN_sim_size.md, 2026-12-22).
    %   spacing = min(grid_spacing, max(min_spacing_km, d_max_km / steps_per_distance)).
    %   Run with: runtests('test_p2p_site_grid_spacing_rev1')

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (Test)
        function by_hand(tc)
            % (1, 100): 100/15 = 6.67 > 1, so the run spacing, 1 km
            tc.verifyEqual(p2p_site_grid_spacing_rev1(1, 100), 1);
            % (1, 5.4): 5.4/15 = 0.36 km
            tc.verifyEqual(p2p_site_grid_spacing_rev1(1, 5.4), 0.36, AbsTol=1e-12);
            % (1, 3): 3/15 = 0.2, below the 0.25 km floor
            tc.verifyEqual(p2p_site_grid_spacing_rev1(1, 3), 0.25);
            % (1, 15): 15/15 = 1, the run spacing
            tc.verifyEqual(p2p_site_grid_spacing_rev1(1, 15), 1, AbsTol=1e-12);
            % (2.5, 30): 30/15 = 2 < 2.5
            tc.verifyEqual(p2p_site_grid_spacing_rev1(2.5, 30), 2, AbsTol=1e-12);
            % (0.1, 3): the floor never makes a site coarser than the run: 0.1
            tc.verifyEqual(p2p_site_grid_spacing_rev1(0.1, 3), 0.1);
        end

        function options(tc)
            % steps 10: 5.4/10 = 0.54; floor 0.5 on (1, 3): max(0.5, 0.2) = 0.5
            tc.verifyEqual(p2p_site_grid_spacing_rev1(1, 5.4, steps_per_distance=10), 0.54, AbsTol=1e-12);
            tc.verifyEqual(p2p_site_grid_spacing_rev1(1, 3, min_spacing_km=0.5), 0.5);
            % a floor at the run spacing keeps the run spacing (old behavior)
            tc.verifyEqual(p2p_site_grid_spacing_rev1(20, 40, min_spacing_km=20), 20);
        end

        function errors(tc)
            tc.verifyError(@() p2p_site_grid_spacing_rev1(0, 10), "p2p:SiteSpacing");
            tc.verifyError(@() p2p_site_grid_spacing_rev1(1, -1), "p2p:SiteSpacing");
            tc.verifyError(@() p2p_site_grid_spacing_rev1(1, NaN), "p2p:SiteSpacing");
            tc.verifyError(@() p2p_site_grid_spacing_rev1(1, 10, steps_per_distance=0), "p2p:SiteSpacing");
            tc.verifyError(@() p2p_site_grid_spacing_rev1(1, 10, min_spacing_km=0), "p2p:SiteSpacing");
        end
    end
end
