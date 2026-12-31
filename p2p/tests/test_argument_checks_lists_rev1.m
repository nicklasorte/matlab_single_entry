classdef test_argument_checks_lists_rev1 < matlab.unittest.TestCase
    %TEST_ARGUMENT_CHECKS_LISTS_REV1 Bad inputs of the shared helpers of parts 4 to 6 stop, and good ones pass.
    %   Every value is made up.

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "p2p", "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (Test)
        function members_in_a_zone(tc)
            % Areas 1 (tracts 11, 12) and 2 (tract 13), 100, 20, and 3 people. The zone holds tracts 12 and 13
            cells = [cell(2, 5), {[11 12]; 13}];
            geo = [11; 12; 13];
            pop = [100; 20; 3];
            tz = logical([0; 1; 1]);
            [tracts, people] = p4_members_in_zone_rev1(cells, geo, pop, sparse(tz));
            tc.verifyEqual(full([tracts, people]), [1 20; 1 3]);
            bad = @(varargin) tc.verifyError(@() p4_members_in_zone_rev1(varargin{:}), "p2p:Part4Inputs");
            bad(cells, geo, 100, tz);                       % one number used to count for every tract
            bad(cells, geo, pop.', tz);
            bad(cells, geo, pop, tz(1:2));
            bad(cells(:, 1:5), geo, pop, tz);
            tc.verifyError(@() p4_members_in_zone_rev1(cells, geo, [100; NaN; 3], tz), "MATLAB:validators:mustBeNonNan");
        end

        function link_table_band(tc)
            tc.verifyError(@() p4_link_table_rev1(table(), [7400 7125]), "p2p:Part4Inputs");
            tc.verifyError(@() p4_link_table_rev1(table(), [7125 NaN]), "MATLAB:validators:mustBeFinite");
            tc.verifyError(@() p4_link_table_rev1(table(), [7125 7400]), "p2p:Part4Inputs");     % no columns
        end

        function site_shape(tc)
            g = p5_site_shape_rev1();                       % no inputs: the grid
            tc.verifyEqual(g.cell_km, 4);
            azi = [(0:359).', zeros(360, 1), repmat(80, 360, 1)];
            bad = @(varargin) tc.verifyError(@() p5_site_shape_rev1(varargin{:}), "p2p:Part5Inputs");
            bad([-98 40], [40 -98], 1, azi, 0);
            bad([40 -98], [NaN -98], 1, azi, 0);
            bad([40 -98], 40, 1, azi, 0);
            bad([40 -98], [40 -98], NaN, azi, 0);
        end

        function figures(tc)
            f = figure(Visible="off");
            done = onCleanup(@() close(f(isvalid(f))));
            tc.verifyError(@() p5_fig_save_rev1(f, "none_here", "a", ""), "MATLAB:validators:mustBeFolder");
            tc.verifyError(@() p5_fig_save_rev1(f, tempdir, "", ""), "MATLAB:validators:mustBeNonzeroLengthText");
            tc.verifyTrue(isvalid(f));                      % it stopped before it closed the figure
            tc.verifyError(@() p6_figures_rev1(tempdir, struct(), {}, 7125), "p2p:Part6Inputs");
        end
    end
end
