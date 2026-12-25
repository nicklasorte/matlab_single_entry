classdef test_part5_rev1 < matlab.unittest.TestCase
    %TEST_PART5_REV1 Part 5: stacked zones, front and back distances, and error checks.
    %   Synthetic sites only: no terrain, no ITM, no link data.
    %   Run with: runtests('test_part5_rev1')

    properties (Constant)
        Rx = [38.5 -98.5]
    end

    properties
        Tmp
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
        end
    end

    methods
        function [bs, d, az] = polar_points(tc, r_max)
            % 360 radials, 1 km steps, on WGS84
            [az, d] = meshgrid(0:359, 1:r_max);
            az = az(:);
            d = d(:);
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), d, az, wgs84Ellipsoid("km"));
            bs = [la, lo];
        end

        function i = cell_at(~, g, x_km, y_km)
            % Index of the grid cell centered at x (east), y (north)
            i = find(abs(g.x - x_km) < 1e-9 & abs(g.y - y_km) < 1e-9);
        end

        function csd = rev(tc, sites, r_max)
            % Rev77 with part 0's and part 1's files. Path loss is
            % 100 + r dB at r km; the required loss is `req` dB, so a point
            % exceeds when r <= req - 100. sites: label, boresight, req, clip
            % (azimuth range left out of the points), finished
            hdr = {'data_label1', 'latitude', 'longitude', 'rx_height', 'gs_azimuth', 'Ground_Elevation_m', ...
                'ant_diamter_m', 'fdr_freq_mhz', 'far_lat', 'far_lon', 'study_link_id', 'link_site', ...
                'reliability', 'mitigation_dB', 'grid_spacing', 'FreqMHz', 'tf_clutter', 'fdr_dB'};
            csd = hdr;
            if nargin < 3
                r_max = 60;
            end
            root = fullfile(tc.Tmp, "Rev77");
            mkdir(root);
            for k = 1:numel(sites)
                s = sites(k);
                f = fullfile(root, s.label);
                mkdir(f);
                csd(end + 1, :) = {char(s.label), tc.Rx(1), tc.Rx(2), 30, s.boresight, 100*k, k, 7300 + 60*(k > 1), ...
                    tc.Rx(1), tc.Rx(2) + 1, char("L" + k), 'A', 50, 0, 1, 7125, 0, k}; %#ok<AGROW>
                [bs, d, az] = tc.polar_points(r_max);
                keep = ~(az >= s.clip(1) & az <= s.clip(2));
                sim_array_list_bs = [bs(keep, :), repmat([25 62.5 1], nnz(keep), 1)];
                base_protection_pts = [tc.Rx 30];
                azi_required_pathloss = [(0:359).', repmat(s.req, 360, 1), repmat(r_max, 360, 1)];
                save(fullfile(f, s.label + "_sim_array_list_bs.mat"), "sim_array_list_bs");
                save(fullfile(f, s.label + "_base_protection_pts.mat"), "base_protection_pts");
                save(fullfile(f, s.label + "_azi_required_pathloss.mat"), "azi_required_pathloss");
                pathloss = 100 + d(keep);
                prop_mode = zeros(nnz(keep), 1);
                part1_digest = "d" + k;
                part1_inputs = struct(digest=part1_digest);
                save(fullfile(f, "ITM_pathloss_1_77_" + s.label + ".mat"), "pathloss", "part1_digest");
                save(fullfile(f, "ITM_prop_mode_1_77_" + s.label + ".mat"), "prop_mode", "part1_digest");
                save(fullfile(f, s.label + "_ITM_77_part1_inputs.mat"), "part1_inputs");
                if s.finished
                    comp_list = NaN;
                    save(fullfile(f, s.label + "_ITM_77_dll_status.mat"), "comp_list");
                end
            end
        end

        function out = results(tc)
            % 24 made-up receivers in four shapes of six. Shape s reaches
            % 20s + 20 km in front (offset 0) and 20s km elsewhere, except that
            % shape 4 is turned round: 80 km in front and 100 km behind.
            n = 24;
            shape = repelem((1:4).', 6);
            B = repmat(20*shape, 1, 36);
            B(shape < 4, 1) = 20*shape(shape < 4) + 20;
            B(shape == 4, 19) = 100;
            R = table("R" + (1:n).', B(:, 1), B(:, 19), 100*(1:n).', (n:-1:1).', repmat([1; 2], 12, 1), ones(n, 1), 1000*(1:n).', ...
                repmat(39, n, 1), linspace(-120, -80, n).', repmat(45, n, 1), [zeros(21, 1); 30; 40; NaN], [zeros(21, 1); 0; 40; NaN], ...
                VariableNames=["data_label1", "front_km", "back_km", "Ground_Elevation_m", "rx_height", "ant_diamter_m", "fdr_dB", ...
                "area_km2", "latitude", "longitude", "gs_azimuth", "link_excess_db", "link_excess_shifted_db"]);
            g = tc.grid();
            % Share 1 within 20 km, 0.5 from there to 40 km in front only, 0 beyond
            d = hypot(g.x, g.y);
            share = double(d <= 20);
            share(d > 20 & d <= 40 & g.y > 0) = 0.5;
            share(d > 300) = NaN;
            out = struct(receivers=R, by_step_km=B, stack=struct(share=share, x=g.x, y=g.y), ...
                summary=table(n, n, VariableNames=["receivers", "receivers_in_run"]));
        end

        function T = flag_table(~)
            % Eight receivers, nothing wrong with any of them
            n = 8;
            T = table("R" + (1:n).', (1:n).', repmat(50, n, 1), repmat(40, n, 1), repmat("pass", n, 1), false(n, 1), ...
                repmat("tested", n, 1), zeros(n, 1), zeros(n, 1), zeros(n, 1), zeros(n, 1), zeros(n, 1), ...
                VariableNames=["data_label1", "place", "front_km", "back_km", "boundary_status", "clip_cut", ...
                "link_status", "link_excess_db", "link_excess_shifted_db", "ground_diff_m", "azimuth_diff_deg", "length_diff_km"]);
        end

        function w = workbook(tc, edit)
            % Two links: P1 runs due east on the equator, P2 due north
            [lat_n, lon_n] = reckon(0, 10, 30, 0, wgs84Ellipsoid("km"));
            [lat_e, lon_e] = reckon(0, 10, 20, 90, wgs84Ellipsoid("km"));
            per = @(s) s + ["LAT_WGS84", "LON_WGS84", "RAD_BW", "Original Freq1", "ANT_GAIN", "ANT_DIA", "ANT_HT", ...
                "ANT_3DBBW", "SITE_GND_HT", "AZI"];
            A = [0 10 30 7300 40 2 40 1.2 100 90; 0 10 30 7310 40 2 40 1.2 100 0];
            B = [lat_e lon_e 30 7400 40 2 50 1.2 200 270; lat_n lon_n 30 7410 40 2 60 1.2 200 180];
            t = [table(["P1"; "P2"], VariableNames="Study LINK ID"), ...
                array2table([A, B, [20; 30]], VariableNames=[per("A_"), per("B_"), "LENGTH"])];
            if nargin > 1
                t = edit(t);
            end
            w = fullfile(tc.Tmp, "links_" + string(java.util.UUID.randomUUID()) + ".xlsx");
            writetable(t, w, Sheet="Revised Table for FCC");
        end
    end

    methods (Static)
        function g = grid()
            g = p5_site_shape_rev1();
        end

        function L = loss(tx, rx, varargin)
            % Free space plus `extra` for a path that starts within 40 m of
            % the point 0 N, 10 E at a height of 45 m or less
            d = distance(tx(:, 1), tx(:, 2), rx(:, 1), rx(:, 2), wgs84Ellipsoid("km"));
            L = 32.4478 + 20*log10(d) + 20*log10(7125);
            if nargin > 2
                e = varargin{1};
                near = @(p) distance(p(:, 1), p(:, 2), 0, 10, wgs84Ellipsoid("km")) < 0.04 & p(:, 3) <= 45;
                L = L + e*(near(tx) | near(rx));
            end
        end
    end

    methods (Test)
        function lopsided_zone_turns_to_the_correct_side(tc)
            % Exceeds within 100 km at true azimuths 70 to 100, for an antenna
            % at 70: offsets 0 to 30, so east of north and not west.
            [bs, d, az] = tc.polar_points(120);
            margin = -ones(size(d));
            margin(az >= 70 & az <= 100 & d <= 100) = 1;
            reach = [(0:359).', zeros(360, 1), repmat(120, 360, 1)];
            m = p5_site_shape_rev1(tc.Rx, bs, margin, reach, 70);
            tc.verifyEqual(m.by_deg_km(1), 100, AbsTol=1e-6);        % offset 0
            tc.verifyEqual(m.by_deg_km(31), 100, AbsTol=1e-6);       % offset 30
            tc.verifyEqual(m.by_deg_km(32), 0);                      % offset 31
            tc.verifyEqual(m.by_deg_km(360), 0);                     % offset 359
            g = tc.grid();
            tc.verifyEqual(m.state(tc.cell_at(g, 20, 80)), 1);       % 14 degrees east of north, 82 km
            tc.verifyEqual(m.state(tc.cell_at(g, -20, 80)), 0);      % the mirror image
            tc.verifyEqual(m.state(tc.cell_at(g, 80, 20)), 0);       % x and y swapped
        end

        function boresight_through_north(tc)
            % Antenna at 340, zone at true azimuth 70: 90 degrees clockwise, east
            [bs, d, az] = tc.polar_points(80);
            margin = -ones(size(d));
            margin(abs(az - 70) <= 5 & d <= 60) = 0;                 % 0 dB counts as exceeded
            m = p5_site_shape_rev1(tc.Rx, bs, margin, [(0:359).', zeros(360, 1), repmat(80, 360, 1)], 340);
            tc.verifyEqual(m.by_deg_km(91), 60, AbsTol=1e-6);
            tc.verifyEqual(m.front_km, 0);
            g = tc.grid();
            tc.verifyEqual(m.state(tc.cell_at(g, 40, 0)), 1);
            tc.verifyEqual(m.state(tc.cell_at(g, 0, 40)), 0);
        end

        function part0_thinning_is_reported(tc)
            % Points thinned by part 0's own rule. A zone of 5 km: front 5,
            % and 0 behind with the first point past 5 km. A 40 km zone reads
            % 40 km in every 10-degree window.
            [bs, d, az] = tc.polar_points(100);
            keep = hybrid_thin_radials_rev1(az, d, 0, 1, 1, 3);
            reach = [(0:359).', zeros(360, 1), repmat(100, 360, 1)];
            m = p5_site_shape_rev1(tc.Rx, bs(keep, :), 5 - d(keep) + 1e-6, reach, 0);
            tc.verifyEqual([m.front_km, m.front_first_km, m.back_km], [5 1 0], AbsTol=1e-6);
            tc.verifyGreaterThan(m.back_first_km, 5);
            tc.verifyLessThan(m.back_first_km, 30);
            m = p5_site_shape_rev1(tc.Rx, bs(keep, :), 40 - d(keep) + 1e-6, reach, 0);
            tc.verifyEqual(m.by_step_km, repmat(40, 1, 36), AbsTol=1e-6);
        end

        function step_edges(tc)
            % 90 km only at offset 185: the window centered on 190 (185 to 194)
            [bs, d, az] = tc.polar_points(100);
            m = p5_site_shape_rev1(tc.Rx, bs, 90*(az == 185) - d, [(0:359).', zeros(360, 1), repmat(100, 360, 1)], 0);
            tc.verifyEqual(find(m.by_step_km > 0), 20);
        end

        function reach_by_azimuth_and_gap(tc)
            % Reach 100 km to the east (45 to 135), 20 km elsewhere. One point,
            % 40 km east. 44 km: within 6 km of it. 48 km: unknown, not zero.
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), 40, 90, wgs84Ellipsoid("km"));
            a = (0:359).';
            m = p5_site_shape_rev1(tc.Rx, [la lo], 1, [a, zeros(360, 1), 20 + 80*(a >= 45 & a <= 135)], 0);
            g = tc.grid();
            tc.verifyEqual(m.state(tc.cell_at(g, 44, 0)), 1);
            tc.verifyTrue(isnan(m.state(tc.cell_at(g, 48, 0))));
            tc.verifyEqual(m.state(tc.cell_at(g, 0, 60)), 0);
        end

        function windows_are_equal(tc)
            % Exceeds to 90 km at offset 3, 50 km at offset 183, 70 km at
            % offset 176 (outside 177 to 183) and 95 km at offset 4
            [bs, d, az] = tc.polar_points(100);
            lim = zeros(360, 1);
            lim([3 4 176 183] + 1) = [90 95 70 50];
            margin = lim(az + 1) - d;
            m = p5_site_shape_rev1(tc.Rx, bs, margin, [(0:359).', zeros(360, 1), repmat(100, 360, 1)], 0);
            tc.verifyEqual([m.front_km, m.back_km, m.back_wide_km], [90 50 70], AbsTol=1e-6);
        end

        function places_not_simulated_are_unknown(tc)
            % Points only at azimuths 0 to 180, reach 100 km. West of the
            % site is unknown inside the reach, and not exceeded past it.
            [bs, ~, az] = tc.polar_points(100);
            half = az <= 180;
            m = p5_site_shape_rev1(tc.Rx, bs(half, :), ones(nnz(half), 1), ...
                [(0:359).', zeros(360, 1), repmat(100, 360, 1)], 0);
            g = tc.grid();
            tc.verifyEqual(m.state(tc.cell_at(g, 60, 0)), 1);
            tc.verifyTrue(isnan(m.state(tc.cell_at(g, -60, 0))));
            tc.verifyEqual(m.state(tc.cell_at(g, -160, 0)), 0);
            tc.verifyTrue(isnan(m.by_deg_km(271)));
        end

        function area_of_a_circle(tc)
            % A 60 km circle is pi*3600 = 11310 km2; 4 km cells give it within 3%
            [bs, d] = tc.polar_points(80);
            m = p5_site_shape_rev1(tc.Rx, bs, 60 - d, [(0:359).', zeros(360, 1), repmat(80, 360, 1)], 25);
            tc.verifyEqual(m.area_km2, pi*3600, RelTol=0.03);
        end

        function shape_edge_cases(tc)
            reach = [(0:359).', zeros(360, 1), repmat(20, 360, 1)];
            m = p5_site_shape_rev1(tc.Rx, zeros(0, 2), zeros(0, 1), reach, 0);     % no points
            tc.verifyTrue(isnan(m.front_km) && isnan(m.back_km));
            tc.verifyEqual(m.area_km2, 0);
            [bs, d] = tc.polar_points(5);
            d(3) = NaN;
            tc.verifyError(@() p5_site_shape_rev1(tc.Rx, bs, d, reach, 0), "p2p:Part5Inputs");
            tc.verifyError(@() p5_site_shape_rev1(tc.Rx, bs, d(1:3), reach, 0), "p2p:Part5Inputs");
        end

        function link_check_clear(tc)
            % Clear links, workbook azimuths and lengths that agree, ground as listed
            t = p5_link_check_rev1([], tc.workbook(), loss_fn=@tc.loss, ground_fn=@(la, lo) 100 + 100*(la ~= 0 | lo ~= 10));
            tc.verifyEqual(t.data_label1, ["P1_A"; "P2_A"; "P1_B"; "P2_B"]);
            tc.verifyEqual(t.link_status, repmat("tested", 4, 1));
            tc.verifyEqual(t.link_km, [20; 30; 20; 30], AbsTol=1e-6);
            tc.verifyEqual(t.link_excess_db, zeros(4, 1), AbsTol=1e-3);
            tc.verifyEqual(t.azimuth_diff_deg, zeros(4, 1), AbsTol=0.01);
            tc.verifyEqual(t.length_diff_km, zeros(4, 1), AbsTol=1e-6);
            tc.verifyEqual(t.ground_diff_m, zeros(4, 1));
        end

        function link_check_blocked(tc)
            % 50 dB more at 0 N 10 E below 45 m clears when that end moves
            % 100 m or goes up 10 m. A block everywhere doesn't clear.
            t = p5_link_check_rev1([], tc.workbook(), loss_fn=@(a, b) tc.loss(a, b, 50), ground_fn=@(la, ~) zeros(size(la)));
            tc.verifyEqual(t.link_excess_db, repmat(50, 4, 1), AbsTol=1e-3);
            tc.verifyEqual(t.link_excess_shifted_db, zeros(4, 1), AbsTol=1e-3);
            t = p5_link_check_rev1([], tc.workbook(), loss_fn=@(a, b) tc.loss(a, b) + 50, ground_fn=@(la, ~) zeros(size(la)));
            tc.verifyEqual(t.link_excess_shifted_db, repmat(50, 4, 1), AbsTol=1e-3);
        end

        function one_blocked_link(tc)
            % A single blocked link: repelem on a scalar gave a row and the check stopped
            t = p5_link_check_rev1([], tc.workbook(), labels="P1_A", loss_fn=@(a, b) tc.loss(a, b, 50), ground_fn=@(la, ~) zeros(size(la)));
            tc.verifyEqual([t.link_excess_db, t.link_excess_shifted_db], [50 0], AbsTol=1e-3);
        end

        function failed_shift_does_not_clear_a_link(tc)
            % Blocked everywhere, and no result when both ends go up 10 m (40 to 50 m)
            function L = raised_fails(a, b)
                L = tc.loss(a, b) + 50;
                L(b(:, 3) == 50) = NaN;
            end
            t = tc.verifyWarning(@() p5_link_check_rev1([], tc.workbook(), labels="P1_A", loss_fn=@raised_fails, ...
                ground_fn=@(la, ~) zeros(size(la))), "p2p:LinkCheckFailed");
            tc.verifyEqual(t.link_excess_shifted_db, 50, AbsTol=1e-3);
        end

        function link_check_uses_the_far_height(tc)
            % A links are at 40 m and look at 50 and 60 m, and the reverse
            seen = zeros(0, 2);
            function L = record(a, b)
                seen = [seen; a(:, 3), b(:, 3)];
                L = tc.loss(a, b);
            end
            p5_link_check_rev1([], tc.workbook(), loss_fn=@record, ground_fn=@(la, ~) zeros(size(la)));
            tc.verifyEqual(sortrows(seen), sortrows([50 40; 60 40; 40 50; 40 60]));   % [far, receiver]
        end

        function link_check_differences(tc)
            % A azimuth 10 degrees off through north (P2: 350 against 0),
            % length 5 km too long on P1, ground 40 m high at A
            function t = edit(t)
                t.A_AZI(2) = 350;
                t.LENGTH(1) = 25;
            end
            t = p5_link_check_rev1([], tc.workbook(@edit), loss_fn=@tc.loss, ground_fn=@(la, lo) 60 + 140*(la ~= 0 | lo ~= 10));
            tc.verifyEqual(t.azimuth_diff_deg, [0; -10; 0; 0], AbsTol=0.01);
            tc.verifyEqual(t.length_diff_km, [5; 0; 5; 0], AbsTol=1e-6);
            tc.verifyEqual(t.ground_diff_m, [40; 40; 0; 0]);
        end

        function link_check_missing_columns_and_short_links(tc)
            % No azimuth or length columns: NaN. A 0.5 km link isn't tested.
            function t = edit(t)
                t = removevars(t, ["A_AZI", "B_AZI", "LENGTH"]);
                [t.B_LAT_WGS84(1), t.B_LON_WGS84(1)] = reckon(0, 10, 0.5, 90, wgs84Ellipsoid("km"));
            end
            t = p5_link_check_rev1([], tc.workbook(@edit), loss_fn=@tc.loss, ground_fn=@(la, ~) zeros(size(la)));
            tc.verifyTrue(all(isnan([t.azimuth_diff_deg; t.length_diff_km])));
            tc.verifyEqual(t.link_status, ["under 1 km"; "tested"; "under 1 km"; "tested"]);
            tc.verifyEqual(isnan(t.link_excess_db), [true; false; true; false]);
        end

        function flags_one_at_a_time(tc)
            T = tc.flag_table();
            T.link_excess_db([1 2]) = [21; 21];
            T.link_excess_shifted_db([1 2]) = [2; 21];
            T.ground_diff_m(3) = -31;
            T.azimuth_diff_deg(4) = -6;
            T.length_diff_km(5) = 1.5;
            T.front_km(6) = 9;
            T.boundary_status(7) = "insufficient";
            F = p5_flags_rev1(T);
            tc.verifyEqual(F.flags, ["link blocked"; "link blocked"; "ground height"; "azimuth"; "link length"; ...
                "short main beam"; "search too short"; ""]);
            % Doesn't clear with a shift: first. Unflagged: no order.
            tc.verifyEqual(F.review_order(2), 1);
            tc.verifyEqual(sort(F.review_order(1:7)), (1:7).');
            tc.verifyTrue(isnan(F.review_order(8)));
        end

        function flags_at_the_limits(tc)
            % Exactly at each limit isn't flagged; a blocked link explains a short main beam
            T = tc.flag_table();
            T.link_excess_db(1) = 20; T.link_excess_shifted_db(1) = 20;
            T.ground_diff_m(2) = 30; T.azimuth_diff_deg(3) = 5; T.length_diff_km(4) = 1; T.front_km(5) = 10;
            T.front_km(6) = 5; T.link_excess_db(6) = 30; T.link_excess_shifted_db(6) = 30;
            T.link_excess_db(7) = NaN; T.link_status(7) = "under 1 km";
            F = p5_flags_rev1(T);
            tc.verifyEqual(F.flags, ["" ; ""; ""; ""; ""; "link blocked"; ""; ""]);
        end

        function zeros_are_labels(tc)
            % A zero can't go in a log fit: it gets its own label
            T = repmat(tc.flag_table(), 5, 1);
            T.data_label1 = "R" + (1:40).';
            T.place = (1:40).';
            T.front_km = 50*exp(0.1*sin((1:40).'));
            T.back_km = 40*exp(0.1*cos((1:40).'*2));
            T.back_km(1) = 0;
            T.front_km(2) = 0; T.link_status(2) = "under 1 km"; T.link_excess_db(2) = NaN;
            T.back_km(3) = 0.5;
            T.clip_cut(4) = true;
            F = p5_flags_rev1(T);
            tc.verifyEqual(F.labels(1), "back under first point");
            tc.verifyEqual(F.labels(2), "front under first point");
            tc.verifyEqual(F.labels(3), "unusual shape");
            tc.verifyEqual(F.labels(4), "cut by coast or border");
            tc.verifyEqual(nnz(F.labels ~= ""), 4);
        end

        function whole_part(tc)
            % S1 exceeds to 40 km, S2 to 20 km with azimuths 250 to 290 cut
            % away, S3 isn't finished. Boresights 0, 90 (the gap is behind).
            sites = struct(label={"S1", "S2", "S3"}, boresight={0, 90, 0}, req={140, 120, 140}, ...
                clip={[-1 -1], [250 290], [-1 -1]}, finished={true, true, false});
            csd = tc.rev(sites);
            rev = fullfile(tc.Tmp, "Rev77");
            tc.verifyError(@() part5_zone_visuals_rev1([], rev, csd), "p2p:Part5Inputs");   % S3
            out = part5_zone_visuals_rev1([], rev, csd, tf_finished_only=1);
            tc.verifyEqual(out.receivers.data_label1, ["S1"; "S2"]);
            tc.verifyEqual(out.receivers.front_km, [40; 20], AbsTol=1e-6);
            tc.verifyEqual(out.receivers.back_km, [40; NaN], AbsTol=1e-6);   % S2's back is cut away
            tc.verifyEqual(out.receivers.clip_cut, [false; true]);
            tc.verifyEqual(out.by_step_km(1, :), repmat(40, 1, 36), AbsTol=1e-6);
            tc.verifyEqual(out.summary.receivers, 2);
            tc.verifyEqual(out.summary.receivers_in_run, 3);
            g = tc.grid();
            tc.verifyEqual(out.stack.share(tc.cell_at(g, 0, 12)), 1);          % both exceed
            tc.verifyEqual(out.stack.share(tc.cell_at(g, 0, 32)), 0.5);        % only S1
            tc.verifyEqual(out.stack.known(tc.cell_at(g, 0, -40)), 1);         % S2 not simulated behind
            f = fullfile(tc.Tmp, "Rev77_part5");
            for name = ["part5_receivers.csv", "part5_review.csv", "part5_summary.csv", "part5_results.mat", ...
                    "V1_stack.png", "V2_front_back.png", "V3_distance_by_angle.png", "V4_groups.png", "V6_map.png", "V8_typical_zone.png", ...
                    "V9_contours.png", "V10_distance_curves.png", "V11_every_receiver.png", "V12_front_minus_back.png", ...
                    "V14_area_by_angle.png", "V15_area_drivers.png", "V16_needle_map.png"]
                tc.verifyTrue(isfile(fullfile(f, name)), name);
            end
            tc.verifyFalse(isfile(fullfile(f, "V7_people_by_angle.png")));     % no part 2 output
            tc.verifyError(@() part5_zone_visuals_rev1([], rev, csd, tf_finished_only=1, ...
                out_folder=fullfile(rev, "x")), "p2p:Part5Inputs");            % inside the Rev folder
        end

        function two_rev_folders(tc)
            % S2 failed in Rev77 and was run again as Rev78: the same results as one folder
            sites = struct(label={"S1", "S2"}, boresight={0, 90}, req={140, 120}, clip={[-1 -1], [250 290]}, finished={true, true});
            csd = tc.rev(sites);
            r77 = fullfile(tc.Tmp, "Rev77");
            one = part5_zone_visuals_rev1([], r77, csd, tf_figures=0);
            r78 = fullfile(tc.Tmp, "Rev78");
            copyfile(fullfile(r77, "S2"), fullfile(r78, "S2"));
            d = dir(fullfile(r78, "S2", "*77*"));
            for k = 1:numel(d)
                movefile(fullfile(d(k).folder, d(k).name), fullfile(d(k).folder, strrep(d(k).name, "77", "78")));
            end
            delete(fullfile(r77, "S2", "S2_ITM_77_dll_status.mat"));
            cell_sim_data = csd;
            save(fullfile(r77, "cell_sim_data.mat"), "cell_sim_data");
            cell_sim_data = csd([1 3], :);
            save(fullfile(r78, "cell_sim_data.mat"), "cell_sim_data");
            two = part5_zone_visuals_rev1([], [r77; r78], csd, tf_figures=0, out_folder=fullfile(tc.Tmp, "both"));
            tc.verifyEqual(two.receivers, one.receivers);
            tc.verifyEqual(two.stack, one.stack);
            tc.verifyError(@() part5_zone_visuals_rev1([], r77, csd, tf_figures=0), "p2p:Part5Inputs");
            tc.verifyError(@() part5_zone_visuals_rev1([], [r77; r78], csd, tf_figures=0, out_folder=fullfile(r78, "x")), "p2p:Part5Inputs");
        end

        function shares_places_and_groups(tc)
            % S1 and S3 exceed to 55 km, S2 to 20 km. S3 has no points at 60 to
            % 120 degrees. S1 and S2 share a place, S3 is above the band.
            sites = struct(label={"S1", "S2", "S3"}, boresight={0, 0, 0}, req={155, 120, 155}, ...
                clip={[-1 -1], [-1 -1], [60 120]}, finished={true, true, true});
            csd = tc.rev(sites);
            csd{4, 2} = csd{4, 2} + 1;
            csd{4, 8} = 7420;
            rev = fullfile(tc.Tmp, "Rev77");
            out = part5_zone_visuals_rev1([], rev, csd, tf_figures=0);
            g = tc.grid();
            east = tc.cell_at(g, 52, 0);
            north = tc.cell_at(g, 0, 32);
            tc.verifyEqual([out.stack.share(east), out.stack.known(east)], [0.5 2]);     % S3 left out
            tc.verifyEqual(out.stack.share(north), 2/3, AbsTol=1e-12);
            tc.verifyEqual(out.stack_place.share(north), 0.75, AbsTol=1e-12);            % (1/2 + 0 + 1)/2
            tc.verifyEqual(out.summary.places, 2);
            tc.verifyEqual([out.groups.receivers], [2 1 1 2 1 2]);
            tc.verifyTrue(isnan(out.groups(2).share(east)));                             % only S3: unknown
            % With S2 cut there too, 1 of 3 is known: under half, so blank
            f = fullfile(rev, "S2", "S2");
            [bs, d, az] = tc.polar_points(60);
            keep = az < 60 | az > 120;
            sim_array_list_bs = [bs(keep, :), repmat([25 62.5 1], nnz(keep), 1)];
            save(f + "_sim_array_list_bs.mat", "sim_array_list_bs");
            pathloss = 100 + d(keep);
            save(fullfile(rev, "S2", "ITM_pathloss_1_77_S2.mat"), "pathloss", "-append");
            out = part5_zone_visuals_rev1([], rev, csd, tf_figures=0);
            tc.verifyTrue(isnan(out.stack.share(east)));
        end

        function reliability_mitigation_and_clutter(tc)
            % Required 140 dB. Loss 100 + r at 10%, 110 + r at 50%, clutter 5 dB.
            % 10%, 0 dB: r <= 35. 50%, 10 dB: r <= 15.
            csd = tc.rev(struct(label="S1", boresight=0, req=140, clip=[-1 -1], finished=true));
            rev = fullfile(tc.Tmp, "Rev77");
            [~, d] = tc.polar_points(60);
            pathloss = [100 + d, 110 + d];
            save(fullfile(rev, "S1", "ITM_pathloss_1_77_S1.mat"), "pathloss", "-append");
            clutter_loss = repmat(5, numel(d), 2);
            part1_digest = "d1";
            save(fullfile(rev, "S1", "P2108_clutter_loss_1_77_S1.mat"), "clutter_loss", "part1_digest");
            csd(2, 13:14) = {[10 50], [0 10]};
            csd{2, 17} = 1;
            out = part5_zone_visuals_rev1([], rev, csd, tf_figures=0);
            tc.verifyEqual(out.receivers.front_km, 35, AbsTol=1e-6);
            out = part5_zone_visuals_rev1([], rev, csd, tf_figures=0, reliability=50, mitigation_dB=10);
            tc.verifyEqual(out.receivers.front_km, 15, AbsTol=1e-6);
            tc.verifyError(@() part5_zone_visuals_rev1([], rev, csd, reliability=90), "p2p:Part5Inputs");
        end

        function front_and_behind_in_the_summary(tc)
            % Exceeds only within 10 degrees of the main beam, out to 120 km
            csd = tc.rev(struct(label="S1", boresight=90, req=50, clip=[-1 -1], finished=true), 120);
            rev = fullfile(tc.Tmp, "Rev77");
            a = (0:359).';
            azi_required_pathloss = [a, 50 + 180*(abs(a - 90) <= 10), repmat(120, 360, 1)];
            save(fullfile(rev, "S1", "S1_azi_required_pathloss.mat"), "azi_required_pathloss");
            out = part5_zone_visuals_rev1([], rev, csd);
            tc.verifyEqual([out.summary.share_front_100km, out.summary.share_behind_100km], [1 0]);
            tc.verifyEqual([out.summary.front_median_km, out.summary.back_median_km], [120 0], AbsTol=1e-6);
        end

        function cut_by_the_clip(tc)
            % Exceeds to 40 km. Points stop at 30 km from 80 to 100 degrees: cut.
            % One empty degree with a 50 km reach is thinning: not cut.
            csd = tc.rev(struct(label={"S1", "S2"}, boresight={0, 0}, req={140, 140}, clip={[-1 -1], [250 250]}, finished={true, true}));
            rev = fullfile(tc.Tmp, "Rev77");
            [bs, d, az] = tc.polar_points(60);
            keep = ~(az >= 80 & az <= 100 & d > 30);
            sim_array_list_bs = [bs(keep, :), repmat([25 62.5 1], nnz(keep), 1)];
            save(fullfile(rev, "S1", "S1_sim_array_list_bs.mat"), "sim_array_list_bs");
            pathloss = 100 + d(keep);
            save(fullfile(rev, "S1", "ITM_pathloss_1_77_S1.mat"), "pathloss", "-append");
            azi_required_pathloss = [(0:359).', repmat(140, 360, 1), repmat(50, 360, 1)];
            save(fullfile(rev, "S2", "S2_azi_required_pathloss.mat"), "azi_required_pathloss");
            out = part5_zone_visuals_rev1([], rev, csd, tf_figures=0);
            tc.verifyEqual(out.receivers.clip_cut, [true; false]);
        end

        function workbook_must_match(tc)
            % P1_A and P2_A at 0 N 10 E with the workbook's far ends; then one wrong
            wb = tc.workbook();
            csd = tc.rev(struct(label={"P1_A", "P2_A"}, boresight={90, 0}, req={140, 140}, clip={[-1 -1], [-1 -1]}, finished={true, true}));
            links = readtable(wb, VariableNamingRule="preserve");
            csd(2:3, [2 3]) = {0, 10; 0, 10};
            csd(2:3, [9 10]) = num2cell([links.B_LAT_WGS84, links.B_LON_WGS84]);
            rev = fullfile(tc.Tmp, "Rev77");
            check = @(varargin) p5_link_check_rev1(varargin{:}, loss_fn=@(a, b) tc.loss(a, b) + 50, ground_fn=@(la, ~) zeros(size(la)));
            out = part5_zone_visuals_rev1([], rev, csd, workbook=wb, link_check_fn=check, tf_figures=0);
            tc.verifyEqual(out.receivers.link_km, [20; 30], AbsTol=1e-6);
            tc.verifyTrue(all(contains(out.receivers.flags, "link blocked")));
            csd{3, 9} = csd{3, 9} + 0.01;
            tc.verifyError(@() part5_zone_visuals_rev1([], rev, csd, workbook=wb, link_check_fn=check), "p2p:Part5Inputs");
        end

        function one_bad_link_costs_only_itself(tc)
            % Terrain fails for the 30 km link; the 20 km link still has a value
            function L = fails(a, b)
                L = tc.loss(a, b);
                if any(distance(a(:, 1), a(:, 2), b(:, 1), b(:, 2), wgs84Ellipsoid("km")) > 25)
                    error("itm:terrain:NoCoverage", "no tile");
                end
            end
            t = tc.verifyWarning(@() p5_link_check_rev1([], tc.workbook(), loss_fn=@fails, ground_fn=@(la, ~) zeros(size(la))), "p2p:LinkCheckFailed");
            tc.verifyEqual(t.link_status, ["tested"; "failed"; "tested"; "failed"]);
            tc.verifyEqual(isnan(t.link_excess_db), [false; true; false; true]);
        end

        function text_azimuths_are_read(tc)
            function t = edit(t)
                t.A_AZI = ["100"; "n/a"];
            end
            t = p5_link_check_rev1([], tc.workbook(@edit), loss_fn=@tc.loss, ground_fn=@(la, ~) zeros(size(la)));
            tc.verifyEqual(t.azimuth_diff_deg, [10; NaN; 0; 0], AbsTol=0.01);
        end

        function relative_rev_folder_is_guarded(tc)
            csd = tc.rev(struct(label="S1", boresight=0, req=140, clip=[-1 -1], finished=true));
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(tc.Tmp));
            tc.verifyError(@() part5_zone_visuals_rev1([], "Rev77", csd, out_folder=fullfile(tc.Tmp, "Rev77", "x")), "p2p:Part5Inputs");
        end

        function people_counted_once(tc)
            % Two finished sites at one place, both covering tracts 1 and 2.
            % S1 (140 dB) has the larger margin, so it gets both.
            % Tract 1: 10 km north, 100 people. Tract 2: 15 km east, 30 people.
            % S1's antenna points to 90: tract 1 is at 90 degrees, tract 2 at 0.
            sites = struct(label={"S1", "S2"}, boresight={90, 0}, req={140, 120}, clip={[-1 -1], [-1 -1]}, finished={true, true});
            csd = tc.rev(sites);
            rev = fullfile(tc.Tmp, "Rev77");
            [la, lo] = reckon(tc.Rx(1), tc.Rx(2), [10; 15; 300], [0; 90; 0], wgs84Ellipsoid("km"));
            census = [[11; 12; 13], la, lo, [100; 30; 7]];
            for s = ["S1", "S2"]
                zones = table(0, 50, {[11; 12]}, "pass", VariableNames=["mitigation_dB", "reliability", "geoids_radial", "boundary_status"]);
                save(fullfile(rev, s, s + "_ITM_77_zones.mat"), "zones");
            end
            out = part5_zone_visuals_rev1([], rev, csd, census=census);
            tc.verifyEqual(sum(out.people), 130);
            tc.verifyEqual(out.people(1), 30);              % 0 to 5 degrees
            tc.verifyEqual(out.people(19), 100);            % 90 to 95 degrees
            tc.verifyTrue(isfile(fullfile(tc.Tmp, "Rev77_part5", "V7_people_by_angle.png")));
            % A tie stays with the first receiver
            azi_required_pathloss = [(0:359).', repmat(140, 360, 1), repmat(60, 360, 1)];
            save(fullfile(rev, "S2", "S2_azi_required_pathloss.mat"), "azi_required_pathloss");
            tie = part5_zone_visuals_rev1([], rev, csd, census=census, tf_figures=0);
            tc.verifyEqual(tie.people, out.people);
            % Without part 2's zones, the old V7 goes
            delete(fullfile(rev, "S1", "S1_ITM_77_zones.mat"));
            part5_zone_visuals_rev1([], rev, csd, census=census, tf_figures=0);
            tc.verifyFalse(isfile(fullfile(tc.Tmp, "Rev77_part5", "V7_people_by_angle.png")));
        end

        function figure_numbers(tc)
            out = tc.results();
            N = p5_figure_numbers_rev1(out);
            % Front: 40 60 80 80 (six each), median 70. Behind: 20 40 60 100, median 50
            tc.verifyEqual(N.typical(2, [1 19]), [70 50]);
            tc.verifyEqual(N.reach50, [40 20]);
            tc.verifyEqual(N.over100, [0 0.25 0.25]);                % only shape 4, behind
            % Longest first: shape 4. Column 1 is -180, 19 is the main beam
            tc.verifyEqual(N.rows(1, [1 2 19]), [100 80 80]);
            tc.verifyEqual(N.rows(end, [1 19]), [20 40]);
            tc.verifyEqual(N.gap_km, [repmat(20, 18, 1); repmat(-20, 6, 1)]);
            tc.verifyEqual(N.family, repelem((1:4).', 6));
            tc.verifyEqual(N.family_km(4, [1 10 19]), [80 80 100]);
            tc.verifyEqual(sum(N.area_share, "all"), 1, AbsTol=1e-12);
            tc.verifyEqual(sum(N.area_share(:, 3:5), "all"), 0);     % nothing past 50 km
            % Area rises with ground height, falls with antenna height; FDR is constant
            tc.verifyEqual(N.rho(1:2), [1 -1], AbsTol=1e-12);
            tc.verifyTrue(isnan(N.rho(4)));
            tc.verifyEqual([numel(N.link_db), nnz(N.link_db > 20), nnz(N.stays)], [23 2 1]);
            tc.verifyEqual(N.link_db(N.stays), 40);
            tc.verifyEqual(N.title.V12, "At 6 of 24 receivers, the zone is longer behind the antenna than in front");
            tc.verifyEqual(N.title.V17, "2 of 23 links lose more than 20 dB over free space, or 1 after a small shift");
            tc.verifySubstring(N.title.V15, "ground height goes most closely");
            weak = out;
            weak.receivers.area_km2 = 1000*(1 + mod((1:24).'*7, 24));   % 7k mod 24: no trend with height
            weak.receivers.ant_diamter_m(:) = 1;
            W = p5_figure_numbers_rev1(weak);
            tc.verifyLessThan(max(abs(W.rho)), 0.4);
            tc.verifySubstring(W.title.V15, "None of four");
            again = p5_figure_numbers_rev1(out);
            tc.verifyEqual(again.family, N.family);                  % its own seed
        end

        function area_in_the_right_band(tc)
            % One cell at 60 km, 90 degrees: band 3 (45 to 90 is up to 90) or 4
            out = tc.results();
            out.stack.share(:) = 0;
            out.stack.share(tc.cell_at(tc.grid(), 60, 4)) = 1;       % 86 degrees, 60.1 km
            N = p5_figure_numbers_rev1(out);
            [i, j] = find(N.area_share);
            tc.verifyEqual([i j], [3 3]);
            out.stack.share(tc.cell_at(tc.grid(), 60, 4)) = 0;
            out.stack.share(tc.cell_at(tc.grid(), 0, -200)) = 1;     % straight behind, 200 km
            N = p5_figure_numbers_rev1(out);
            [i, j] = find(N.area_share);
            tc.verifyEqual([i j], [5 5]);
        end

        function all_ten_figures(tc)
            f = p5_more_figures_rev1(tc.results(), tc.Tmp);
            tc.verifyEqual(numel(f), 10);
            tc.verifyTrue(all(isfile(f)));
        end

        function figures_for_one_receiver(tc)
            % One receiver, with no points behind it and no link check: no
            % shape families and no link figure, so eight figures
            out = tc.results();
            out.receivers = out.receivers(1, :);
            out.receivers.back_km = NaN;
            out.receivers.link_excess_db = NaN;
            out.by_step_km = out.by_step_km(1, :);
            out.by_step_km(15:23) = NaN;
            f = p5_more_figures_rev1(out, tc.Tmp);
            tc.verifyEqual(numel(f), 8);
            tc.verifyTrue(all(isfile(f)));
            % No points in front either
            out.receivers.front_km = NaN;
            out.by_step_km(:) = NaN;
            tc.verifyEqual(numel(p5_more_figures_rev1(out, tc.Tmp)), 8);
        end

        function old_path_loss_is_refused(tc)
            sites = struct(label="S1", boresight=0, req=140, clip=[-1 -1], finished=true);
            csd = tc.rev(sites);
            rev = fullfile(tc.Tmp, "Rev77");
            f = fullfile(rev, "S1", "ITM_pathloss_1_77_S1.mat");
            part1_digest = "old";
            save(f, "part1_digest", "-append");
            tc.verifyError(@() part5_zone_visuals_rev1([], rev, csd), "p2p:Part5Inputs");
        end
    end
end
