classdef test_sanity_distances_rev1 < matlab.unittest.TestCase
    %TEST_SANITY_DISTANCES_REV1 Reference link-budget numbers for the grid zones.
    %   Fixed values that any change to the area-mode table, the antenna
    %   pattern, or the threshold must still reproduce (README.md, "Sanity
    %   checks"). Generic case, no link data: base station 25 m, receiver
    %   30 m (the area table's rev109 height), 7125 MHz, 50 percent time and
    %   confidence, and an ITU-R F.1245 receive antenna of 40.8 dBi and
    %   1.8 m that needs 211 dB of path loss on boresight (co-channel,
    %   FDR 0 dB, 62.5 dBm EIRP, 30 MHz, 293 K, I/N -10 dB, 2 dB xpol).
    %   Run with: runtests('test_sanity_distances_rev1')

    properties (Constant)
        % Required path loss (dB) -> first area-mode distance (km) at or above it
        Levels = [159 165 170 176 183 189 193 205 211]
        LevelKm = [45.4 48.7 51.5 54.8 58.8 62.2 64.5 82.9 144.9]
        % Angle off boresight (deg) -> F.1245 gain below boresight (dB),
        % required path loss (dB), and area-mode distance (km)
        OffDeg = [0 1 2 3 5 10 20 30 48 90 180]
        RelGainDb = [0 -4.58 -17.48 -21.88 -27.43 -34.96 -42.48 -46.88 -51.96 -51.96 -51.96]
        ReqPlDb = [211 206.42 193.52 189.12 183.57 176.04 168.52 164.12 159.04 159.04 159.04]
        ReqKm = [144.9 97 64.8 62.3 59.2 54.9 50.6 48.2 45.4 45.4 45.4]
    end

    properties
        Table
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.Table = itm_area_dist_array_rev1(1, 50, 25, 30, 500, 7125);
        end
    end

    methods
        function km = reach(tc, loss_db)
            % Part 0's lookup: the first table distance whose loss reaches loss_db
            d = tc.Table;
            km = arrayfun(@(x) d(find(d(:, 2) >= x, 1), 1), loss_db);
        end
    end

    methods (Test)
        function boresight_threshold(tc)
            % -138.7 + 10log10(30) + 10log10(293) - 10 + 2 + 0 - 40.8 = -148.06 dBm
            thr = -138.7 + 10*log10(30) + 10*log10(293) - 10 + 2 + 0 - 40.8;
            tc.verifyEqual(thr, -148.06, AbsTol=0.005);
            tc.verifyEqual(ceil(62.5 - thr), 211);
        end

        function area_mode_distances(tc)
            % One table step (0.1 km) of tolerance
            tc.verifyEqual(tc.reach(tc.Levels), tc.LevelKm, AbsTol=0.1 + 1e-9);
        end

        function side_lobe_required_path_loss(tc)
            g = antenna_f1245_rev1(tc.OffDeg, 40.8, 7125, d_m=1.8) - 40.8;
            tc.verifyEqual(g, tc.RelGainDb, AbsTol=0.005);
            tc.verifyEqual(211 + g, tc.ReqPlDb, AbsTol=0.005);
            tc.verifyEqual(tc.reach(211 + g), tc.ReqKm, AbsTol=0.1 + 1e-9);
        end

        function front_to_back(tc)
            % F.1245 back lobe for D/lambda <= 100: -3 - 5log10(D/lambda) dBi
            dl = 1.8 * 7125 / 299.792458;
            tc.verifyEqual(antenna_f1245_rev1(180, 40.8, 7125, d_m=1.8), -3 - 5*log10(dl), AbsTol=1e-9);
            tc.verifyEqual(40.8 - (-3 - 5*log10(dl)), 51.96, AbsTol=0.005);
        end

        function seadlib_area_table_agrees(tc)
            tc.assumeTrue(ispc && isfile("C:\USGS\SEADLib.dll"), "SEADLib.dll is not in C:\USGS");
            s = itm_area_dist_array_sea_rev2(1, 50, 25, 30, 500, 7125);
            d = s;
            km = arrayfun(@(x) d(find(d(:, 2) >= x, 1), 1), tc.Levels);
            tc.verifyEqual(km, tc.LevelKm, AbsTol=0.1 + 1e-9);
        end
    end
end
