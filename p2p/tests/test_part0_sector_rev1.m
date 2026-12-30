classdef test_part0_sector_rev1 < matlab.unittest.TestCase
    %TEST_PART0_SECTOR_REV1 The sector beam, the tabulated pattern, and the exact limit through Part 0.
    %   Made-up sites.
    %   DRAFT//PRE-DECISIONAL.

    properties
        Tmp
    end
    properties (Constant)
        Beam = [0 30; 5 10; 10 -5; 40 5; 180 -10]
        Flat = struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='flat_gain', rx_ant_gain_mb=30)
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = [folders; fullfile(root, "src"); fullfile(root, "tests")].'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
        end
    end
    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods
        function s = sector(tc, start, width, varargin)
            s = struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='sector_sweep', rx_ant_gain_mb=30, array_ant_pattern=tc.Beam, ...
                sector_start_deg=start, sector_width_deg=width);
            for k = 1:2:numel(varargin)
                s.(varargin{k}) = varargin{k + 1};
            end
        end
        function rev = go(tc, varargin)
            rev = string(tempname(tc.Tmp));
            mkdir(rev);
            rev = fullfile(rev, "Rev7");
            mkdir(rev);
            csd = test_part0_sector_rev1.make(varargin{:});
            part0_sim_points_rev15(1, rev, csd, table());
        end
        function stops(tc, site, id)
            rev = fullfile(string(tempname(tc.Tmp)), "Rev7");
            mkdir(rev);
            tc.verifyError(@() part0_sim_points_rev15(1, rev, test_part0_sector_rev1.make(site), table()), "agg:Part0Failed");
            e = load(fullfile(rev, "S1", "S1_part0_error.mat")).part0_error;
            tc.verifyEqual(string(e.identifier), id, e.message);
        end
    end
    methods (Static)
        function csd = make(varargin)
            % test_part0_grid_site_rev1's site, with the optional columns blank
            % unless a site fills them in
            names = ["array_ant_pattern", "sector_start_deg", "sector_width_deg", "limit_rule", "rx_loss_dB", "rx_nf"];
            blank = {[], [], NaN, '', missing, NaN};
            extra = cell(nargin, numel(names));
            for k = 1:nargin
                for m = 1:numel(names)
                    extra{k, m} = blank{m};
                    if isfield(varargin{k}, names(m))
                        extra{k, m} = varargin{k}.(names(m));
                        varargin{k} = rmfield(varargin{k}, names(m));
                    end
                end
            end
            csd = [test_part0_grid_site_rev1.rows(varargin{:}), [cellstr(names); extra]];
        end
        function v = value(rev, label, name)
            v = load(fullfile(rev, label, label + "_" + name + ".mat")).(name);
        end
        function v = need_at(rev, label, az)
            % Required path loss at an azimuth that must be in the table
            t = load(fullfile(rev, label, label + "_azi_required_pathloss.mat")).azi_required_pathloss;
            k = find(abs(t(:, 1) - az) < 1e-9);
            assert(isscalar(k), "%g degrees is in the table %d times.", az, numel(k));
            v = t(k, 2);
        end
    end

    methods (Test)
        function sector_by_hand(tc)
            % 300 degrees through 15. Limit: -138.7 + 0 + 20 - 6 - 30 = -154.7 dBm,
            % and ceil(65 + 154.7) = 220 dB inside. 5 degrees out: 20 dB less.
            % 10 out: a null, but the 5 dBi lobe reaches it: 25 dB less
            rev = tc.go(tc.sector(300, 75));
            for c = [300 0 15 340 295 20 290 25; 220 220 220 220 200 200 195 195]
                tc.verifyEqual(tc.need_at(rev, "S1", c(1)), c(2), "azimuth " + c(1), AbsTol=1e-9);
            end
            tc.verifyEqual(tc.value(rev, "S1", "dpa_threshold"), -154.7, AbsTol=1e-9);
        end

        function full_sweep_is_flat_gain(tc)
            rev = tc.go(tc.sector(200, 360), tc.Flat);
            for name = ["dpa_threshold", "azi_required_pathloss", "custom_antenna_pattern", "sim_array_list_bs", "site_spacing"]
                tc.verifyEqual(tc.value(rev, "S1", name), tc.value(rev, "S2", name), name);
            end
        end

        function fractional_edges_are_exact(tc)
            % 10.5 to 12.5: both edges and the middle have the peak, and there
            % is a radial on the start. A whole-degree table would see 29.x dBi
            rev = tc.go(tc.sector(10.5, 2));
            for az = [10.5 11.5 12.5]
                tc.verifyEqual(tc.need_at(rev, "S1", az), 220, AbsTol=1e-9);
            end
            tc.verifyEqual(tc.need_at(rev, "S1", 7.5), 208, AbsTol=1e-9);         % 3 out: 12 dB less
            bs = tc.value(rev, "S1", "sim_array_list_bs");
            az = azimuth(38.5, -98.5, bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
            tc.verifyLessThan(min(abs(az - 10.5)), 1e-6);
        end

        function several_receive_points(tc)
            pts = [38.5 -98.5 10; 38.6 -98.4 10];
            rev = tc.go(tc.sector(300, 75, "base_protection_pts", pts, "base_polygon", pts(:, 1:2)));
            tc.verifyEqual(tc.need_at(rev, "S1", 0), 220);
            tc.verifyNotEmpty(tc.value(rev, "S1", "sim_array_list_bs"));
        end

        function tabulated_turns_with_the_aim(tc)
            % 20 dBi at the aim (90 degrees), 0 dBi at 120.25 clockwise from it,
            % -10 behind that. Limit: -138.7 + 20 - 6 - 20 = -144.7; ceil 210
            s = struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='tabulated', rx_ant_gain_mb=20, gs_azimuth=90, ...
                array_ant_pattern=[0 20; 120.25 0; 200 -10; 360 20]);
            rev = tc.go(s);
            tc.verifyEqual(tc.need_at(rev, "S1", 90), 210, AbsTol=1e-9);
            tc.verifyEqual(tc.need_at(rev, "S1", 210.25), 190, AbsTol=1e-9);
            tc.verifyEqual(tc.need_at(rev, "S1", 290), 180, AbsTol=1e-9);
            tc.verifyEqual(tc.need_at(rev, "S1", 10), 195, AbsTol=1e-9);          % 280 from the aim: halfway from -10 to 20
        end

        function exact_limit_through_part_0(tc)
            % kTB in 1 MHz at 290 K is -113.975187196 dBm. + 4 (noise figure) - 6
            % + 2 (loss) - 30 = -143.975187196. Not rounded: 65 + 143.975187196
            s = tc.Flat;
            s.Noise_TempK = 290;
            s.limit_rule = 'exact';
            s.rx_nf = 4;
            s.rx_loss_dB = 2;
            old = rmfield(s, ["limit_rule", "rx_loss_dB"]);                       % a noise figure alone does nothing
            rev = tc.go(s, old);
            tc.verifyEqual(tc.value(rev, "S1", "dpa_threshold"), -143.975187196, AbsTol=1e-8);
            azi = tc.value(rev, "S1", "azi_required_pathloss");
            tc.verifyEqual(azi(:, 2), repmat(208.975187196, 361, 1), AbsTol=1e-8);
            tc.verifyEqual(tc.need_at(rev, "S2", 90), 216);                       % ceil(65 + 138.7 - 24.62 + 6 + 30)
        end

        function edges_off_the_tenth_degree_grid(tc)
            % 10.53 to 12.54, between the table's 0.1 degree steps
            rev = tc.go(tc.sector(10.53, 2.01, "array_ant_pattern", [0 30; 5 10; 180 10]));
            t = tc.value(rev, "S1", "azi_required_pathloss");
            look = @(a) t(p2_nearest_azimuth_rev1(t(:, 1), a), 2);
            tc.verifyEqual(look([12.54; 5.53; 17.54]), [220; 200; 200], AbsTol=1e-9);
            tc.verifyEqual(look(8.13), 220 - 4*2.4, AbsTol=0.2);          % 2.4 degrees out at 4 dB a degree
        end

        function a_table_has_a_line_on_every_lobe(tc)
            % RT-401: the lines started on gs_azimuth, and thinning took out the
            % ones near the receiver elsewhere. Peak at 45.5, a second lobe at
            % 200.5, aim 0. Both have a point 1 km out, the closest there is
            q = (0:0.1:360).';
            g = max([30 - 12*((q - 45.5)/2).^2, 25 - 12*((q - 200.5)/2).^2, 0*q], [], 2);
            rev = tc.go(struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='tabulated', rx_ant_gain_mb=30, gs_azimuth=0, ...
                array_ant_pattern=[q g], grid_spacing=1));
            bs = tc.value(rev, "S1", "sim_array_list_bs");
            [r, az] = distance(38.5, -98.5, bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
            for lobe = [45.5 200.5]
                tc.verifyEqual(min([r(abs(az - lobe) < 1e-6); Inf]), 1, AbsTol=0.01);
            end
        end

        function part_2_reads_the_peak_on_its_line(tc)
            % RT-403: a fixed beam at 45.5 that falls 12 dB in the first degree.
            % -154.7 dBm, and ceil(65 + 154.7) = 220 dB. On a sphere, the line
            % reads as 45.6 degrees: 218.8 dB
            rev = tc.go(tc.sector(45.5, 0, "array_ant_pattern", [0 30; 1 18; 180 18]));
            bs = tc.value(rev, "S1", "sim_array_list_bs");
            on = abs(azimuth(38.5, -98.5, bs(:, 1), bs(:, 2), wgs84Ellipsoid("km")) - 45.5) < 1e-6;
            t = tc.value(rev, "S1", "azi_required_pathloss");
            margin = @(varargin) p2_margin_rev1(t, [38.5 -98.5], bs(on, :), zeros(nnz(on), 1), ones(nnz(on), 1), varargin{:}).margin_db;
            tc.verifyEqual(margin(true), repmat(220, nnz(on), 1), AbsTol=1e-6);
            tc.verifyEqual(margin(), repmat(218.8, nnz(on), 1), AbsTol=1e-6);      % the older patterns' rule, kept
        end

        function one_beam_two_ways_through_part_2(tc)
            % The same 1 degree beam at 45 degrees: a table aimed at it, a table
            % aimed north, and a fixed sector. Same zone, and one that reaches
            % as far as the peak allows. The kept points are worked out again
            % here from Part 1's loss
            tc.assumeTrue(isfolder(getenv("MATLAB_ITM_TERRAIN_DIR")), "Set MATLAB_ITM_TERRAIN_DIR.");
            q = (0:0.1:360).';
            shape = @(x) max(30 - 12*x.^2, 0);
            x = abs(mod(q + 180, 360) - 180);
            s = struct(TF_Custom_Ant_Pattern=1, rx_ant_gain_mb=30, grid_spacing=1, sim_radius_km=20, FreqMHz=7200, Noise_TempK=290, ...
                bs_eirp_reductions=5, limit_rule='exact', rx_nf=3, rx_loss_dB=1);
            a = s; a.Antenna_Pattern_Str = 'tabulated'; a.gs_azimuth = 45; a.array_ant_pattern = [q, shape(x)];
            b = a; b.gs_azimuth = 0; b.array_ant_pattern = [q, shape(abs(q - 45))];
            c = s; c.Antenna_Pattern_Str = 'sector_sweep'; c.sector_start_deg = 45; c.sector_width_deg = 0;
            c.array_ant_pattern = [(0:0.1:180).', shape((0:0.1:180).')];
            csd = tc.make(a, b, c);
            rev = fullfile(tc.Tmp, "Rev7");
            mkdir(rev);
            part0_sim_points_rev15(1, rev, csd, table());
            reliability = 50;
            save(fullfile(rev, "reliability.mat"), "reliability");
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 0, 0, 0)
            part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(1, rev, csd, 0, 0)
            z = cell(1, 3);
            for k = 1:3
                z{k} = load(fullfile(rev, "S" + k, "S" + k + "_ITM_7_zones.mat")).zones;
                bs = tc.value(rev, "S" + k, "sim_array_list_bs");
                [~, az] = distance(38.5, -98.5, bs(:, 1), bs(:, 2), wgs84Ellipsoid("km"));
                off = abs(mod(az - 45 + 180, 360) - 180);
                % -113.975187 + 3 - 6 + 1 - 30 = -145.975187 dBm, so 150.975187 dB at the peak
                need = 150.975187196 - 30 + shape(off);
                loss = load(fullfile(rev, "S" + k, "ITM_pathloss_1_7_S" + k + ".mat")).pathloss;
                clear_cut = abs(need - loss) > 1;                         % the table's steps are 0.1 degree
                kept = z{k}.n_kept;
                tc.verifyGreaterThanOrEqual(kept, nnz(need >= loss & clear_cut));
                tc.verifyLessThanOrEqual(kept, nnz(need >= loss | ~clear_cut));
                tc.verifyGreaterThan(z{k}.max_knn_km, 3);
            end
            tc.verifyEqual(z{2}.n_kept, z{1}.n_kept);
            tc.verifyEqual(z{2}.radial{1}, z{1}.radial{1}, AbsTol=1e-9);
            tc.verifyEqual(z{3}.max_knn_km, z{1}.max_knn_km);
        end

        function odd_rows_from_before(tc)
            % RT-406: a repeated Antenna_Pattern_Str column ran before, so it runs
            rev = fullfile(tc.Tmp, "Rev7");
            mkdir(rev);
            r = part0_sim_points_rev15(1, rev, [test_part0_grid_site_rev1.rows(struct()), {'Antenna_Pattern_Str'; ''}], table());
            tc.verifyEqual(r.status, "computed");
            % RT-402: a near miss of a new name stops before any site is touched
            csd = [test_part0_grid_site_rev1.rows(tc.Flat), {'rx_loss_db'; 5}];
            tc.verifyError(@() part0_sim_points_rev15(1, rev, csd, table()), "single_entry:OptionName");
        end

        function mistakes_stop(tc)
            id = "p2p:Part0Pattern";
            tc.stops(tc.sector([], 75), id);
            tc.stops(tc.sector(300, NaN), id);
            tc.stops(tc.sector(300, 75, "TF_Custom_Ant_Pattern", 0), id);
            tc.stops(tc.sector(300, 75, "rx_ant_gain_mb", 29), id);               % the peak is 30
            tc.stops(tc.sector(300, 75, "array_ant_pattern", []), id);
            tc.stops(tc.sector(300, 75, "array_ant_pattern", [0 30; 90 0]), id);  % ends at 90 degrees
            tc.stops(tc.sector(300, 75, "Antenna_Pattern_Str", 'flat_gain'), id); % a sector that nothing would use
            tc.stops(tc.sector(-60, 75), "single_entry:SectorGain");
            t = struct(TF_Custom_Ant_Pattern=1, Antenna_Pattern_Str='tabulated', rx_ant_gain_mb=20, array_ant_pattern=[0 20; 360 19]);
            tc.stops(t, id);                                                      % 0 and 360 differ
            t.array_ant_pattern = [0 20; 10 0; 350 0; 360 20];
            t.gs_azimuth = '5';                                                   % RT-404: read as 53 degrees
            tc.stops(t, id);
            s = tc.Flat;
            s.rx_loss_dB = 2;
            tc.stops(s, "single_entry:RxLimit");
        end

        function blank_pattern_name_is_an_older_row(tc)
            % The first version stopped here (caught by the frozen results)
            for blank = {'', [], NaN, missing, ""}
                rev = tc.go(struct(Antenna_Pattern_Str=blank{1}));
                tc.verifyEqual(tc.need_at(rev, "S1", 90), 180);
            end
            % The other modes get past the check too, to the next one: no tower pattern file
            rev = fullfile(tc.Tmp, "Rev7");
            mkdir(rev);
            csd = [tc.make(struct(Antenna_Pattern_Str=[])), {'tx_source'; 'base_stations'}];
            tc.verifyError(@() part0_sim_points_rev15(1, rev, csd, table()), "MATLAB:load:couldNotReadFile");
        end

        function other_modes_refuse_them(tc)
            rev = fullfile(tc.Tmp, "Rev7");
            mkdir(rev);
            loss = tc.Flat;
            loss.rx_loss_dB = 2;
            rule = tc.Flat;
            rule.limit_rule = 'exact';
            start = tc.Flat;
            start.sector_start_deg = 10;
            for site = {tc.sector(300, 75), loss, rule, start, struct(Antenna_Pattern_Str='tabulated')}
                csd = [tc.make(site{1}), {'tx_source'; 'base_stations'}];
                tc.verifyError(@() part0_sim_points_rev15(1, rev, csd, table()), "agg:Part0NotSupported");
            end
        end
    end
end
