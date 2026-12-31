classdef test_part6_rev1 < matlab.unittest.TestCase
    %TEST_PART6_REV1 Part 6: channels that each receiver blocks, and free channels in each PEA.
    %   Made-up receivers, areas, and path loss. No ITM, terrain, or link data.
    %   Laydown: sim points at 1 to 30 km from the receive point, at every half
    %   degree (0.5, 1.5, ...), so each whole degree has points. Path loss is
    %   120 + 3r dB and the required path loss is 150 dB, so the margin is 30 - 3r dB:
    %   the whole band keeps r <= 10 km, and an offset of x dB keeps r <= (30 - x)/3.
    %   Receivers: L1_A hears 7200 MHz and L1_B hears 7410 MHz, both 30 MHz wide, at the
    %   same place.
    %   PEAs: "Near" holds the receivers and ends 9.5 km east of them. "East" starts there.
    %   "Far" is 5 degrees away. Tracts: T1 3 km northeast (100 people, Near, UA1),
    %   T2 9.3 km west (20, Near, UA2), T3 20 km east (5, East), T4 (50, Far).
    %   Run with: runtests('test_part6_rev1')

    properties (Constant)
        Rx = [38.5 -98.5 30]
        Sim = 41
        Edges = 7125 + 25*((0:10).' + [0 1])
        Flat = [-Inf 7095 -40; 7095 7105 -30; 7105 7420 -13; 7420 7430 -30; 7430 Inf -40]
    end

    properties
        Tmp
        O
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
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
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            tc.O = p6_run_options_rev1(tc.Tmp);                  % no run_inputs.mat: the pipeline's defaults
        end
    end

    methods
        function f = run_fdr(tc, freq, bw)
            % The run's own FDR, as p2p_cell_sim_data_rev1 calculates it
            o = tc.O;
            [x, y] = oobe_eirp_mask_rev1([], o.tx_bw_mhz, o.tx_center_mhz, o.cond_pwr_dbm, o.oobe_seg);
            [off, att] = fdr_mask_from_psd_rev1(x, y);
            f = p2p_channel_fdr_rev1([], off, att, o.rx_if_norm, o.rx_loss_db, bw, freq, o.tx_center_mhz, ...
                tx_slope_db_dec=o.tx_slope_db_dec, rx_slope_db_dec=o.rx_slope_db_dec);
        end

        function R = receivers(tc, freq, bw)
            n = size(freq, 1);
            R = table(bw, tc.run_fdr(freq, bw), repmat(42.5 + 10*log10(275), n, 1), freq, ...
                VariableNames=["rx_if_bw_mhz", "fdr_dB", "bs_eirp_reductions", "freq_all"]);
        end

        function [bs, r] = points(tc)
            [az, r] = meshgrid(0.5:1:359.5, 1:30);
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg(r(:)), az(:));
            bs = [la, lo, repmat(25, numel(la), 1)];
            r = r(:);
        end

        function rev = make_rev(tc, sim, listed, done, clutter, freq, less_loss, side_db)
            % Rev folder with part 0 and 1 files for the receivers in done. freq: each
            % end's frequencies (n by F). less_loss: dB off each end's path loss.
            % side_db: required path loss is this much lower from 180 to 359 degrees
            if nargin < 5, clutter = 0; end
            if nargin < 6, freq = [7200; 7410]; end
            if nargin < 7, less_loss = [0; 0]; end
            if nargin < 8, side_db = 0; end
            rev = fullfile(tc.Tmp, "Rev" + sim);
            mkdir(rev);
            label = ["L1_A"; "L1_B"];
            fdr = tc.run_fdr(freq, [30; 30]);
            names = {'data_label1', 'latitude', 'longitude', 'rx_if_bw_mhz', 'fdr_dB', 'bs_eirp_reductions', 'FreqMHz', ...
                'gmf_freq_all_mhz', 'reliability', 'confidence', 'Tpol', 'grid_spacing', 'mitigation_dB', 'tx_height_m', ...
                'sim_scale_factor', 'tf_clutter', 'max_itm_dist_km', 'base_protection_pts'};
            cell_sim_data = names;
            [bs, r] = tc.points();
            for k = find(ismember(label, listed)).'
                row = {char(label(k)), tc.Rx(1), tc.Rx(2), 30, fdr(k), 42.5 + 10*log10(275), 7125, char(strjoin(compose("%g", freq(k, isfinite(freq(k, :)))), " ")), [50 20], 50, 1, 1, ...
                    [0 10], 25, 2, clutter, 500, tc.Rx};
                cell_sim_data(end + 1, :) = row; %#ok<AGROW>
                if ~ismember(label(k), done)
                    continue
                end
                f = fullfile(rev, label(k));
                mkdir(f);
                sim_inputs = location_sim_inputs_rev2(1, row, names.', struct());
                part0_row = row;
                save(fullfile(f, label(k) + "_sim_inputs.mat"), "sim_inputs", "part0_row");
                sim_array_list_bs = [bs, repmat(66.9, numel(r), 1), (1:numel(r)).'];
                save(fullfile(f, label(k) + "_sim_array_list_bs.mat"), "sim_array_list_bs");
                base_protection_pts = tc.Rx;
                save(fullfile(f, label(k) + "_base_protection_pts.mat"), "base_protection_pts");
                azi_required_pathloss = [(0:359).', repmat([150 100], 360, 1)];
                azi_required_pathloss(181:end, 2) = 150 - side_db;
                save(fullfile(f, label(k) + "_azi_required_pathloss.mat"), "azi_required_pathloss");
                part1_digest = "d" + k;
                pathloss = 120 + 3*r + [0 6] - less_loss(k);                    % 20% reliability is 6 dB more
                prop_mode = ones(numel(r), 1);
                clutter_loss = repmat(6, numel(r), 2);
                save(fullfile(f, "ITM_pathloss_1_" + sim + "_" + label(k) + ".mat"), "pathloss", "part1_digest");
                save(fullfile(f, "ITM_prop_mode_1_" + sim + "_" + label(k) + ".mat"), "prop_mode", "part1_digest");
                save(fullfile(f, "P2108_clutter_loss_1_" + sim + "_" + label(k) + ".mat"), "clutter_loss", "part1_digest");
                part1_inputs = struct(digest=part1_digest);
                save(fullfile(f, label(k) + "_ITM_" + sim + "_part1_inputs.mat"), "part1_inputs");
                comp_list = NaN(1);
                save(fullfile(f, label(k) + "_ITM_" + sim + "_dll_status.mat"), "comp_list");
            end
            save(fullfile(rev, "cell_sim_data.mat"), "cell_sim_data");
        end

        function c = census(tc)
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), km2deg([3 9.3 20]).', [45; 270; 90]);
            geo = [1; 2; 3; 4];
            pop = [100; 20; 5; 50];
            tracts = [geo, [la; 38.5], [lo; -93.5], pop, [1; 2; NaN; NaN], [1; 1; 2; 3], zeros(4, 1)];
            [~, east] = reckon(tc.Rx(1), tc.Rx(2), km2deg(9.5), 90);
            box = @(w, e) [38 w; 38 e; 39 e; 39 w; 38 w; NaN NaN];
            pea = cell(3, 10);
            pea(:, 1) = {'Near'; 'East'; 'Far'};
            pea(:, 2) = {1; 2; 3};
            pea(:, 3) = {box(-99, east); box(east, -97); box(-94, -93)};
            pea(:, 4) = {120; 5; 50};
            pea(:, 6) = {geo(1:2); geo(3); geo(4)};
            ua = cell(2, 14);
            ua(:, 1) = {'Ua1'; 'Ua2'};
            ua(:, 2) = {11; 12};
            ua(:, 4) = {100; 20};
            ua(:, 6) = {geo(1); geo(2)};
            ua(:, 14) = {90; 30};
            c = struct(tracts=tracts, ua={ua}, pea={pea});
        end

        function t = links(~)
            t = table(["L1"; "L2"], ["DOI  1"; "DOI 3"], ["DOI  2"; "DOI 4"], [38.5; 40], [-98.5; -90], [38.5; 40.1], [-98.5; -90.1], [7410; 7600], ...
                [7200; 7300], VariableNames=["Study LINK ID", "A_SITE_Serial Number", "B_SITE_Serial Number", "A_LAT_WGS84", "A_LON_WGS84", ...
                "B_LAT_WGS84", "B_LON_WGS84", "A_Original Freq1", "B_Original Freq1"]);
        end

        function q = part6(tc, rev, varargin) %#ok<STOUT>
            a = [{"reliability", 50, "mitigation_dB", 0, "tf_plot", false, "census", tc.census(), "zone_type", "radial"}, varargin]; %#ok<NASGU>
            [~] = evalc("q = part6_channel_zones_rev1([], rev, tc.links(), a{:});");
        end
    end

    methods (Test)
        function example_offsets(tc)
            % 30 MHz at 7200: channels 3 and 4 each cover 15 of its 30 MHz, so each
            % puts 10log10(30/15) = 3.01 dB less into it than the whole band
            R = tc.receivers(7200, 30);
            r = p6_channel_offsets_rev1([], R, tc.Edges, tc.Flat, tc.O);
            tc.verifyEqual(r.offset_dB([3 4]), [3.01 3.01], AbsTol=0.05);
            tc.verifyEqual(find(r.overlaps), [3 4]);
            tc.verifyEqual(r.offset_dB(2), r.offset_dB(5), AbsTol=0.01);   % the same distance on each side
            % Next and far channels by a plain sum over frequency, 0.01 MHz steps
            f = 7000:0.01:7500;
            % (the curves are straight lines in dB against the log of the offset)
            rx = interp1(log([1e-3, fliplr(tc.O.rx_if_norm(1:end - 1))*30, 1e4]), [0, fliplr(tc.O.rx_loss_db(1:end - 1)), 400], log(max(abs(f - 7200), 1e-3)));
            gain = @(d) 6.4 + 10*log10(6) + 10*log10(1 + 63*interp1([0 0.5 1 1.5 2.5 1e3], [1 1 0.125 0.063 0 0], d/25));
            peak = 37.5 + 10*log10(128) - 20 + gain(0);
            whole = sum(10.^(-rx/10) .* (f >= 7125 & f <= 7400));
            for c = [2 6 9]
                d = abs(f - mean(tc.Edges(c, :)));
                level = (-13 + gain(d) - peak) .* (d > 12.5);
                tc.verifyEqual(r.offset_dB(c), 10*log10(whole/sum(10.^((level - rx)/10))), "AbsTol", 0.15, "channel " + c);
            end
            % 45 dB down in the band: every other channel is 45 dB, less what the
            % channel itself puts through the receiver's skirt (under 0.2 dB)
            r = p6_channel_offsets_rev1([], R, tc.Edges, tc.Flat, tc.O, down_dB=45);
            tc.verifyEqual(r.offset_dB([1 2 5:11]), repmat(45, 1, 9), AbsTol=0.2);
            % 20 dB down: leakage over the whole band doesn't change the channel's own EIRP
            r = p6_channel_offsets_rev1([], R, tc.Edges, tc.Flat, tc.O, down_dB=20);
            tc.verifyEqual(r.offset_dB, [20 20 3 3 repmat(20, 1, 7)], AbsTol=0.05);
        end

        function whole_band_as_one_channel(tc)
            % One 275 MHz channel with the run's limits is the run: no offset
            R = tc.receivers([7200; 7390; 7410], [30; 40; 10]);
            r = p6_channel_offsets_rev1([], R, [7125 7400], tc.Flat, tc.O);
            tc.verifyEqual(r.offset_dB, zeros(3, 1), AbsTol=0.01);
        end

        function channels_add_up(tc)
            % In band, the 11 channels' powers add up to the whole band's, for one frequency
            R = tc.receivers([7180; 7212.5; 7262.5; 7333], [30; 10; 60; 20]);
            r = p6_channel_offsets_rev1([], R, tc.Edges, tc.Flat, tc.O);
            tc.verifyEqual(10*log10(sum(10.^(-r.offset_dB/10), 2)), zeros(4, 1), AbsTol=0.1);
            % With two frequencies, each channel takes the worse one, so it's no sum:
            % 7180 and 7300 block both of their channels
            r = p6_channel_offsets_rev1([], tc.receivers([7187.5 7312.5], 20), tc.Edges, tc.Flat, tc.O);
            tc.verifyEqual(find(r.offset_dB < 1), [3 8]);
            tc.verifyEqual(find(r.overlaps), [3 8]);
        end

        function above_the_band(tc)
            % A receiver at 7410 uses the limits above each channel. 7395-7425 overlaps channel 11
            r = p6_channel_offsets_rev1([], tc.receivers(7410, 30), tc.Edges, tc.Flat, tc.O);
            tc.verifyEqual(find(r.overlaps), 11);
            tc.verifyTrue(all(r.offset_dB >= 0));
            [~, best] = min(r.offset_dB);
            tc.verifyEqual(best, 11);
            % 10 MHz wide at 7445, the run is at -40 dBm/MHz there. The 45 dB case is only for
            % the band, so it changes nothing here that the receiver's skirt can't see
            R = tc.receivers([7445; 7410], [10; 30]);
            a = p6_channel_offsets_rev1([], R, tc.Edges, tc.Flat, tc.O);
            b = p6_channel_offsets_rev1([], R, tc.Edges, tc.Flat, tc.O, down_dB=45);
            tc.verifyTrue(all(b.offset_dB >= 0, "all"));
            tc.verifyEqual(b.offset_dB(1, 1:6), a.offset_dB(1, 1:6), AbsTol=1);
        end

        function wrong_options_stop(tc)
            R = tc.receivers(7200, 30);
            o = tc.O;
            o.rx_loss_db(end - 2) = 5;                           % another selectivity than the run's
            tc.verifyError(@() p6_channel_offsets_rev1([], R, tc.Edges, tc.Flat, o), "p2p:Part6Inputs");
            o = tc.O;
            o.tx_eirp_dbm_mhz = 45;
            tc.verifyError(@() p6_channel_offsets_rev1([], R, tc.Edges, tc.Flat, o), "p2p:Part6Inputs");
            % Limits above the channel's own level: more power than the run, so stop
            tc.verifyError(@() p6_channel_offsets_rev1([], R, tc.Edges, [-Inf Inf 60], tc.O), "p2p:Part6Inputs");
        end

        function options_come_from_the_run(tc)
            run_inputs = struct(cell_sim_data=struct(rx_slope_db_dec=-70, grid_spacing=2));
            save(fullfile(tc.Tmp, "run_inputs.mat"), "run_inputs");
            o = p6_run_options_rev1(tc.Tmp);
            tc.verifyEqual(o.rx_slope_db_dec, -70);
            tc.verifyEqual(o.tx_slope_db_dec, -60);
            other = fullfile(tc.Tmp, "other");
            mkdir(other);
            tc.verifyError(@() p6_run_options_rev1([tc.Tmp; other]), "p2p:Part6Inputs");
            run_inputs.cell_sim_data.fdr_dB = 0;
            save(fullfile(tc.Tmp, "run_inputs.mat"), "run_inputs");
            tc.verifyError(@() p6_run_options_rev1(tc.Tmp), "p2p:Part6Inputs");
            % The defaults here are the pipeline's: a file, not a copy, would be better,
            % so check them against the source
            src = string(fileread(which("p2p_cell_sim_data_rev1.m")));
            for name = ["tx_bw_mhz", "tx_center_mhz", "cond_pwr_dbm", "oobe_seg", "tx_eirp_dbm_mhz", "rx_if_norm", "rx_loss_db", "tx_slope_db_dec", "rx_slope_db_dec"]
                x = regexp(src, "opts\." + name + " \([^)]*\) double = ([^%\n]+)", "tokens", "once");
                tc.verifyEqual(tc.O.(name), eval(x), name);
            end
        end

        function zones_equal_part2(tc)
            % The radial zone for each offset is p2_zones_rev2's for that mitigation
            s = RandStream("mrg32k3a", Seed=6);
            az = 360*rand(s, 3000, 1);
            [la, lo] = reckon(38.5, -98.5, km2deg(1 + 60*rand(s, 3000, 1)), az);
            m = 40*rand(s, 3000, 1) - 5;
            offs = [0 3 12.5 30 34.9];
            z = p2_radial_zones_rev1([38.5 -98.5], [la lo], m, offs, 1);
            for k = 1:numel(offs)
                p = p2_zones_rev2([la lo], [38.5 -98.5], m, m, offs(k), [(0:359).', repmat([150 100], 360, 1)], 1);
                tc.verifyEqual(z.n_kept(k), p.n_kept);
                tc.verifyEqual(z.reach_km(k), p.max_knn_km);
                tc.verifyEqual(z.polygon{k}, p.radial, AbsTol=1e-9);
                tc.verifyEqual(z.filled(k), p.radial_filled);
            end
        end

        function free_spectrum_by_hand(tc)
            % Five 20 MHz channels from 100. Area 1: channels 1, 3, 4 free, 60 MHz,
            % widest 40 (3 and 4). Area 2: none. Area 3: all, 100 and 100.
            e = 100 + 20*((0:4).' + [0 1]);
            free = logical([1 0 1 1 0; 0 0 0 0 0; 1 1 1 1 1]);
            [m, w] = p6_free_spectrum_rev1(free, e, [100 200; 100 150]);
            tc.verifyEqual(m, [60 30; 0 0; 100 50]);             % 100-150: area 1 has 100-120 and 140-150
            tc.verifyEqual(w, [40; 0; 100]);
            % Overlapping 40 MHz carriers at 100, 120, and 140: the first two free is 100-160
            [m, w] = p6_free_spectrum_rev1(logical([1 1 0]), [100 140; 120 160; 140 180], [100 200]);
            tc.verifyEqual([m w], [60 60]);
        end

        function channels_and_areas(tc)
            % L1_A only. Whole band: r <= 10 km, so it meets Near and East, T1 and T2.
            % Channels 3 and 4: (30 - 3.01)/3 = 8.997, so 8 km (9 if a distance rounds
            % up), which meets Near only and holds T1 only. Other channels keep no point.
            q = tc.part6(tc.make_rev(tc.Sim, "L1_A", "L1_A"));
            tc.verifyEqual([q.name], ["limits", "down_45dB"]);
            a = q(1);
            r = a.receiver_channels;
            tc.verifyEqual(r.channel, (1:11).');
            tc.verifyEqual(r.points_kept, 360*8*(ismember(1:11, [3 4]).'));
            tc.verifyTrue(all(ismember(r.reach_km([3 4]), [8 9])));
            tc.verifyEqual(r.people_in_zone, 100*ismember(1:11, [3 4]).');
            tc.verifyEqual(r.status([3 4]), ["blocks"; "blocks"]);
            tc.verifyFalse(any(r.status([1 2 5:11]) == "blocks"));
            tc.verifyEqual(r.gmf_number_heard(1), "DOI 2");
            tc.verifyTrue(all(r.low_confidence([3 4])));
            p = a.pea_channels;
            tc.verifyEqual(p.channel(~p.free & p.pea_name == "Near"), [3; 4]);
            tc.verifyTrue(all(p.free(p.pea_name ~= "Near")));
            tc.verifyEqual(p.gmf_numbers(3), "DOI 1; DOI 2");
            tc.verifyEqual(p.links_blocking(1:4), [0; 0; 1; 1]);
            u = a.urban_area_channels;
            tc.verifyEqual(u.channel(~u.free & u.ua_name == "Ua1"), [3; 4]);
            tc.verifyTrue(all(u.free(u.ua_name == "Ua2")));
            % Near: 9 free channels, 225 MHz. 7125-7175 and 7225-7400: widest 175.
            % 7125-7250 has 50 + 25 = 75 of it, and 7250-7400 has 150.
            f = a.pea_free_spectrum;
            tc.verifyEqual(f.pea_name, ["Near"; "Far"; "East"]);  % by population
            tc.verifyEqual(f{1, ["free_channels", "free_mhz", "free_mhz_7125_7250", "free_mhz_7250_7400", "widest_free_mhz"]}, [9 225 75 150 175]);
            tc.verifyEqual(f.free_mhz(2:3), [275; 275]);
            s = a.channel_summary;
            tc.verifyEqual(s.channel, (0:11).');
            tc.verifyEqual(s.peas_free([1 4 2]), [1; 2; 3]);      % whole band, channel 3, channel 1
            tc.verifyEqual(s.percent_people_outside([1 4 2]), 100*[55; 75; 175]/175, AbsTol=1e-9);
            tc.verifyEqual(s.receivers_blocking([1 4 2]), [1; 1; 0]);
            % People weighted: (225*120 + 275*55)/175
            tc.verifyEqual(a.summary.mean_free_mhz_by_population, (225*120 + 275*55)/175, AbsTol=1e-9);
            tc.verifyEqual(a.summary.peas_with_a_free_channel, 3);
            % L1_B and L2_A (hears 7300) hear... only L2_A is in band and not in the run
            tc.verifyEqual([a.summary.in_band_receivers, a.summary.in_band_receivers_without_zone], [2 1]);
            % 45 dB down: 150 - 45 = 105 dB, free space alone clears that at 0.6 km
            tc.verifyEqual(q(2).receiver_channels.status(8), "close-in check");
            tc.verifyEqual(q(2).pea_free_spectrum.close_in_receivers, [1; 0; 0]);
            % Files
            back = readtable(fullfile(a.folder, "pea_free_spectrum.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(back.free_mhz, f.free_mhz);
            tc.verifyEqual(sheetnames(fullfile(a.folder, "channel_lists.xlsx")), ...
                ["Summary"; "Free MHz by PEA"; "Channels"; "Blocked PEA channels"; "Receivers"]);
        end

        function urban_areas_by_boundary(tc)
            % The urban areas here have the PEAs' boundaries, so every channel has the same
            % free flags and links as the PEAs. By center, there are only the two with a tract
            rev = tc.make_rev(3, ["L1_A"; "L1_B"], ["L1_A"; "L1_B"]);
            c = tc.census();
            c.ua_boundary = [{'Ua1'; 'Ua2'; 'Ua3'}, {11; 12; 13}, c.pea(:, 3), c.pea(:, 4)];
            q = tc.part6(rev, "census", c, "ua_test", "boundary");
            p = tc.part6(rev);
            for k = 1:numel(q)
                u = q(k).urban_area_channels;
                tc.verifyEqual(u{:, 4:end}, q(k).pea_channels{:, 4:end});
                tc.verifyEqual(unique(u.ua_number), [11; 12; 13]);
                tc.verifyEqual(unique(p(k).urban_area_channels.ua_number), [11; 12]);
                tc.verifyEqual(q(k).pea_channels, p(k).pea_channels);
            end
            tc.verifyTrue(any(q(1).urban_area_channels.free == 0) && any(q(1).urban_area_channels.free));
        end

        function leakage_and_overlap(tc)
            % 20 dB down: other channels keep r <= (30 - 20)/3 = 3.3 km (3 rings), so Near has no
            % free channel, but by overlap only it still has 9
            q = tc.part6(tc.make_rev(tc.Sim, "L1_A", "L1_A"), "compare_dB", 20);
            f = q(2).pea_free_spectrum;
            tc.verifyEqual(f{1, ["free_channels", "free_mhz_overlap_only", "widest_free_mhz_overlap_only"]}, [0 225 175]);
            tc.verifyEqual(q(2).summary.peas_with_no_free_channel, 1);
            tc.verifyEqual(q(2).summary.peas_with_a_free_channel_overlap_only, 3);
            tc.verifyTrue(all(q(2).receiver_channels.points_kept([1 2 5:11]) == 360*3));
        end

        function out_of_band_receivers(tc)
            % L1_B hears 7410 only. It blocks channel 11 by overlap; the in-band-only
            % columns leave it out
            q = tc.part6(tc.make_rev(tc.Sim, "L1_B", "L1_B"), "compare_dB", []);
            tc.verifyNumElements(q, 1);
            tc.verifyFalse(any(q.receiver_channels.hears_in_band));
            tc.verifyEqual(q.receiver_channels.status(11), "blocks");
            s = q.channel_summary;
            tc.verifyLessThan(s.peas_free(12), 3);
            tc.verifyEqual(s.peas_free_in_band_only, repmat(3, 12, 1));
            tc.verifyEqual(s.percent_people_outside_in_band_only, repmat(100, 12, 1), AbsTol=1e-9);
        end

        function reliability_mitigation_and_clutter(tc)
            % 20% has 6 dB more loss: whole band r <= 8. Mitigation 10: r <= 6.7. Channel 3
            % at 20% and 10 dB: (30 - 6 - 10 - 3.01)/3 = 3.7, so 3 km: 1080 points
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            q = tc.part6(rev, "reliability", [20 50], "mitigation_dB", [0 10], "compare_dB", []);
            tc.verifyEqual([[q.reliability].', [q.mitigation_dB].'], [20 0; 50 0; 20 10; 50 10]);
            k = arrayfun(@(s) s.receiver_channels.points_kept(3), q);
            tc.verifyEqual(k(:), 360*[6; 8; 3; 5]);              % (24-3.01)/3, (30-3.01)/3, 3.7, (20-3.01)/3
            tc.verifyError(@() tc.part6(rev, "reliability", 80), "p2p:Part6Inputs");
            % With clutter on, its 6 dB count too, as in part 2
            q = tc.part6(tc.make_rev(42, "L1_A", "L1_A", 1), "compare_dB", []);
            tc.verifyEqual(q.receiver_channels.points_kept(3), 360*6);
        end

        function several_and_unfinished_folders(tc)
            whole = tc.part6(tc.make_rev(51, ["L1_A", "L1_B"], ["L1_A", "L1_B"]));
            f1 = tc.make_rev(52, ["L1_A", "L1_B"], "L1_A");
            tc.verifyError(@() tc.part6(f1), "p2p:Step5Inputs");
            q = tc.part6(f1, "tf_finished_only", true);
            tc.verifyEqual([q(1).summary.receivers, q(1).summary.receivers_unfinished], [1 1]);
            f2 = tc.make_rev(53, "L1_B", "L1_B");
            q = tc.part6([f1; f2]);
            tc.verifyEqual(q(1).pea_channels, whole(1).pea_channels);
            tc.verifyEqual(q(1).receiver_channels, whole(1).receiver_channels);
            tc.verifyError(@() tc.part6([f1; f2; tc.make_rev(54, "L1_B", "L1_B")]), "p2p:Step5Inputs");
        end

        function settings_checked(tc)
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            tc.verifyError(@() tc.part6(rev, "channels_mhz", 300), "p2p:Part6Inputs");
            tc.verifyError(@() tc.part6(rev, "channels_mhz", [25 -50]), "p2p:Part6Inputs");
            tc.verifyError(@() tc.part6(rev, "channels_mhz", [25 25]), "p2p:Part6Inputs");
            tc.verifyError(@() tc.part6(rev, "channels_mhz", [7100 7200]), "p2p:Part6Inputs");
            tc.verifyError(@() tc.part6(rev, "out_folder", fullfile(rev, "x")), "p2p:Part6Inputs");
            % 100 MHz carriers: 7200 MHz is inside all four that start at 7125 to 7200,
            % and 7185-7215 overlaps the rest only up to 7215. The one at 7225 is free.
            e = (7125:25:7300).' + [0 100];
            q = tc.part6(rev, "channels_mhz", e, "compare_dB", []);
            tc.verifyEqual(find(q.receiver_channels.overlaps_receiver), (1:4).');
            tc.verifyEqual(q.pea_free_spectrum{1, ["free_mhz", "widest_free_mhz"]}, [175 175]);
        end

        function part4_takes_a_channel(tc)
            % Part 4's lists for channel 3's zones (Near only), and for channel 8, which
            % nobody blocks: then no PEA has a zone
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            q = tc.part6(rev, "compare_dB", []);
            to = fullfile(tc.Tmp, "one_channel");
            want = [1 2; 0 3];
            ch = [3 8];
            for k = 1:2
                z = q.zones(q.zones.channel == ch(k), :);
                [~] = evalc("o = part4_clearing_lists_rev1([], rev, tc.links(), zone_type=""radial"", reliability=50, mitigation_dB=0, census=tc.census(), zones=z, out_folder=to);");
                tc.verifyEqual([o.summary.links_to_clear_peas, o.summary.no_zone_peas], want(k, :));
            end
            tc.verifyError(@() part4_clearing_lists_rev1([], rev, tc.links(), zone_type="radial", reliability=50, mitigation_dB=0, ...
                census=tc.census(), zones=z), "p2p:Part4Inputs");
            tc.verifyError(@() part4_clearing_lists_rev1([], rev, tc.links(), zone_type="radial", reliability=[20 50], mitigation_dB=0, ...
                census=tc.census(), zones=z, out_folder=to), "p2p:Part4Inputs");
        end

        function links_by_channel(tc)
            % 20 dB down: L1_A blocks every channel in Near, but it overlaps only 3 and 4.
            % There the leakage makes the offset 10*log10(1/(0.5 + 0.005)) = 2.97 dB, not 3.01,
            % so (30 - 2.97)/3 = 9.01 keeps the 9 km ring too, and the zone meets East.
            % With L2 sharing DOI 1 with L1, both links have to move
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            k = tc.links();
            k.("A_SITE_Serial Number")(2) = "DOI 1"; %#ok<NASGU>
            [~] = evalc("q = part6_channel_zones_rev1([], rev, k, reliability=50, mitigation_dB=0, tf_plot=false, census=tc.census(), zone_type=""radial"", compare_dB=20);");
            near = q(2).pea_channels(q(2).pea_channels.pea_name == "Near", :);
            tc.verifyEqual(near.links_blocking, ones(11, 1));
            tc.verifyEqual(near.links_to_clear, repmat(2, 11, 1));
            tc.verifyEqual(near.links_to_clear_overlap, 2*ismember(1:11, [3 4]).');
            to = fullfile(tc.Tmp, "p4b");
            mkdir(to);
            cols = ["area_name", "area_number", "population", "links_to_clear"];
            % Not in order of population, to test that the names keep their own numbers
            writetable(table(["East"; "Near"; "Far"], [2; 1; 3], [5; 120; 50], [2; 2; 0], VariableNames=cols), fullfile(to, "pea_order.csv"));
            writetable(table(["Ua2"; "Ua1"], [12; 11], [30; 90], [2; 2], VariableNames=cols), fullfile(to, "urban_area_order.csv"));
            [~] = evalc("a = p6_links_by_channel_rev1([], to, q(2).folder);");
            tc.verifyEqual(a.peas.area_name, ["Near"; "Far"; "East"]);
            tc.verifyEqual(a.peas.whole_band, [2; 0; 2]);
            tc.verifyEqual(a.peas{:, 5:15}, [repmat(2, 1, 11); zeros(1, 11); 2*ismember(1:11, [3 4])]);
            tc.verifyEqual(a.peas_overlap{1, 5:15}, 2*ismember(1:11, [3 4]));
            tc.verifyEqual(string(a.peas.Properties.VariableNames([5 15])), ["mhz_7125_7150", "mhz_7375_7400"]);
            tc.verifyEqual(a.urban_areas_overlap{:, 5:15}, repmat(2*ismember(1:11, [3 4]), 2, 1));   % Ua1, and Ua2, whose tract is 9.3 km out
            [~] = evalc("b = p6_links_by_channel_rev1([], to, q(2).folder, 1);");
            tc.verifyEqual(b.peas, a.peas(1, :));
            back = readtable(fullfile(q(2).folder, "links_by_channel.xlsx"), Sheet="PEAs", TextType="string");
            tc.verifyEqual(back.mhz_7175_7200, 2);
            tc.verifyError(@() p6_links_by_channel_rev1([], tc.Tmp, q(2).folder), "p2p:LinksByChannel");
        end

        function open_areas(tc)
            % As in channels_and_areas. Whole band: the zone (10 km) meets Near and East and
            % holds T1 and T2, so only Far has no zone, and no urban area does. Channels 3 and
            % 4 reach 9 km at most: they meet Near, and hold T1 (Ua1) but not T2 (Ua2). So
            % 7125-7225 is free in Far (50 people), East (5), and Ua2 (30), and 7225-7400 in
            % every area
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            q = tc.part6(rev, "compare_dB", []);
            o.folder = fullfile(tc.Tmp, "p4");                % part 4's columns that it reads
            mkdir(o.folder);
            cols = ["area_name", "area_number", "population", "links_to_clear"];
            writetable(table(["Near"; "Far"; "East"], [1; 3; 2], [120; 50; 5], [1; 0; 1], VariableNames=cols), fullfile(o.folder, "pea_order.csv"));
            writetable(table(["Ua1"; "Ua2"], [11; 12], [90; 30], [1; 1], VariableNames=cols), fullfile(o.folder, "urban_area_order.csv"));
            [~] = evalc("a = p6_open_areas_rev1([], o.folder, q.folder);");
            tc.verifyEqual(a.peas.area_name, ["Far"; "East"]);
            tc.verifyEqual(a.peas.no_zone, [true; false]);
            tc.verifyEqual(a.peas.range_free, [true; true]);
            tc.verifyEqual(a.peas.rank_all, [2; 3]);          % Near, with 120, is first
            tc.verifyEqual(a.urban_areas.area_name, "Ua2");
            tc.verifyFalse(a.urban_areas.no_zone);
            tc.verifyTrue(a.urban_areas.range_free);
            tc.verifyEqual(a.top.area_type, ["urban area"; "PEA"; "PEA"; "PEA"]);
            tc.verifyEqual(a.top.test, ["7125-7225 MHz free"; "no zone"; "7125-7225 MHz free"; "7125-7225 MHz free"]);
            tc.verifyEqual(a.top.area_name, ["Ua2"; "Far"; "Far"; "East"]);
            tc.verifyEqual(a.top.place, [1; 1; 1; 2]);
            back = readtable(fullfile(q.folder, "top_open_areas.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(back.population, a.top.population);
            % Day 1 is 7125-7225 MHz free: Far and East, though only Far has no zone
            back = readtable(fullfile(q.folder, "day1_peas.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(back.area_name, ["Far"; "East"]);
            tc.verifyEqual(back.day1_rank, [1; 2]);
            back = readtable(fullfile(q.folder, "day1_urban_areas.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual([back.area_number, back.population], [12 30]);
            % One area for each test, and another range
            [~] = evalc("b = p6_open_areas_rev1([], o.folder, q.folder, top_n=1, range_mhz=[7225 7400]);");
            tc.verifyEqual(b.top.area_name, ["Ua1"; "Far"; "Near"]);
            tc.verifyError(@() p6_open_areas_rev1([], o.folder, q.folder, range_mhz=[7125 7160]), "p2p:OpenAreas");
            tc.verifyError(@() p6_open_areas_rev1([], tc.Tmp, q.folder), "p2p:OpenAreas");
            writetable(table("Ua1", 11, 90, 1, VariableNames=cols), fullfile(o.folder, "urban_area_order.csv"));   % not the same areas
            tc.verifyError(@() p6_open_areas_rev1([], o.folder, q.folder), "p2p:OpenAreas");
        end

        function close_in_check(tc)
            % Free-space loss at 1 km and 7125 MHz is 32.45 + 77.06 = 109.5 dB. The
            % required 150 dB less 55 dB is 95, which is met at 10^((95 - 109.5)/20) = 0.19 km
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            q = tc.part6(rev, "compare_dB", 55);
            tc.verifyEqual(q(2).receiver_channels.status(8), "close-in check");
            % 45 dB and 20 dB of mitigation: 85 dB, met at 0.06 km
            q = tc.part6(rev, "compare_dB", 45, "mitigation_dB", 20);
            tc.verifyEqual(q(2).receiver_channels.status(8), "clear");
            % The largest required path loss decides, on whatever side it is
            q = tc.part6(tc.make_rev(42, "L1_A", "L1_A", 0, [7200; 7410], [0; 0], 60), "compare_dB", 55);
            tc.verifyEqual(q(2).receiver_channels.status(8), "close-in check");
        end

        function overlap_blocks_with_no_point(tc)
            % 29 dB of mitigation: the whole band keeps r = 0.3 km, so nothing. Channels 3
            % and 4 still block, with the 1 km circle: Near only, and no one in it
            q = tc.part6(tc.make_rev(tc.Sim, "L1_A", "L1_A"), "mitigation_dB", 29, "compare_dB", []);
            r = q.receiver_channels;
            tc.verifyEqual(find(r.status == "blocks"), [3; 4]);
            tc.verifyEqual([r.points_kept([3 4]), r.reach_km([3 4]), double(r.circle_1km([3 4]))], [0 1 1; 0 1 1]);
            tc.verifyEqual(q.pea_free_spectrum.free_channels, [9; 11; 11]);
            tc.verifyEqual(q.channel_summary.circles_1km([1 2 4 5]), [1; 0; 1; 1]);
        end

        function two_receivers_of_one_link(tc)
            % Both ends hear 7200, and L1_A also hears 7410. L1_B has 30 dB less loss: it
            % keeps r <= (60 - 3.01)/3 = 18.99 km on channel 3, and L1_A 8 km.
            q = tc.part6(tc.make_rev(tc.Sim, ["L1_A", "L1_B"], ["L1_A", "L1_B"], 0, [7200 7410; 7200 NaN], [0; 30]), "compare_dB", []);
            p = q.pea_channels(q.pea_channels.pea_name == "Near" & q.pea_channels.channel == 3, :);
            tc.verifyEqual([p.receivers_blocking, p.links_blocking], [2 1]);
            tc.verifyTrue(all(q.receiver_channels.hears_in_band));
            r = q.receiver_channels(q.receiver_channels.channel == 3, :);
            tc.verifyTrue(all(r.low_confidence));                % 8 and 18 km
            tc.verifyTrue(ismember(q.channel_summary.median_reach_km(4), [13 13.5 14]));   % (8 or 9, 18 or 19)
            % 70 dB less: every ring to 30 km, so not low confidence
            q = tc.part6(tc.make_rev(42, "L1_A", "L1_A", 0, [7200; 7410], [70; 0]), "compare_dB", []);
            r = q.receiver_channels(q.receiver_channels.channel == 3, :);
            tc.verifyFalse(r.low_confidence);
            tc.verifyFalse(any(q.pea_channels.low_confidence_only(q.pea_channels.channel == 3)));
        end

        function low_confidence_counts(tc)
            % 20 dB down: Near has no free channel, but only because of zones that reach
            % 3 and 8 km, so without them all three PEAs have one
            q = tc.part6(tc.make_rev(tc.Sim, "L1_A", "L1_A"), "compare_dB", 20);
            s = q(2).summary;
            tc.verifyEqual([s.peas_with_a_free_channel, s.peas_with_a_free_channel_without_low_confidence_zones], [2 3]);
            tc.verifyEqual(s.people_with_a_free_channel_without_low_confidence_zones, 175);
            tc.verifyEqual([s.blocking_rows, s.low_confidence_rows], [11 11]);
            p = q(2).pea_channels;
            tc.verifyTrue(all(p.low_confidence_only(p.pea_name == "Near")));   % 8 km counts as under 30, too
            tc.verifyFalse(any(p.low_confidence_only(p.free)));
        end

        function another_band(tc)
            % band_mhz reaches the FDR: with the band ending at 7200, "down" stops there, and
            % 7285-7315 sees the limits (-13 dBm/MHz) from the channel at 7125, not 20 dB down
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A", 0, [7300; 7410]);
            a = tc.part6(rev, "compare_dB", 20, "channels_mhz", [7125 7150]);
            b = tc.part6(rev, "compare_dB", 20, "channels_mhz", [7125 7150], "band_mhz", [7125 7200]);
            tc.verifyEqual(a(2).receiver_channels.offset_dB, 20, AbsTol=0.1);
            tc.verifyGreaterThan(b(2).receiver_channels.offset_dB, 55);
        end

        function folders_keep_their_own_rows(tc)
            % A receiver listed in two folders is read with the row of the folder that ran
            % it: the second has another column, which part 0's row check would refuse
            f1 = tc.make_rev(52, ["L1_A", "L1_B"], "L1_A");
            f2 = tc.make_rev(53, "L1_B", "L1_B");
            csd = load(fullfile(f1, "cell_sim_data.mat")).cell_sim_data;
            % (and so another input_hash)
            cell_sim_data = [csd, {'extra', 'input_hash'; 1, 'a'; 1, 'b'}];
            save(fullfile(f1, "cell_sim_data.mat"), "cell_sim_data");
            f = fullfile(f1, "L1_A", "L1_A_sim_inputs.mat");
            part0_row = cell_sim_data(2, :);
            save(f, "part0_row", "-append");
            c = load(fullfile(f2, "cell_sim_data.mat")).cell_sim_data;
            cell_sim_data = [c, {'input_hash'; 'c'}];
            save(fullfile(f2, "cell_sim_data.mat"), "cell_sim_data");
            g = fullfile(f2, "L1_B", "L1_B_sim_inputs.mat");
            part0_row = cell_sim_data(2, :);
            save(g, "part0_row", "-append");
            q = tc.part6([f1; f2], "compare_dB", []);
            tc.verifyEqual(q.summary.receivers, 2);
            % Any other column that differs still stops it
            cell_sim_data{2, string(cell_sim_data(1, :)) == "rx_if_bw_mhz"} = 20;
            save(fullfile(f2, "cell_sim_data.mat"), "cell_sim_data");
            tc.verifyError(@() p2p_rev_receivers_rev1([f1; f2], "path loss"), "p2p:Step5Inputs");
        end

        function below_the_band(tc)
            % A receiver at 7110 or 7090 MHz: the default limits below the band are the run's
            R = tc.receivers([7110; 7090], [30; 10]);
            for e = {tc.Edges, (7125:25:7300).' + [0 100]}
                r = p6_channel_offsets_rev1([], R, e{1}, tc.Flat, tc.O);
                tc.verifyTrue(all(r.offset_dB >= 0, "all"));
            end
        end

        function free_range(tc)
            % As in channels_and_areas: only Near is blocked, on 7175-7225 MHz, at both
            % limits. So 7125-7225 is free in East and Far, and so is the whole band.
            % 7225-7400 is free in all three, and Near isn't free outside it.
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            q = tc.part6(rev, "channels_mhz", [25 100]);
            [~, T] = evalc("p6_free_range_rev1([], vertcat(q.folder), [7125 7225; 7225 7400; 7125 7400])");
            tc.verifyEqual(height(T), 12);
            tc.verifyEqual(T.channel_mhz, repelem([25; 100], 6));
            for k = [0 3]                                     % 25 MHz, both limits
                tc.verifyEqual(T.peas_any_free(k + (1:3)), [3; 3; 3]);
                tc.verifyEqual(T.peas_range_free(k + (1:3)), [2; 3; 2]);
                tc.verifyEqual(T.peas_all_free(k + (1:3)), [2; 2; 2]);
                tc.verifyEqual(T.peas_range_only_free(k + (1:3)), [0; 1; 0]);
            end
            c = tc.census();
            pop = cell2mat(c.pea(:, 4));
            near = pop(string(c.pea(:, 1)) == "Near");
            tc.verifyEqual(T.people(1), sum(pop));
            tc.verifyEqual(T.people_range_free(1), sum(pop) - near);
            tc.verifyEqual(T.percent_range_free(1), 100*(sum(pop) - near)/sum(pop), RelTol=1e-12);
            tc.verifyEqual(T.people_range_only_free(2), near);
            % 100 MHz: one channel is 7125-7225. It holds all 30 MHz of the receiver, so the
            % offset is 0 and the zone keeps r <= 10 km. That meets East (9.5 km) too, and
            % leaves Far. The four channels from 7225 up are free everywhere
            tc.verifyEqual(T.peas_range_free(7:9), [1; 3; 1]);
            % Each PEA, and the file for all sets
            p = readtable(fullfile(q(1).folder, "free_range_peas.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(p.free_7125_7225(p.pea_name == "Near"), 0);
            tc.verifyEqual(p.free_7225_7400, [1; 1; 1]);
            back = readtable(fullfile(rev + "_part6", "free_range.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(back.peas_range_free, T.peas_range_free);
            % Part 6's folder gives the same rows, and the default range is 7125-7225
            [~, U] = evalc("p6_free_range_rev1([], rev + ""_part6"")");
            U = sortrows(U, "set_folder");
            V = sortrows(T(T.high_mhz == 7225, :), "set_folder");
            tc.verifyEqual(U, V);
            % 25 MHz channels don't cover 7125-7160: NaN, not the free channel inside it
            [~, w] = evalc("tc.verifyWarning(@() p6_free_range_rev1([], q(1).folder, [7125 7160]), ""p2p:Part6Range"")");
            tc.verifyEqual([w.peas_range_free, w.percent_range_only_free], [NaN NaN]);
            tc.verifyEqual(w.peas_any_free, 3);
            tc.verifyError(@() p6_free_range_rev1([], tc.Tmp), "p2p:Part6Inputs");
            tc.verifyError(@() p6_free_range_rev1([], q(1).folder, [7225 7125]), "p2p:Part6Inputs");
        end

        function channel_sizes(tc)
            % Several sizes from one read. L1_A hears 7185-7215 MHz.
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            q = tc.part6(rev, "channels_mhz", [25 100 50 20], "compare_dB", 45);
            tc.verifyEqual([q.channel_mhz], repelem([25 100 50 20], 2));
            tc.verifyEqual([q.name], repmat(["limits", "down_45dB"], 1, 4));
            % 25: 11 side by side. 100: starts at 7125, 7150, ... 7300. 50: to 7350.
            % 20: 13 side by side, and 15 MHz left over
            n = arrayfun(@(s) size(s.edges_mhz, 1), q);
            tc.verifyEqual(n(1:2:end).', [11 8 10 13]);
            tc.verifyEqual(q(3).edges_mhz([1 end], :), [7125 7225; 7300 7400]);
            tc.verifyEqual(q(7).edges_mhz([1 end], :), [7125 7145; 7365 7385]);
            % Overlaps: 100 MHz starting at 7125 to 7200; 50 MHz starting at 7150 to 7200;
            % 20 MHz channels 4 and 5 (7185-7205, 7205-7225)
            over = @(s) find(s.receiver_channels.overlaps_receiver).';
            tc.verifyEqual(over(q(3)), 1:4);
            tc.verifyEqual(over(q(5)), 2:4);
            tc.verifyEqual(over(q(7)), 4:5);
            % The 100 MHz channel from 7125 holds all 30 MHz: no offset. The 50 MHz from 7150
            % holds 15 of 30: 3.01 dB
            tc.verifyEqual(q(3).receiver_channels.offset_dB(1), 0, AbsTol=0.02);
            tc.verifyEqual(q(5).receiver_channels.offset_dB(2), 3.01, AbsTol=0.05);
            % Near, 100 MHz: the four from 7225 up are free, 175 MHz in a row
            f = q(3).pea_free_spectrum;
            tc.verifyEqual(f{1, ["free_channels", "free_mhz", "widest_free_mhz"]}, [4 175 175]);
            % Each size alone gives the same tables
            one = tc.part6(rev, "channels_mhz", 100, "compare_dB", 45);
            tc.verifyEqual(one(1).pea_channels, q(3).pea_channels);
            tc.verifyEqual(one(2).receiver_channels, q(4).receiver_channels);
            % Another license block, and one row of edges isn't read as two sizes
            a = tc.part6(rev, "channels_mhz", 100, "step_mhz", 50, "compare_dB", []);
            tc.verifyEqual(a.edges_mhz(:, 1).', [7125 7175 7225 7275]);
            a = tc.part6(rev, "channels_mhz", [7125 7225], "compare_dB", []);
            tc.verifyEqual(a.edges_mhz, [7125 7225]);
            back = readtable(fullfile(rev + "_part6", "comparison.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual([back.channel_mhz, back.channels], [100 1]);
        end

        function runs_have_their_own_folders(tc)
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            a = tc.part6(rev, "compare_dB", []);
            b = tc.part6(rev, "compare_dB", [], "channels_mhz", (7125:25:7300).' + [0 100]);
            c = tc.part6(rev, "compare_dB", [], "limits", [-Inf Inf -40]);
            tc.verifyNumElements(unique([a.folder, b.folder, c.folder]), 3);
            tc.verifyTrue(endsWith(a.folder, "25MHz_limits_radial_50pct_0dB"));
            tc.verifyTrue(startsWith(b.summary.channels_mhz, "7125-7225; 7150-7250"));
            tc.verifyEqual(c.summary.limits, "-Inf to Inf MHz: -40 dBm/MHz");
        end

        function with_and_without_the_fill(tc)
            % Both zone types by default, for each case. The laydown has points on every
            % degree from 1 km, so there's nothing to fill and the results agree
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            q = tc.part6(rev, "zone_type", ["radial", "radial_unfilled"]);
            tc.verifyEqual([q.zone_type], ["radial", "radial", "radial_unfilled", "radial_unfilled"]);
            tc.verifyEqual([q.name], ["limits", "down_45dB", "limits", "down_45dB"]);
            tc.verifyEqual(q(3).pea_channels, q(1).pea_channels);
            tc.verifyNumElements(unique([q.folder]), 4);
            back = readtable(fullfile(rev + "_part6", "comparison.csv"), TextType="string", Delimiter=",");
            tc.verifyEqual(back.zone_type, ["radial"; "radial"; "radial_unfilled"; "radial_unfilled"]);
            % Take away the points from 80 to 100 degrees inside 9 km (a thinned gap toward
            % the East PEA). The whole band reaches it at 10 km there. Channel 3 keeps
            % 8 km: with the fill, it's 8 km there too; without it, 1 km
            f = fullfile(rev, "L1_A");
            S = load(fullfile(f, "L1_A_sim_array_list_bs.mat"));
            [az, r] = meshgrid(0.5:1:359.5, 1:30);
            drop = az(:) > 80 & az(:) < 100 & r(:) < 9;
            sim_array_list_bs = S.sim_array_list_bs(~drop, :);
            save(fullfile(f, "L1_A_sim_array_list_bs.mat"), "sim_array_list_bs");
            for kind = ["ITM_pathloss", "ITM_prop_mode", "P2108_clutter_loss"]
                file = fullfile(f, kind + "_1_" + tc.Sim + "_L1_A.mat");
                S = load(file);
                v = setdiff(string(fieldnames(S)), "part1_digest");
                S.(v) = S.(v)(~drop, :);
                save(file, "-struct", "S");
            end
            q = tc.part6(rev, "zone_type", ["radial", "radial_unfilled"], "compare_dB", []);
            size_of = @(p) areaint(p(:, 1), p(:, 2), 6371);
            a = arrayfun(@(s) size_of(s.zones.polygon{s.zones.channel == 3}), q);
            tc.verifyEqual(a(2)/a(1), 1 - 18.5/360*(1 - 1/64), AbsTol=0.01);   % 18 to 19 of 360 degrees drop to 1 km
        end

        function blank_gmf_number(tc)
            links = tc.links();
            links.("A_SITE_Serial Number")(1) = "";
            rev = tc.make_rev(tc.Sim, "L1_A", "L1_A");
            [~] = evalc("q = part6_channel_zones_rev1([], rev, links, reliability=50, mitigation_dB=0, tf_plot=false, compare_dB=[], zone_type=""radial"", census=tc.census());");
            tc.verifyEqual(q.pea_channels.gmf_numbers(3), "no GMF number; DOI 2");
        end

        function figures_are_made(tc)
            q = tc.part6(tc.make_rev(tc.Sim, "L1_A", "L1_A"), "tf_plot", true, "compare_dB", []);
            tc.verifyTrue(isfile(fullfile(q.folder, "V18_pea_by_channel.png")));
            tc.verifyTrue(isfile(fullfile(q.folder, "V19_free_mhz_map.png")));
        end
    end
end
