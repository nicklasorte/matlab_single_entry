classdef test_part0_main_beam_option_rev1 < matlab.unittest.TestCase
    %TEST_PART0_MAIN_BEAM_OPTION_REV1 main_beam_halfwidth_deg: the radial grid with and without the boresight sector.
    %   Made-up sites only. Run with: runtests('test_part0_main_beam_option_rev1')
    %   DRAFT//PRE-DECISIONAL.

    properties
        Tmp
    end
    properties (TestParameter)
        boresight = struct(north=0, slant=37.4);
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(pwd));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2p:SitesSkipped", ...
                "MATLAB:table:ModifiedAndSavedVarnames", "MATLAB:polyshape:repairedBySimplify"]));
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
        end
    end

    methods (Static)
        function g = grid(boresight, varargin)
            % Kansas, 1 degree radials, 5 km spacing, 200 km in every direction
            rx = [39 -98.5 30];
            keyhole = [(0:359).', zeros(360, 1), repmat(200, 360, 1)];
            [lat, lon] = reckon(rx(1), rx(2), 200, (0:360).', wgs84Ellipsoid("km"));
            g = part0_grid_points_rev2(1, 'S1', keyhole, rx, 5, [lat lon], [], 50, boresight, varargin{:});
        end
        function set_column(rev, value)
            f = fullfile(rev, "cell_sim_data.mat");
            cell_sim_data = load(f).cell_sim_data;
            k = find(string(cell_sim_data(1, :)) == "main_beam_halfwidth_deg");
            if isempty(k)
                k = size(cell_sim_data, 2) + 1;
                cell_sim_data{1, k} = 'main_beam_halfwidth_deg';
            end
            cell_sim_data{2, k} = value;
            save(f, "cell_sim_data");
        end
        function b = points(rev)
            b = load(fullfile(rev, "R1_A", "R1_A_sim_array_list_bs.mat")).sim_array_list_bs;
        end
    end

    methods
        function rev = make_rev(tc, name)
            wb = test_p2p_links_rev1.write_workbook(tc.Tmp, test_part0_rev12_e2e.links(), "Revised Table for FCC");
            [c, skipped, run] = p2p_cell_sim_data_rev1(1, wb, grid_spacing=20, sim_scale_factor=2, fdr_dB=0, tf_itm_dll=0);
            c = select_cell_sim_data_rev1(1, c, "R1_A");
            rev = fullfile(tc.Tmp, name);
            p2p_write_rev_folder_rev1(1, rev, c, run, skipped);
        end
    end

    methods (Test)
        function counts_and_even_rings(tc, boresight)
            with = tc.grid(boresight);
            without = tc.grid(boresight, main_beam_halfwidth_deg=0);
            tc.verifySize(with, [4036 3]);
            tc.verifySize(without, [3820 3]);
            tc.verifyEqual(tc.grid(boresight, main_beam_halfwidth_deg=3), with, "3 is the default");
            tc.verifyTrue(all(ismember(without, with, "rows")), "the option only removes points");
            [d, az] = distance(39, -98.5, without(:, 1), without(:, 2), wgs84Ellipsoid("km"));
            off = mod(round(az - boresight), 360);
            ring = round(d / 5);
            for r = unique(ring).'
                gap = diff(sort([off(ring == r); 360 + min(off(ring == r))]));
                tc.verifyEqual(gap, repmat(gap(1), size(gap)), "ring " + r + " isn't even");
            end
            tc.verifyGreaterThanOrEqual(min(d), 1);
        end

        function input_default_and_limits(tc)
            rev = test_location_sim_inputs_rev2.rev_inputs();
            get = @(v) location_sim_inputs_rev2(1, {'S1', v}, {'data_label1'; 'main_beam_halfwidth_deg'}, rev).main_beam_halfwidth_deg;
            tc.verifyEqual(location_sim_inputs_rev2(1, {'S1'}, {'data_label1'}, rev).main_beam_halfwidth_deg, 3);
            tc.verifyEqual([get([]), get(NaN), get(0), get(180)], [3 3 0 180]);
            for bad = {-1, 181, [0 3]}
                tc.verifyError(@() get(bad{1}), "p2p:SimInputs");
            end
        end

        function switching_the_option_rebuilds(tc)
            % No column, then 3, then 0 on one Rev folder; then a rebuild
            % that stops after the inputs are saved
            rev = tc.make_rev("Rev81");
            p2p_run_part0_rev1(1, rev);
            first = tc.points(rev);
            tc.set_column(rev, 3);
            p2p_run_part0_rev1(1, rev);
            tc.verifyEqual(tc.points(rev), first, "an explicit 3 gives the same grid, in the same order");
            tc.set_column(rev, 0);
            p2p_run_part0_rev1(1, rev);
            even = tc.points(rev);
            tc.verifyLessThan(size(even, 1), size(first, 1));

            tc.set_column(rev, 3);
            stub = fullfile(tc.Tmp, "stub");
            mkdir(stub);
            writelines(["function varargout = base_buffer_azi_multi_rev5(varargin)"; "error('test:Stop', 'stopped part way')"; "end"], ...
                fullfile(stub, "base_buffer_azi_multi_rev5.m"));
            here = pwd;
            addpath(stub);
            try
                p2p_run_part0_rev1(1, rev);
                stopped = false;
            catch
                stopped = true;
            end
            cd(here);
            rmpath(stub);
            clear base_buffer_azi_multi_rev5
            tc.assertTrue(stopped, "the stub didn't stop part 0");
            d = dir(fullfile(rev, "TF_checkout*"));       % the stopped run's lock
            arrayfun(@(x) delete(fullfile(x.folder, x.name)), d);
            p2p_run_part0_rev1(1, rev);
            tc.verifyEqual(tc.points(rev), first, "the stopped rebuild left the old grid");
        end
    end
end
