classdef test_reach_bound_rev1 < matlab.unittest.TestCase
    %TEST_REACH_BOUND_REV1 Simulation limit for part 0 (PLAN_sim_size.md, tests 1-4 and 8).
    %   Synthetic tables and sites only. Run with: runtests('test_reach_bound_rev1')

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
        end
    end

    methods (Static)
        function s = inputs()
            % Synthetic run inputs: 7125 MHz, 50 percent, 25 m base stations
            s = struct(FreqMHz=7125, Tpol=1, reliability=50, confidence=50, tx_height_m=25, ...
                max_itm_dist_km=500, bound_margin_db=20, bound_height_factor=2);
        end
        function pp = site()
            pp = [38.5, -98.5, 30];   % synthetic Kansas point, 30 m receive antenna
        end
    end

    methods (Test)
        function lookup_adds_margin(tc)
            % Test 1. Table: 1..5 km, 100..140 dB in 10 dB steps.
            % Requirements 95, 105, 118 dB + 20 dB = 115, 125, 138 dB.
            % First loss >= 115 is 120 dB (3 km); >= 125 is 130 dB (4 km); >= 138 is 140 dB (5 km).
            d = (1:5).'; loss = [100; 110; 120; 130; 140];
            b = reach_bound_lookup_rev1(d, loss, [95; 105; 118], 20);
            tc.verifyEqual(b, [3; 4; 5]);
        end

        function lookup_margin_zero_and_monotone(tc)
            % Test 3. Margin 0: first loss >= 95, 105, 118 is 100 (1 km), 110 (2 km), 120 (3 km).
            d = (1:5).'; loss = [100; 110; 120; 130; 140]; req = [95; 105; 118];
            tc.verifyEqual(reach_bound_lookup_rev1(d, loss, req, 0), [1; 2; 3]);
            prev = zeros(3, 1);
            for m = 0:5:20                        % a larger margin never gives a shorter bound
                b = reach_bound_lookup_rev1(d, loss, req, m);
                tc.verifyGreaterThanOrEqual(b, prev);
                prev = b;
            end
        end

        function lookup_first_crossing_on_a_dip(tc)
            % Loss 100, 120, 115, 130, 140 dB: the first loss >= 118 dB is 120 dB at 2 km,
            % even though 115 dB at 3 km is below 118 dB.
            d = (1:5).'; loss = [100; 120; 115; 130; 140];
            tc.verifyEqual(reach_bound_lookup_rev1(d, loss, 118, 0), 2);
        end

        function lookup_never_reached_errors(tc)
            % Test 4. 121 + 20 = 141 dB is above the table's 140 dB maximum.
            d = (1:5).'; loss = [100; 110; 120; 130; 140];
            tc.verifyError(@() reach_bound_lookup_rev1(d, loss, 121, 20), "p2p:ReachBound");
        end

        function heights_are_doubled(tc)
            % Test 2. The bound uses 2 x tx_height_m and 2 x the receive height,
            % and factor 1 uses the actual heights; each equals the lookup on
            % itm_area_rev1 with the same settings, worked out here.
            s = tc.inputs(); pp = tc.site(); req = [0 180; 90 200];
            [b2, info2] = reach_bound_rev1(1, req, pp, s, 100);
            s1 = s; s1.bound_height_factor = 1;
            [b1, info1] = reach_bound_rev1(1, req, pp, s1, 100);
            tc.verifyEqual(info2.heights_m, [50 60]);      % 2 x 25 m, 2 x 30 m
            tc.verifyEqual(info1.heights_m, [25 30]);
            for k = 1:2
                info = {info1, info2}; b = {b1, b2}; i = info{k};
                L = itm_area_rev1(i.heights_m(1), i.heights_m(2), i.dist_km, 0, 7125, 50, ...
                    confidence=50, location=50, climate=i.climate, N_0=i.N_0, polarization=1, ...
                    epsilon=25, sigma=0.02, mdvar=13, tx_siting=1, rx_siting=1, validity="off");
                tc.verifyEqual(b{k}, reach_bound_lookup_rev1(i.dist_km, L, req(:, 2), 20), AbsTol=1e-12);
            end
            tc.verifyGreaterThan(b2, b1);                  % taller antennas reach farther
            % A taller receive antenna in the row gives a longer bound
            pp_tall = pp; pp_tall(3) = 60;
            tc.verifyGreaterThan(reach_bound_rev1(1, req, pp_tall, s, 100), b2);
        end

        function uses_lowest_percentage_and_highest_n0(tc)
            % Reliability [10 50 90] and confidence 50: every percentage is 10.
            s = tc.inputs(); s.reliability = [10 50 90];
            [~, info] = reach_bound_rev1(1, [0 180], tc.site(), s, 100);
            tc.verifyEqual(info.percentage, 10);
            n0_site = itm_surface_refractivity_rev1(38.5, -98.5);
            tc.verifyGreaterThanOrEqual(info.N_0, n0_site);
            tc.verifyEqual(info.climate, itm_radio_climate_rev1(38.5, -98.5));
        end

        function never_reached_errors_end_to_end(tc)
            % Test 4 through reach_bound_rev1: 400 dB isn't reached within 500 km.
            tc.verifyError(@() reach_bound_rev1(1, [0 400], tc.site(), tc.inputs(), 100), "p2p:ReachBound");
        end

        function ridge_record(tc)
            % Test 8, a record of the known gap, not a pass or fail of the method.
            % Point-to-point ITM: base station 25 m on a 300 m ridge, 100 km of flat
            % ground at 0 m to a 30 m receive antenna. The limit for a requirement
            % equal to that loss is logged next to 100 km.
            np = 1000; xi_m = 100e3/np;
            z = zeros(1, np + 1); z(1:21) = 300;             % first 2 km at 300 m
            pfl = [np, xi_m, z];
            L = itm_p2p_rev1(25, 30, pfl, 7125, 50, confidence=50);
            b = reach_bound_rev1(1, [0 L], tc.site(), tc.inputs(), 100);
            tc.log(matlab.unittest.Verbosity.Terse, sprintf("Ridge record: p2p loss %.1f dB at 100 km; limit for that requirement %.1f km", L, b));
            tc.verifyTrue(isfinite(L) && isfinite(b));
        end
    end
end
