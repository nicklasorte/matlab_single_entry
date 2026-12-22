classdef test_ras_e2e_rev1 < matlab.unittest.TestCase
    %TEST_RAS_E2E_REV1 Workbook to results on two made-up Kansas sites.
    %   Runs the one-file runner from this repo copy (a local path as
    %   pipeline_url), with real matlab_itm and terrain. The code under test
    %   must be committed in this copy. Made-up data only.
    %   Run with: runtests('test_ras_e2e_rev1')

    properties
        Tmp
        Repo
        Head
        Code
    end

    methods (TestClassSetup)
        function paths(tc)
            tc.Repo = string(fileparts(fileparts(fileparts(mfilename("fullpath")))));
            test_ras_units_rev1.add_paths(tc);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(tc.Repo));
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["itm:validity:Distance", "itm:validity:Caution"]));
            tc.Head = string(gitrepo(tc.Repo).LastCommit.ID);
            tc.Code = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods
        function r = run_it(tc, varargin)
            r = run_2695mhz_ras_rev1("pipeline_url", tc.Repo, "pipeline_ref", tc.Head, "code_folder", tc.Code, ...
                "workers", 0, varargin{:});
        end
    end

    methods (Test)
        function free_space_radius(tc)
            % Part 0's grid with free-space loss: the zone ends within one
            % grid step of the closed form
            v = test_ras_units_rev1.values();
            v.Run.grid_spacing_km = 0.5;
            v.Run.mitigation_dB = 0;
            v.Points = v.Points([], :);
            in = read_ras_workbook_rev1(1, make_ras_template_rev1(fullfile(tc.Tmp, "fs.xlsx"), v));
            [csd, run] = ras_cell_sim_data_rev1(1, in);
            rev = fullfile(tc.Tmp, "Rev7");
            write_rev_folder_rev1(1, rev, csd(1:2, :), run);
            here = cd(rev);
            back = onCleanup(@() cd(here));
            part0_grid_pts_azi_pathloss_folders_rev13_custant(1, 7, run.tx_height_m, run.bs_eirp_reductions, run.grid_spacing, ...
                char(rev), 0, csd(1:2, :), run.array_dist_pl, 1, 0, run.FreqMHz, 0, 0)
            clear back
            bs = load(fullfile(rev, "K1", "K1_sim_array_list_bs.mat")).sim_array_list_bs;
            azi = load(fullfile(rev, "K1", "K1_azi_required_pathloss.mat")).azi_required_pathloss;
            rx = [38.5 -98.5 12];
            d = distance(rx(1), rx(2), bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
            tc.verifyEqual(max(d), 20, AbsTol=0.2);                        % the radius limit
            L = 20*log10(d) + 20*log10(2695) + 32.45;
            m = p2_margin_rev1(azi, rx, bs, L, zeros(size(L)));
            offset = 30;                                                   % the higher level
            need = csd{2, string(csd(1, :)) == "required_pathloss"} - offset;
            far = max(d(m.margin_db - offset >= 0));
            exact = 10^((need - 20*log10(2695) - 32.45)/20);
            tc.verifyLessThan(exact, 20);
            tc.verifyLessThanOrEqual(far, exact);
            tc.verifyGreaterThan(far, exact - 0.5);
        end

        function runner_end_to_end(tc)
            v = test_ras_units_rev1.values();
            v.Levels.spfd_dbw_m2_hz(2) = -168;                             % 12 dB below it is the -180 used below
            v.Levels.offset_below_dB = [0; 12];
            wb = make_ras_template_rev1(fullfile(tc.Tmp, "in.xlsx"), v);
            rev = fullfile(tc.Tmp, "Rev8");
            hand = fullfile(tc.Tmp, "handoff");
            r = tc.run_it("workbook", wb, "rev_folder", rev, "make_handoff", hand);
            tc.verifyEqual(r.status, "done");
            T = r.summary;
            tc.verifyEqual(height(T), 2*2*2*2);                            % sites, levels, mitigations, percentages
            tc.verifyEqual(unique(T.data_label1), ["K1"; "K2"]);
            n = @(lev, mit, rel) T.n_kept(T.level_name == lev & T.mitigation_dB == mit & T.reliability == rel);
            tc.verifyTrue(all(n("low", 0, 10) >= n("high", 0, 10)));
            tc.verifyTrue(all(n("low", 0, 10) >= n("low", 5, 10)));
            tc.verifyTrue(all(n("low", 0, 10) >= n("low", 0, 50)));
            tc.verifyTrue(any(T.reached_radius_limit), "the strict level should reach the 20 km limit");

            % Allowed power agrees with the zones: a grid point is kept when
            % its allowed EIRP is below the tower's EIRP (rounded up to 1 dB)
            a = readtable(fullfile(r.results_folder, "K1_allowed_power.csv"));
            eirp = a.allowed_eirp_dbm_low(a.reliability == 50);
            kept = T.n_kept(T.data_label1 == "K1" & T.level_name == "low" & T.mitigation_dB == 0 & T.reliability == 50);
            tc.verifyGreaterThanOrEqual(kept, nnz(eirp <= 40));
            tc.verifyLessThanOrEqual(kept, nnz(eirp <= 41));

            % Places: only the site that ran, and the same loss as ITM alone
            tc.verifyEqual(unique(r.places.place_name), "Town, east");
            L = itm_p2p_mechanism_rev1([38.5 -98.3 35], [38.5 -98.5 12], [10 50], 50, 2695, 1);
            tc.verifyEqual(r.places.pathloss_dB, L.', AbsTol=1e-9);

            % KML: every level, mitigation, percentage, and type, both sites
            k = dir(fullfile(r.results_folder, "kml", "*.kml"));
            tc.verifyEqual(numel(k), 2*2*2*2);
            g = readgeotable(fullfile(k(1).folder, "low_0dB_10pct_radial.kml"));
            tc.verifyEqual(sort(string(g.Name)), ["Made-up one"; "Made-up two"]);
            z = load(fullfile(rev, "K1", "K1_ITM_8_zones.mat")).zones;
            p = z.radial{z.mitigation_dB == 0 & z.reliability == 10};
            tc.verifyTrue(isinterior(g.Shape(string(g.Name) == "Made-up one"), geopointshape(38.5, -98.5)));
            tc.verifyEqual(area(g.Shape(string(g.Name) == "Made-up one")), ...
                areaint(p(:, 1), p(:, 2), wgs84Ellipsoid("m")), RelTol=0.01);

            % Step by step: the run's own path loss, and hand arithmetic
            [steps, link] = ras_link_steps_rev1(rev, "K1", [38.5 -98.3], figure_file=fullfile(tc.Tmp, "profile.png"));
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "profile.png")));
            tc.verifyLessThanOrEqual(abs(link.distance_km - 17.4), 4);      % 0.2 degrees of longitude, 4 km grid
            val = @(name) str2double(steps.value(steps.quantity == name));
            thr = -180 + 10*log10((299792458/2695e6)^2/(4*pi)) + 70 + 30;
            tc.verifyEqual(val("Received power, 50%"), 40 - link.pathloss_dB(2), AbsTol=1e-3);
            tc.verifyEqual(val("Above low, 50%"), 40 - link.pathloss_dB(2) - thr, AbsTol=1e-3);
            tc.verifyEqual(val("Allowed EIRP for low, 50%"), eirp(link.point), AbsTol=1e-3);
            tc.verifyEqual(val("Free-space loss"), link.itm.A_fs_db, AbsTol=0.01);
            tc.verifyGreaterThan(val("ITM path loss, 50% of the time"), val("ITM path loss, 10% of the time"));
            tc.verifyError(@() ras_link_steps_rev1(rev, "K9", [38.5 -98.3]), "ras:LinkSteps");
            ras_site_map_rev1(rev, "K1", "low", 50, fullfile(tc.Tmp, "map.png"));
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "map.png")));
            tc.verifyError(@() ras_site_map_rev1(rev, "K2", "low", 50, fullfile(tc.Tmp, "m2.png")), "ras:SiteMap");

            % The handoff recreates the run and matches it
            r2 = tc.run_it("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, "Rev9"), "tf_kml", false);
            tc.verifyTrue(r2.match);

            % Same Rev folder, different workbook: refused
            v.Run.tx_height_m = 36;
            wb2 = make_ras_template_rev1(fullfile(tc.Tmp, "in2.xlsx"), v);
            tc.verifyError(@() tc.run_it("workbook", wb2, "rev_folder", rev), "rasRun:RevFolderInputs");
        end

        function template_and_settings(tc)
            f = fullfile(tc.Tmp, "blank_from_runner.xlsx");
            r = tc.run_it("template", f);
            tc.verifyEqual(r.status, "template written");
            tc.verifyEqual(sheetnames(f), ["README"; "Run"; "Locations"; "Points"; "Levels"; "Places"]);
            tc.verifyError(@() tc.run_it("workbook", f, "rev_folder", fullfile(tc.Tmp, "folder1")), "rasRun:Settings");
            tc.verifyError(@() tc.run_it("workbook", f, "rev_folder", fullfile(tc.Tmp, "Rev3"), ...
                "results_folder", fullfile(tc.Tmp, "Rev3", "out")), "rasRun:Settings");
        end
    end
end
