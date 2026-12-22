classdef test_ras_units_rev1 < matlab.unittest.TestCase
    %TEST_RAS_UNITS_REV1 Workbook, threshold, zone cases, and land filter.
    %   Made-up sites and levels only, except the RA.769 threshold check,
    %   which uses the Recommendation's published tables.
    %   Run with: runtests('test_ras_units_rev1')

    properties
        Tmp
    end

    methods (TestClassSetup)
        function paths(tc)
            test_ras_units_rev1.add_paths(tc);
        end
    end
    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Static)
        function add_paths(tc)
            root = string(fileparts(fileparts(mfilename("fullpath"))));
            here = path;
            tc.addTeardown(@path, here);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            setup_ras_rev1();
        end

        function v = values()
            % Two made-up Kansas sites, one an array, and one that isn't run
            v.Run = struct(FreqMHz=2695, bs_bw_mhz=10, rx_temp_k=100, bs_eirp_dbm=40, tx_height_m=35, ...
                reliability=[10 50], grid_spacing_km=4, max_radius_km=20, mitigation_dB=[0 5]);
            v.Locations = table(["K1"; "K2"; "K3"], ["Made-up one"; "Made-up two"; ""], [1; 1; 0], [38.5; 38.9; 39.3], ...
                [-98.5; -99.5; -99], [12; 12; 12], [0; 3; 0], [NaN; 45; NaN], VariableNames=["data_label1", "location_name", ...
                "run", "latitude", "longitude", "rx_height_m", "rx_ant_gain_dbi", "bs_eirp_dbm"]);
            v.Points = table(["K2"; "K2"], [38.9; 38.95], [-99.5; -99.45], [12; 15], ...
                VariableNames=["data_label1", "latitude", "longitude", "rx_height_m"]);
            v.Levels = table(["high"; "low"], [-150; -180], VariableNames=["level_name", "spfd_dbw_m2_hz"]);
            v.Places = table(["K1"; "K3"], ["Town, east"; "Elsewhere"], [38.5; 39.3], [-98.3; -99.2], ...
                VariableNames=["data_label1", "place_name", "latitude", "longitude"]);
        end
    end

    methods
        function in = read_values(tc, v)
            in = read_ras_workbook_rev1(1, make_ras_template_rev1(fullfile(tc.Tmp, "w.xlsx"), v));
        end

        function verify_problem(tc, v, text)
            file = make_ras_template_rev1(string(tempname(tc.Tmp)) + ".xlsx", v);
            try
                read_ras_workbook_rev1(1, file);
                tc.verifyFail("no error for " + text);
            catch err
                tc.verifyEqual(err.identifier, 'ras:Workbook');
                tc.verifySubstring(err.message, text);
            end
        end
    end

    methods (Test)
        function threshold_matches_ra769(tc)
            % RA.769-2 at 2695 MHz: Table 1, 10 MHz, -247 dB(W/(m2 Hz)) and -207 dBW
            tc.verifyEqual(round(ras_threshold_rev1(-247, 2695, 10) - 30), -207);
            % Table 3 is 1% of receiver noise power: k T B - 20 dB with T = 12 K + 10 K
            noise = 10*log10(1.380649e-23 * 22 * 10e6) - 20;
            tc.verifyEqual(ras_threshold_rev1(-205, 2695, 10) - 30, noise, AbsTol=0.5);
        end

        function workbook_round_trip(tc)
            v = tc.values();
            in = tc.read_values(v);
            for f = string(fieldnames(v.Run)).'
                tc.verifyEqual(in.Run.(f), v.Run.(f), f);
            end
            tc.verifyEqual(in.Run.confidence, 50);
            tc.verifyEqual(in.Run.land_only, 1);
            tc.verifyEqual(in.Locations.latitude, v.Locations.latitude);
            tc.verifyEqual(in.Locations.run, [1; 1; 0]);
            tc.verifyEqual(in.Locations.location_name, v.Locations.location_name);
            tc.verifyEqual(in.Locations.bs_eirp_dbm, [NaN; 45; NaN]);
            tc.verifyEqual(in.Levels.level_name, ["low"; "high"], "strictest first");
            tc.verifyEqual(in.Places.place_name, v.Places.place_name);
            tc.verifyEqual(in.Points.workbook_row, [2; 3]);
        end

        function blank_template_lists_every_required_cell(tc)
            file = make_ras_template_rev1(fullfile(tc.Tmp, "blank.xlsx"));
            try
                read_ras_workbook_rev1(1, file);
                tc.verifyFail("a blank template was accepted");
            catch err
                for name = ["bs_eirp_dbm", "tx_height_m", "FreqMHz", "max_radius_km"]
                    tc.verifySubstring(err.message, "(" + name + "): blank");
                end
                tc.verifySubstring(err.message, "Locations: no sites");
                tc.verifySubstring(err.message, "Levels: no protection levels");
            end
            tc.verifyError(@() make_ras_template_rev1(file), "ras:Template");
        end

        function problems_name_the_cell(tc)
            v = tc.values(); v.Locations.latitude(2) = 95;
            tc.verify_problem(v, "Locations!D3 (latitude): 95 is outside");
            v = tc.values(); v.Locations.rx_height_m(1) = NaN;
            tc.verify_problem(v, "Locations!F2 (rx_height_m): blank");
            v = tc.values(); v.Run.tx_height_m = "35 m";
            tc.verify_problem(v, "Run!B6 (tx_height_m): ""35 m"" isn't a number");
            v = tc.values(); v.Run.reliability = "10 x";
            tc.verify_problem(v, "(reliability): ""10 x"" isn't a number");
            v = tc.values(); v.Levels.level_name(2) = "HIGH";
            tc.verify_problem(v, "Levels row 3: HIGH is repeated");
            v = tc.values(); v.Points.data_label1(1) = "K9";
            tc.verify_problem(v, "Points row 2: K9 isn't on Locations");
            v = tc.values(); v.Locations.data_label1(1) = "K 1";
            tc.verify_problem(v, "Locations!A2 (data_label1)");
            v = tc.values(); v.Locations.run(:) = 0;
            tc.verify_problem(v, "no site has run = yes");
            v = tc.values(); v.Run.Tpol = 0.5;
            tc.verify_problem(v, "Run (Tpol): must be 0 or 1");
        end

        function unknown_names_are_errors(tc)
            file = make_ras_template_rev1(fullfile(tc.Tmp, "x.xlsx"), tc.values());
            writecell({'tx_heigth_m', 30}, file, Sheet="Run", Range="A20");
            writecell({'extra'}, file, Sheet="Levels", Range="D1");
            try
                read_ras_workbook_rev1(1, file);
                tc.verifyFail("unknown names were accepted");
            catch err
                tc.verifySubstring(err.message, "Run!A20: ""tx_heigth_m""");
                tc.verifySubstring(err.message, "Levels!1: ""extra""");
            end
        end

        function cell_sim_data_gives_the_threshold(tc)
            in = tc.read_values(tc.values());
            [csd, run, cases] = ras_cell_sim_data_rev1(1, in);
            tc.verifyEqual(string(csd(2:end, 1)), ["K1"; "K2"]);
            col = @(name) find(string(csd(1, :)) == name);
            thr = ras_threshold_rev1(-180, 2695, 10);
            tc.verifyEqual(csd{2, col("dpa_threshold")}, thr, AbsTol=1e-9);
            tc.verifyEqual(csd{3, col("dpa_threshold")}, thr - 3, AbsTol=1e-9);         % 3 dBi gain
            tc.verifyEqual(csd{3, col("required_pathloss")}, ceil(45 - (thr - 3)));     % the site's own EIRP
            % Part 0 computes the same threshold from the columns
            [t0, need] = part0_dpa_threshold_rev1(1, csd(2, :), csd(1, :).', 40);
            tc.verifyEqual(t0, thr, AbsTol=1e-9);
            tc.verifyEqual(need, csd{2, col("required_pathloss")});
            % An array site keeps every antenna
            tc.verifyEqual(csd{3, col("base_protection_pts")}, [38.9 -99.5 12; 38.95 -99.45 15]);
            tc.verifySize(csd{2, col("base_protection_pts")}, [1 3]);
            % Levels 30 dB apart with 0 and 5 dB of mitigation
            tc.verifyEqual(run.mitigation_dB, [0 5 30 35]);
            tc.verifyEqual(cases.offset_dB(cases.level_name == "high" & cases.mitigation_dB == 5), 35);
        end

        function offset_below_the_limit(tc)
            % 12 dB below -168 is -180, so the run is the one with -180 typed in
            v = tc.values();
            in0 = tc.read_values(v);
            tc.verifyEqual(in0.Levels.offset_below_dB, [0; 0], "blank is 0");
            v.Levels.spfd_dbw_m2_hz(2) = -168;
            v.Levels.offset_below_dB = [NaN; 12];
            in = read_ras_workbook_rev1(1, make_ras_template_rev1(fullfile(tc.Tmp, "m.xlsx"), v));
            tc.verifyEqual(in.Levels.protect_dbw_m2_hz, [-180; -150]);
            tc.verifyEqual(in.Levels.spfd_dbw_m2_hz, [-168; -150], "the published limit is kept");
            [csd0, run0, cases0] = ras_cell_sim_data_rev1(1, in0);
            [csd, run, cases] = ras_cell_sim_data_rev1(1, in);
            col = string(csd(1, :)) == "dpa_threshold";
            tc.verifyEqual(csd{2, col}, csd0{2, col}, AbsTol=1e-9);
            tc.verifyEqual(run.mitigation_dB, run0.mitigation_dB);
            tc.verifyEqual(cases.threshold_dbm, cases0.threshold_dbm, AbsTol=1e-9);
            t = ras_allowed_columns_rev1(in, 0, 140);
            tc.verifyEqual(t.allowed_eirp_dbm_low, ras_threshold_rev1(-168, 2695, 10) - 12 + 140, AbsTol=1e-9);
        end

        function eirp_below_threshold_is_an_error(tc)
            v = tc.values();
            v.Run.bs_eirp_dbm = -90;
            v.Levels.spfd_dbw_m2_hz(:) = [-20; -10];
            in = tc.read_values(v);
            tc.verifyError(@() ras_cell_sim_data_rev1(1, in), "ras:Threshold");
        end

        function allowed_power(tc)
            in = tc.read_values(tc.values());
            t = ras_allowed_columns_rev1(in, 3, 140);
            eirp = ras_threshold_rev1(-180, 2695, 10) - 3 + 140;
            tc.verifyEqual(t.allowed_eirp_dbm_low, eirp, AbsTol=1e-9);
            tc.verifyEqual(10*log10(t.allowed_erp_w_low) + 30 + 2.15, eirp, AbsTol=1e-9);
            tc.verifyEqual(t.allowed_eirp_dbm_high - t.allowed_eirp_dbm_low, 30, AbsTol=1e-9);
        end

        function land_filter(tc)
            folder = fullfile(tc.Tmp, "S1");
            mkdir(folder);
            file = fullfile(folder, "S1_sim_array_list_bs.mat");
            sim_array_list_bs = [(1:5).', zeros(5, 1), repmat(35, 5, 1), repmat(40, 5, 1), (1:5).'];
            save(file, "sim_array_list_bs");
            % Point 1 no data, point 2 zero elevation; -3 m land stays
            fake = @(lat, lon) deal(interp1(1:5, [0 0 -3 10 20], lat), struct(source_code=uint8(lat > 1)));
            n = ras_land_filter_rev1(1, tc.Tmp, "S1", elevation_fn=fake);
            tc.verifyEqual(n, 2);
            got = load(file).sim_array_list_bs;
            tc.verifyEqual(got(:, 1), [3; 4; 5]);
            tc.verifyEqual(got(:, 5), [1; 2; 3]);
            tc.verifyEqual(ras_land_filter_rev1(1, tc.Tmp, "S1", elevation_fn=fake), 0, "a second run changed the grid");
            sea = @(lat, lon) deal(zeros(size(lat)), struct(source_code=zeros(size(lat), "uint8")));
            tc.verifyError(@() ras_land_filter_rev1(1, tc.Tmp, "S1", elevation_fn=sea), "ras:Land");
        end

        function even_grid(tc)
            % 5 km points on every degree within 3 degrees of a boresight of
            % 10 degrees, and on every 8th degree elsewhere. At 40 km, one
            % degree is 0.7 km of arc, so 5 km spacing keeps every 8th radial.
            folder = fullfile(tc.Tmp, "S1");
            mkdir(folder);
            [az, d] = ndgrid(10 + [-3:3, 8:8:352], [40 45]);
            [lat, lon] = reckon(38.5, -98.5, d(:), az(:), wgs84Ellipsoid("km"));
            sim_array_list_bs = [lat, lon, repmat([35 40], numel(lat), 1), (1:numel(lat)).'];
            base_protection_pts = [38.5 -98.5 12];
            site_spacing = struct(spacing_km=5);
            cell_sim_data = {'data_label1', 'gs_azimuth'; 'S1', 10};
            file = fullfile(folder, "S1_sim_array_list_bs.mat");
            save(file, "sim_array_list_bs");
            save(fullfile(folder, "S1_base_protection_pts.mat"), "base_protection_pts");
            save(fullfile(folder, "S1_site_spacing.mat"), "site_spacing");
            save(fullfile(tc.Tmp, "cell_sim_data.mat"), "cell_sim_data");
            tc.verifyEqual(ras_even_grid_rev1(1, tc.Tmp, "S1"), 12);       % 6 extra radials, 2 distances
            got = load(file).sim_array_list_bs;
            tc.verifySize(got, [90 5]);                                    % 45 radials, 2 distances
            tc.verifyEqual(got(:, 5), (1:90).');
            tc.verifyEqual(ras_even_grid_rev1(1, tc.Tmp, "S1"), 0, "a second run changed the grid");
            % An array site is left alone
            save(file, "sim_array_list_bs");
            base_protection_pts = [38.5 -98.5 12; 38.6 -98.5 12];
            save(fullfile(folder, "S1_base_protection_pts.mat"), "base_protection_pts");
            tc.verifyEqual(ras_even_grid_rev1(1, tc.Tmp, "S1"), 0);
        end
    end
end
