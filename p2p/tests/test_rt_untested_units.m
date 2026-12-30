classdef test_rt_untested_units < matlab.unittest.TestCase
    %TEST_RT_UNTESTED_UNITS Red team failing tests, matlab_single_entry p2p @ 6de06fd.
    %   Synthetic inputs only (made-up sites). Needs p2p/setup_p2p_rev1 on
    %   the path. Each test fails on 6de06fd because of the finding it names.
    %   DRAFT//PRE-DECISIONAL.

    properties
        Tmp
    end

    methods (TestClassSetup)
        function setup_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(pwd));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(tc.Tmp));
            tc.addTeardown(@() close("all"));
        end
    end

    methods (Test)
        function rt01_square_pattern_back_lobe(tc)
            % RT-04. 3.0 m dish, 45 dBi, 7125 MHz: lambda = 0.042077 m,
            % D/lambda = 71.3 < 100, so the Annex 3 back lobe (phi >= 48 deg)
            % is 10 - 10*log10(71.3) = -8.53 dBi. With tf_square = 1,
            % boresight 10 deg and elevation 5 deg, the azimuth 190 deg is
            % 180 deg off boresight; whatever the square rule is, the
            % off-axis angle is at least 48 deg there, so the gain must be
            % -8.53 dBi. 6de06fd returns G(5 deg) = 15.99 dBi at every
            % azimuth, because it compares the azimuth with the elevation
            % (|gs_azimuth - gs_elevation| = 5 deg).
            phi = (0:0.1:180).';
            pat = [phi, antenna_ap8_annex3_rev1(phi, 45, 7125, d_m=3.0)];
            g = part0_appendix8_azi_gain_rev2(1, pat, 10, 5, 1);
            back = 10 - 10*log10(3.0/(299792458/7125e6));
            tc.verifyEqual(g(191), back, "gain 180 deg off boresight", AbsTol=0.01);
            tc.verifyEqual(g(101), back, "gain 90 deg off boresight", AbsTol=0.01);
            % The square rule (Nick, 2026-12-21): off-axis angle =
            % max(azimuth offset, elevation). Azimuth 12: max(2, 5) = 5 deg;
            % azimuth 20: max(10, 5) = 10 deg; the gain is the pattern row
            % nearest that angle.
            tc.verifyEqual(g(13), pat(abs(pat(:, 1) - 5) < 1e-9, 2), AbsTol=1e-12);
            tc.verifyEqual(g(21), pat(abs(pat(:, 1) - 10) < 1e-9, 2), AbsTol=1e-12);
        end

        function rt02_base_buffer_cache_follows_points(tc)
            % RT-02. Same label and the same 30 km reach, receive points moved
            % 1 deg east and 1 deg north. The buffer is a 30 km ring around
            % the points, so its mean longitude must move about 1 deg too.
            % 6de06fd returns the cached buffer of the first call.
            arp = [(0:1:360).', zeros(361, 1), 30*ones(361, 1)];
            b1 = base_buffer_azi_multi_rev5(1, arp, 'SYN', [38.5 -98.5 20; 38.55 -98.45 20]);
            b2 = base_buffer_azi_multi_rev5(1, arp, 'SYN', [39.5 -97.5 20; 39.55 -97.45 20]);
            tc.verifyEqual(mean(b2(:, 2)) - mean(b1(:, 2)), 1, AbsTol=0.05);
        end

        function rt03_base_buffer_antimeridian(tc)
            % RT-05. Two receive points at 179.95 E and 179.98 E (made up,
            % 51.9 N), 30 km reach on every azimuth. Every buffer vertex is
            % within 30 km of a receive point (about 35 km from the first),
            % and the polygon area is about pi*30^2 km^2 = 0.4 deg^2 here.
            % 6de06fd builds the convex hull in raw longitude, so the hull
            % spans -180 to 180 deg (about 212 deg^2).
            arp = [(0:1:360).', zeros(361, 1), 30*ones(361, 1)];
            pts = [51.9 179.95 20; 51.95 179.98 20];
            b = base_buffer_azi_multi_rev5(1, arp, 'AM', pts);
            pg = polyshape(b(:, 2), b(:, 1), Simplify=false);
            tc.verifyLessThan(area(pg), 1, "buffer area in deg^2");
        end

        function rt06_curvspace_multipart(tc)
            % RT-07 (latent). A two-part polyline with a NaN separator, as
            % polyshape.Vertices gives for two regions. Every output point
            % must lie on one of the two parts (or the function must error).
            % 6de06fd returns (2.5, 3.5), on a made-up segment across the gap.
            p = [0 0; 0 1; NaN NaN; 5 5; 5 6];
            q = curvspace_app_rev2(1, p, 5);
            on_a = q(:, 1) == 0 & q(:, 2) >= 0 & q(:, 2) <= 1;
            on_b = q(:, 1) == 5 & q(:, 2) >= 5 & q(:, 2) <= 6;
            tc.verifyTrue(all(on_a | on_b), "points off the polyline: " + mat2str(q(~(on_a | on_b), :)));
        end

        function rt07_part0_seed_not_clock_sum(tc)
            % RT-06. Part 0 rev13 seeds the global stream with
            % sum(100*clock). 12:01:30.25 and 12:02:29.25 on the same day
            % both sum to 210225, so two servers started then walk the
            % locations in the same order. Expected: different seeds for
            % different start times (or no clock seed at all).
            src = fileread(which("part0_sim_points_rev15"));
            uses_clock_sum = contains(src, "reset(RandStream.getGlobalStream,sum(100*clock))");
            tc.verifyTrue(contains(src, "randperm(process_rand_stream_rev1(), n)"), "a stream of its own for each process");
            s1 = sum(100*[2026 12 21 12 1 30.25]);
            s2 = sum(100*[2026 12 21 12 2 29.25]);
            tc.verifyFalse(uses_clock_sum && s1 == s2, "part 0 seeds from sum(100*clock), which repeats across start times");
        end
    end
end
