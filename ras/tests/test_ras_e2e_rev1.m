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

            % KML: every level, mitigation, and percentage, both sites
            k = dir(fullfile(r.results_folder, "kml", "*.kml"));
            tc.verifyEqual(numel(k), 2*2*2);
            g = readgeotable(fullfile(k(1).folder, "low_0dB_10pct_convex.kml"));
            tc.verifyEqual(sort(string(g.Name)), ["Made-up one"; "Made-up two"]);
            z = load(fullfile(rev, "K1", "K1_ITM_8_zones.mat")).zones;
            p = z.convex{z.mitigation_dB == 0 & z.reliability == 10};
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

        function independent_numbers(tc)
            % Clutter, horizontal polarization, an array site with gain, and
            % the site's own EIRP and spacing: every result again from ITM
            % and P.2108 called here. The ID 007 has to survive the handoff.
            v = test_ras_units_rev1.values();
            v.Run.tf_clutter = 1;
            v.Run.Tpol = 0;
            v.Run.mitigation_dB = 0;
            v.Run.grid_spacing_km = 1.2;
            v.Levels.spfd_dbw_m2_hz = [-150; -165];
            v.Locations.grid_spacing_km = [NaN; 1; NaN];
            v.Locations.data_label1(1) = "007";
            v.Places.data_label1(1) = "K2";
            v.Places{1, ["latitude", "longitude"]} = [38.8 -99.4];
            wb = make_ras_template_rev1(fullfile(tc.Tmp, "in4.xlsx"), v);
            rev = fullfile(tc.Tmp, "Rev14");
            hand = fullfile(tc.Tmp, "handoff4");
            r = tc.run_it("workbook", wb, "rev_folder", rev, "tf_kml", false, "tf_plot", true, "make_handoff", hand);
            T = r.summary;
            tc.verifyEqual(unique(T.grid_spacing_km(T.data_label1 == "K2")), 1);
            tc.verifyEqual(unique(T.grid_spacing_km(T.data_label1 == "007")), 1.2);
            tc.verifyTrue(isfile(fullfile(r.results_folder, "maps", "007_low_50pct.png")));
            tc.verifyFalse(isfile(fullfile(r.results_folder, "maps", "K2_low_50pct.png")), "K2 is an array");

            a = readtable(fullfile(r.results_folder, "K2_allowed_power.csv"));
            bs = load(fullfile(rev, "K2", "K2_sim_array_list_bs.mat")).sim_array_list_bs;   % full precision; the CSV rounds
            rx = [38.9 -99.5 12; 38.95 -99.45 15];
            wgs = wgs84Ellipsoid("km");
            thr = @(spfd) spfd + 10*log10((299792458/2695e6)^2/(4*pi)) + 70 + 30;
            for q = [10 50]
                t = a(a.reliability == q, :);
                some = round(linspace(1, height(t), 12)).';
                tx = [bs(some, 1:2), repmat(35, 12, 1)];
                tc.verifyEqual(t{some, ["latitude", "longitude"]}, bs(some, 1:2), AbsTol=1e-9);
                L = Inf(12, 1);
                near = Inf(12, 1);
                for m = 1:2
                    d = distance(rx(m, 1), rx(m, 2), tx(:, 1), tx(:, 2), wgs);
                    tc.assertGreaterThanOrEqual(d, 1);
                    L = min(L, itm_p2p_mechanism_rev1(tx, rx(m, :), q, 50, 2695, 0, validity="warn") + p2108_terrestrial_rev1(2.695, d, q));
                    near = min(near, d);
                end
                tc.verifyEqual(t.pathloss_dB(some), L, AbsTol=1e-6);
                tc.verifyEqual(t.distance_km(some), near, AbsTol=1e-9);
                tc.verifyEqual(t.allowed_eirp_dbm_low(some), thr(-165) - 3 + L, AbsTol=1e-6);
                for level = ["low", "high"]                      % zones: 45 dBm, loss rounded up to 1 dB
                    row = T(T.data_label1 == "K2" & T.level_name == level & T.reliability == q, :);
                    spfd = -165 + 15*(level == "high");
                    kept = t.pathloss_dB <= ceil(45 - (thr(-165) - 3)) - (spfd + 165);
                    tc.verifyEqual(row.n_kept, nnz(kept), "points kept, " + level + " " + q);
                    % 20 km radius: the limit is the closer of 90% and one step in
                    tc.verifyEqual(row.reached_radius_limit, any(kept & t.distance_km > 18), "radius limit, " + level + " " + q);
                end
            end
            p = r.places(r.places.reliability == 50, :);
            L = Inf;
            for m = 1:2
                d = distance(rx(m, 1), rx(m, 2), 38.8, -99.4, wgs);
                L = min(L, itm_p2p_mechanism_rev1([38.8 -99.4 35], rx(m, :), 50, 50, 2695, 0, validity="warn") + p2108_terrestrial_rev1(2.695, d, 50));
            end
            tc.verifyEqual(p.pathloss_dB, L, AbsTol=1e-9);

            % One antenna, 3 dBi (K2's gain through its second antenna)
            [steps, link] = ras_link_steps_rev1(rev, "K2", [38.8 -99.4], rx_idx=2);
            val = @(name) str2double(steps.value(steps.quantity == name));
            tc.verifyEqual(val("Received power, 50%"), 45 - link.pathloss_dB(2) + 3, AbsTol=1e-3);
            tc.verifyEqual(val("Allowed EIRP for low, 50%"), thr(-165) - 3 + link.pathloss_dB(2), AbsTol=1e-3);

            % 007's grid has as many points to the north as at 72 degrees,
            % a radial that every thinning step past 1 km keeps
            bs = load(fullfile(rev, "007", "007_sim_array_list_bs.mat")).sim_array_list_bs;
            az = azimuth(38.5, -98.5, bs(:, 1), bs(:, 2), wgs);
            tc.verifyEqual(nnz(min(az, 360 - az) < 3.5), nnz(abs(az - 72) < 3.5), "extra points to the north");

            r2 = tc.run_it("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, "Rev15"), "tf_kml", false);
            tc.verifyTrue(r2.match);
        end

        function base_station_from_imt_matlab(tc)
            % EIRP cases from imt-matlab and a radius from area mode: each
            % case has the zones of a fixed tower with that EIRP
            v = test_ras_units_rev1.imt_values();
            v.Points = v.Points([], :);
            v.Locations.run = [1; 0; 0];
            v.Levels.spfd_dbw_m2_hz = [-140; -150];
            v.Run.mitigation_dB = 0;
            v.Run.max_radius_km = NaN;
            v.Run.grid_spacing_km = 2;
            v.Run.tx_height_m = NaN;
            wb = make_ras_template_rev1(fullfile(tc.Tmp, "imt.xlsx"), v);
            hand = fullfile(tc.Tmp, "handoff_imt");
            r = tc.run_it("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev40"), "make_handoff", hand);
            T = r.summary;
            tc.verifyEqual(height(T), 2*2*2*2);                       % levels, densities, cases, percentages
            tc.verifyEqual(numel(dir(fullfile(r.results_folder, "kml", "*.kml"))), 16);
            tc.verifyTrue(isfile(fullfile(r.rev_folder, "bs_eirp_by_azimuth.csv")));
            km = unique(T.max_radius_km);
            tc.verifySize(km, [1 1]);
            a = readtable(fullfile(r.results_folder, "K1_allowed_power.csv"));
            tc.verifyEqual(max(a.distance_km), km, AbsTol=2);
            for k = 1:height(T)
                x = a.("allowed_eirp_dbm_" + T.level_name(k))(a.reliability == T.reliability(k));
                tc.verifyGreaterThanOrEqual(T.n_kept(k), nnz(x <= T.eirp_dbm(k)));
                tc.verifyLessThanOrEqual(T.n_kept(k), nnz(x <= T.eirp_dbm(k) + 1));
            end
            r2 = tc.run_it("handoff_folder", hand, "rev_folder", fullfile(tc.Tmp, "Rev41"), "tf_kml", false);
            tc.verifyTrue(r2.match);

            % The highest case as a typed EIRP and radius
            w = v;
            w.Run = rmfield(v.Run, ["tower_model", "bs_environment", "eirp_density_dbm_mhz", "num_mc"]);
            w.Run.bs_eirp_dbm = 44;
            w.Run.tx_height_m = 20;
            w.Run.max_radius_km = km;
            wb = make_ras_template_rev1(fullfile(tc.Tmp, "same.xlsx"), w);
            F = tc.run_it("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev42"), "tf_kml", false).summary;
            P = T(T.eirp_case == "peak" & T.eirp_density_dbm_mhz == 34, :);
            tc.verifyEqual(P(:, ["n_kept", "max_knn_km", "max_margin_db", "pop_convex"]), ...
                F(:, ["n_kept", "max_knn_km", "max_margin_db", "pop_convex"]));
            tc.verifyEqual(unique(F.eirp_case), "fixed");
        end

        function land_only_and_far_grid(tc)
            % A made-up site on the Gulf coast: land_only drops points only
            % when it's yes. A site whose grid the lower-48 clip cut stops.
            v = test_ras_units_rev1.values();
            v.Run.grid_spacing_km = 1;
            v.Run.max_radius_km = 15;
            v.Run.mitigation_dB = 0;
            v.Run.reliability = 50;
            v.Points = v.Points([], :);
            v.Places = v.Places([], :);
            v.Locations.run = [1; 0; 0];
            v.Locations{1, ["latitude", "longitude"]} = [29.05 -95.15];
            n = zeros(1, 2);
            for land = [0 1]
                v.Run.land_only = land;
                wb = make_ras_template_rev1(fullfile(tc.Tmp, "land" + land + ".xlsx"), v);
                rev = fullfile(tc.Tmp, "Rev2" + land);
                tc.run_it("workbook", wb, "rev_folder", rev, "tf_kml", false);
                n(land + 1) = size(load(fullfile(rev, "K1", "K1_sim_array_list_bs.mat")).sim_array_list_bs, 1);
            end
            tc.verifyLessThan(n(2), 0.9*n(1));
            tc.verifyGreaterThan(n(2), 0.1*n(1));
            v.Locations{1, ["latitude", "longitude"]} = [55 -131];    % southeast Alaska
            v.Run.max_radius_km = 900;
            v.Run.grid_spacing_km = 60;
            wb = make_ras_template_rev1(fullfile(tc.Tmp, "far.xlsx"), v);
            tc.verifyError(@() tc.run_it("workbook", wb, "rev_folder", fullfile(tc.Tmp, "Rev22")), "ras:Grid");
        end

        function half_built_folder_is_rebuilt(tc)
            v = test_ras_units_rev1.values();
            wb = make_ras_template_rev1(fullfile(tc.Tmp, "in5.xlsx"), v);
            rev = fullfile(tc.Tmp, "Rev30");
            mkdir(rev);
            writelines("x", fullfile(rev, "building.txt"));
            writelines("x", fullfile(rev, "FreqMHz.mat"));            % as if the build stopped here
            r = tc.run_it("workbook", wb, "rev_folder", rev, "stop_after", "rev_folder");
            tc.verifyEqual(r.status, "stopped after the Rev folder");
            tc.verifyFalse(isfile(fullfile(rev, "building.txt")));
            tc.verifyEqual(load(fullfile(rev, "FreqMHz.mat")).FreqMHz, 2695);
        end

        function template_and_settings(tc)
            f = fullfile(tc.Tmp, "blank_from_runner.xlsx");
            r = tc.run_it("template", f);
            tc.verifyEqual(r.status, "template written");
            tc.verifyEqual(sheetnames(f), ["README"; "Run"; "Locations"; "Points"; "Levels"; "Places"]);
            tc.verifyError(@() tc.run_it("workbook", f, "rev_folder", fullfile(tc.Tmp, "folder1")), "rasRun:Settings");
            tc.verifyError(@() tc.run_it("workbook", f, "rev_folder", fullfile(tc.Tmp, "Rev3"), ...
                "results_folder", fullfile(tc.Tmp, "Rev3", "out")), "rasRun:Settings");
            for name = ["Rev01", "Rev1.2", "Rev"]
                tc.verifyError(@() tc.run_it("workbook", f, "rev_folder", fullfile(tc.Tmp, name)), "rasRun:Settings");
            end
        end
    end
end
