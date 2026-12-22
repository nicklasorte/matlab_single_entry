classdef test_part0_appendix8_pattern_rev1 < matlab.unittest.TestCase
    %TEST_PART0_APPENDIX8_PATTERN_REV1 Part 0's Appendix 8 path uses matlab_antenna_patterns.
    %   Part 0 rev13 gets the RR Appendix 8, Annex 3 pattern from
    %   antenna_ap8_annex3_rev1 (matlab_antenna_patterns 1f43413), which picks
    %   the equations by D/lambda as the Annex does, through
    %   part0_appendix8_pattern_rev1 (Nick, 2026-12-21). The pipeline's own
    %   copy (itu_antenna_appendix8_annex3_rev2) picked them by gain >= 48 dBi.
    %   Synthetic dishes only. Run with: runtests('test_part0_appendix8_pattern_rev1')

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

    methods (Test)
        function same_as_library(tc)
            % [phi gain], gain equal to the library for every angle and dish
            phi = (0:0.1:180).';
            cases = [7125 1.8 40.8; 7125 4.6 45; 7400 3.0 48; 6000 3.7 45.5; 7125 0.6 31];
            for c = cases.'
                got = part0_appendix8_pattern_rev1(c(1), c(2), c(3), phi);
                tc.verifySize(got, [numel(phi), 2]);
                tc.verifyEqual(got(:, 1), phi);
                tc.verifyEqual(got(:, 2), antenna_ap8_annex3_rev1(phi, c(3), c(1), d_m=c(2)), AbsTol=1e-12);
            end
        end

        function big_dish_under_48_dbi(tc)
            % D/lambda = 4.6*7125/299.792458 = 109.3 >= 100, G 45 dBi: the
            % first set of equations. Boresight 45 dBi, 90 deg -10 dBi.
            % The old copy stopped with p2p:Appendix8 here.
            g = part0_appendix8_pattern_rev1(7125, 4.6, 45, [0; 90]);
            tc.verifyEqual(g(:, 2), [45; -10], AbsTol=1e-12);
        end

        function small_dish_at_48_dbi(tc)
            % D/lambda = 3.0*7400/299.792458 = 74.05 < 100: the second set.
            % Back lobe 10 - 10 log10(74.05) = -8.70 dBi (the old copy gave -10).
            g = part0_appendix8_pattern_rev1(7400, 3.0, 48, 120);
            tc.verifyEqual(g(2), 10 - 10*log10(3.0*7400/299.792458), AbsTol=1e-12);
            tc.verifyEqual(g(2), -8.70, AbsTol=0.005);
        end

        function row_angles_come_back_as_a_column(tc)
            g = part0_appendix8_pattern_rev1(7125, 1.8, 40.8, 0:1:180);
            tc.verifySize(g, [181, 2]);
        end

        function part0_calls_the_library_path(tc)
            % Part 0 rev13's Appendix 8 branch calls the new helper, not the old copy
            src = fileread(which("part0_grid_pts_azi_pathloss_folders_rev13_custant"));
            code = regexprep(src, "%[^\n]*", "");          % drop comments
            tc.verifyTrue(contains(code, "part0_appendix8_pattern_rev1("));
            tc.verifyFalse(contains(code, "itu_antenna_appendix8_annex3_rev2("));
        end

        function library_pinned_with_f699(tc)
            % The pin moved from 1f43413 (D/lambda-based Appendix 8) to 2b94513,
            % which builds on it and adds F.699-9 and the suppression caps
            % (PLAN_antenna_backlobe.md, 2026-12-22)
            root = fileparts(fileparts(mfilename("fullpath")));
            txt = readlines(fullfile(root, "config", "dependencies_p2p_rev1.csv"));
            row = txt(startsWith(txt, "matlab_antenna_patterns,"));
            tc.verifyNumElements(row, 1);
            f = split(row, ",");
            tc.verifyEqual(f(3), "2b94513");
            tc.verifyNotEmpty(which("antenna_f699_rev1"));
            tc.verifyNotEmpty(which("antenna_ap8_annex3_rev1"));
        end
    end
end
