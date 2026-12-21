classdef test_rt_fixes_rev1 < matlab.unittest.TestCase
    %TEST_RT_FIXES_REV1 More checks for the fixes to the 2026-12-21 red team review.
    %   The review's own failing tests are test_rt_untested_units,
    %   test_rt_pinned_commit, and test_rt_part0_rev13_paths. These cover the
    %   parts of the fixes those tests don't: one shared dependency reader
    %   (RT-03), a short HEAD file (RT-08), a square-grid cache that follows
    %   its buffer (RT-02), and grid points across the antimeridian for both
    %   layouts (RT-05). Synthetic inputs only.
    %   Run with: runtests('test_rt_fixes_rev1')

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
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(tc.Tmp));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture("MATLAB:polyshape:repairedBySimplify"));
            tc.addTeardown(@() close("all"));
        end
    end

    methods (Test)
        function dependency_reader_reads_every_row(tc)
            % RT-03: refs that look like numbers (4417e12, 0812345) stay text,
            % and no row is skipped
            f = fullfile(tc.Tmp, "deps.csv");
            writelines(["name,url,ref,paths,purpose"
                "a,https://example.invalid/a.git,1f43413,src,""x, with a comma"""
                "b,https://example.invalid/b.git,4417e12,data,x"
                "c,https://example.invalid/c.git,  0812345  ,src,x"], f);
            d = p2p_read_dependencies_rev1(f);
            tc.verifyEqual(d.name, ["a"; "b"; "c"]);
            tc.verifyEqual(d.ref, ["1f43413"; "4417e12"; "0812345"]);
            tc.verifyEqual(d.purpose(1), "x, with a comma");
            % setup_p2p_rev1 and p2p_pinned_commit_rev1 both read through it
            for fn = ["setup_p2p_rev1", "p2p_pinned_commit_rev1"]
                code = regexprep(fileread(which(fn)), "%[^\n]*", "");
                tc.verifyTrue(contains(code, "p2p_read_dependencies_rev1("), fn);
                tc.verifyFalse(contains(code, "detectImportOptions"), fn);
            end
        end

        function short_head_is_a_dependency_error(tc)
            % RT-08: a HEAD file shorter than a 7-character commit
            r = fullfile(tc.Tmp, "repo");
            mkdir(fullfile(r, "p2p", "src")); mkdir(fullfile(r, "p2p", "config")); mkdir(fullfile(r, ".git"));
            copyfile(which("p2p_pinned_commit_rev1"), fullfile(r, "p2p", "src"));
            writelines("abc", fullfile(r, ".git", "HEAD"));
            here = cd(fullfile(r, "p2p", "src"));
            back = onCleanup(@() cd(here));
            tc.verifyError(@() p2p_pinned_commit_rev1("matlab_single_entry"), "p2p:Dependency");
        end

        function grid_cache_follows_the_buffer(tc)
            % RT-02: same label, radius, and spacing, buffer moved 1 deg east:
            % the square grid must move about 1 deg too (it came back from
            % the first call's cache before)
            arp = [(0:1:360).', zeros(361, 1), 30*ones(361, 1)];
            b1 = base_buffer_azi_multi_rev5(1, arp, 'GRD', [38.5 -98.5 20; 38.55 -98.45 20]);
            b2 = base_buffer_azi_multi_rev5(1, arp, 'GRD', [38.5 -97.5 20; 38.55 -97.45 20]);
            g1 = wrapper_grid_points_rev3_outside_USA(1, 'GRD', 30, 10, b1, [], 20);
            g2 = wrapper_grid_points_rev3_outside_USA(1, 'GRD', 30, 10, b2, [], 20);
            tc.verifyEqual(mean(g2(:, 2)) - mean(g1(:, 2)), 1, AbsTol=0.1);
        end

        function antimeridian_grid_two_points(tc)
            % RT-05: two receive points at 179.95 E and 179.98 E (made up),
            % 30 km reach: every grid point is within 30 km plus one grid
            % step (10 km) of a receive point, and longitudes stay in -180..180
            pts = [51.9 179.95 20; 51.95 179.98 20];
            [g, layout] = tc.grid(pts, 90);
            tc.verifyEqual(layout, "square");
            tc.check_near(g, pts, 40);
        end

        function antimeridian_grid_one_point(tc)
            % RT-05, the radial layout: one receive point at 179.99 E
            pts = [51.9 179.99 20];
            [g, layout] = tc.grid(pts, 90);
            tc.verifyEqual(layout, "radial");
            tc.check_near(g, pts, 40);
        end
    end

    methods
        function [g, layout] = grid(tc, pts, az) %#ok<INUSD>
            arp = [(0:1:360).', zeros(361, 1), 30*ones(361, 1)];
            b = base_buffer_azi_multi_rev5(1, arp, 'AM', pts);
            [g, layout] = part0_grid_points_rev2(1, 'AM', arp, pts, 10, b, pts(:, 1:2), 20, az);
        end

        function check_near(tc, g, pts, km)
            tc.verifyNotEmpty(g);
            tc.verifyTrue(all(g(:, 2) >= -180 & g(:, 2) <= 180), "longitude outside -180..180");
            d = zeros(size(g, 1), size(pts, 1));
            for k = 1:size(pts, 1)
                d(:, k) = distance(pts(k, 1), pts(k, 2), g(:, 1), g(:, 2), wgs84Ellipsoid("km"));
            end
            tc.verifyLessThanOrEqual(max(min(d, [], 2)), km, "a grid point is too far from every receive point");
        end
    end
end
