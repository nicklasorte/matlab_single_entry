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
            for site = {tc.sector(300, 75), loss, struct(Antenna_Pattern_Str='tabulated')}
                csd = [tc.make(site{1}), {'tx_source'; 'base_stations'}];
                tc.verifyError(@() part0_sim_points_rev15(1, rev, csd, table()), "agg:Part0NotSupported");
            end
        end
    end
end
