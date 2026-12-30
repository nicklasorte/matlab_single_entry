classdef test_part0_land_rev1 < matlab.unittest.TestCase
    %TEST_PART0_LAND_REV1 land_rule and land_min_elev_m, from Part 0 to the radial zone.
    %   Made-up sites and, in most tests, made-up elevations.
    %   DRAFT//PRE-DECISIONAL.

    properties
        Tmp
    end
    properties (Constant)
        Header = ["data_label1", "land_rule", "land_min_elev_m"]
        Lat = 38.5 + zeros(5, 1)
        Lon = -98.5 + (1:5).'/10
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = [folders; fullfile(root, "src"); fullfile(root, "tests"); fullfile(fileparts(root), "ras", "src")].'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
        end
    end
    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Static)
        function csd = rows(varargin)
            % test_part0_grid_site_rev1's site: a 30 km radius and a flat gain,
            % with the land columns, blank unless given
            extra = cell(nargin, 2);
            for k = 1:nargin
                s = varargin{k};
                for f = ["land_rule", "land_min_elev_m"]
                    if isfield(s, f)
                        extra{k, 1 + (f == "land_min_elev_m")} = s.(f);
                        s = rmfield(s, f);
                    end
                end
                varargin{k} = s;
            end
            csd = [test_part0_grid_site_rev1.rows(varargin{:}), [{'land_rule', 'land_min_elev_m'}; extra]];
        end
        function [z, info] = coast(lat, lon, edge)
            % Land at 100 m west of a line, and sea (0 m) from it on
            z = 100*(lon < edge);
            info = struct(source_code=ones(size(lat)));
        end
        function [z, info] = bay(lat, lon, km)
            % Land at 100 m. From 60 to 120 degrees, no data for the first km
            [d, az] = distance(38.5, -98.5, lat, lon, wgs84Ellipsoid("km"));
            water = az >= 60 & az <= 120 & d <= km;
            z = 100*~water;
            info = struct(source_code=double(~water));
        end
        function v = value(rev, label, name)
            v = load(fullfile(rev, label, label + "_" + name + ".mat")).(name);
        end
    end
    methods
        function [r, rev] = go(tc, csd, elevation_fn, varargin)
            rev = fullfile(tc.Tmp, "Rev7");
            if ~isfolder(rev)
                mkdir(rev);
            end
            r = part0_sim_points_rev15(1, rev, csd, table(), elevation_fn=elevation_fn, varargin{:});
        end
        function keep = five(tc, rule, low, z, source)
            % Five points with these elevations and source codes
            keep = part0_land_filter_rev1(1, tc.Header, {'S', rule, low}, "S", tc.Lat, tc.Lon, ...
                elevation_fn=@(~, ~) deal(z(:), struct(source_code=source(:)))).';
        end
    end

    methods (Test)
        function rules_point_by_point(tc)
            % Elevations 0 (sea), 5, -2 (land under sea level), 0.5, 7. The
            % last has no data
            z = [0 5 -2 0.5 7];
            source = [1 1 1 1 0];
            tc.verifyEqual(tc.five('terrain', [], z, source), logical([0 1 1 1 0]));
            tc.verifyEqual(tc.five('terrain', 0.5, z, source), logical([0 1 0 0 0]));
            tc.verifyEqual(tc.five('terrain', -2, z, source), logical([0 1 0 1 0]));
            tc.verifyEqual(tc.five('us_land', NaN, z, source), logical([0 1 1 1 0]));       % Kansas
            tc.verifyEmpty(tc.five('', missing, z, source));
            tc.verifyEmpty(part0_land_filter_rev1(1, "data_label1", {'S'}, "S", 1, 1));
        end

        function mistakes_stop(tc)
            id = "p2p:Part0Land";
            z = ones(1, 5);
            tc.verifyError(@() tc.five('Terrain', [], z, z), id);
            tc.verifyError(@() tc.five('yes', [], z, z), id);
            tc.verifyError(@() tc.five(1, [], z, z), id);
            tc.verifyError(@() tc.five('', 0.5, z, z), id);                % a limit that nothing would use
            tc.verifyError(@() tc.five('terrain', 'low', z, z), id);
            tc.verifyError(@() tc.five('terrain', [1 2], z, z), id);
            tc.verifyError(@() tc.five('terrain', [], 0*z, z), id);        % every point in the sea
            % Next to a run's own filter, and in the aggregate's modes
            csd = tc.rows(struct(land_rule='terrain'));
            tc.verifyError(@() tc.go(csd, function_handle.empty, point_filter_fn=@(~, bs, ~) bs, point_filter_sha="x"), "agg:Part0NotSupported");
            tc.verifyError(@() tc.go([csd, {'tx_source'; 'base_stations'}], function_handle.empty), "agg:Part0NotSupported");
        end

        function sea_points_go_and_the_rest_are_renumbered(tc)
            % S1 drops the sea east of -98.4, S2 keeps every point
            sea = @(la, lo) tc.coast(la, lo, -98.4);
            [~, rev] = tc.go(tc.rows(struct(land_rule='terrain'), struct()), sea);
            a = tc.value(rev, "S1", "sim_array_list_bs");
            b = tc.value(rev, "S2", "sim_array_list_bs");
            tc.verifyEqual(a(:, 1:4), b(b(:, 2) < -98.4, 1:4));
            tc.verifyLessThan(size(a, 1), 0.8*size(b, 1));
            tc.verifyEqual(a(:, 5), (1:size(a, 1)).');
            f = tc.value(rev, "S1", "land_filter");
            tc.verifyEqual([f.lat f.lon], b(:, 1:2));
            tc.verifyEqual(f.n_sea, size(b, 1) - size(a, 1));
            tc.verifyFalse(isfile(fullfile(rev, "S2", "S2_land_filter.mat")));
        end

        function another_coast_computes_the_site_again(tc)
            csd = tc.rows(struct(land_rule='terrain'), struct());
            [~, rev] = tc.go(csd, @(la, lo) tc.coast(la, lo, -98.4));
            r = tc.go(csd, @(la, lo) tc.coast(la, lo, -98.4));
            tc.verifyEqual(r.status, ["skipped"; "skipped"]);
            % The land is higher, and the coast is where it was: nothing to do
            r = tc.go(csd, @(la, lo) taller(la, lo));
            tc.verifyEqual(r.status, ["skipped"; "skipped"]);
            n = size(tc.value(rev, "S1", "sim_array_list_bs"), 1);
            r = tc.go(csd, @(la, lo) tc.coast(la, lo, -98.45));
            tc.verifyEqual(r.status, ["computed"; "skipped"]);
            tc.verifyLessThan(size(tc.value(rev, "S1", "sim_array_list_bs"), 1), n);
            % A lost record, and a rule that is taken out
            delete(fullfile(rev, "S1", "S1_land_filter.mat"));
            r = tc.go(csd, @(la, lo) tc.coast(la, lo, -98.45));
            tc.verifyEqual(r.status, ["computed"; "skipped"]);
            tc.go(tc.rows(struct(), struct()), @(la, lo) tc.coast(la, lo, -98.45));
            tc.verifyFalse(isfile(fullfile(rev, "S1", "S1_land_filter.mat")));

            function [z, info] = taller(la, lo)
                [z, info] = tc.coast(la, lo, -98.4);
                z = 3*z;
            end
        end

        function canada_goes_with_us_land(tc)
            % A made-up site near Buffalo, on dry land everywhere. us_land drops
            % Fort Erie's side (42.9, -79.1) and keeps Buffalo's (42.9, -78.75)
            dry = @(la, ~) deal(100 + 0*la, struct(source_code=ones(size(la))));
            row = @(rule) {'S', rule, []};
            la = [42.9; 42.9; 43.6];
            lo = [-79.1; -78.75; -79.4];
            tc.verifyEqual(part0_land_filter_rev1(1, tc.Header, row('us_land'), "S", la, lo, elevation_fn=dry), [false; true; false]);
            tc.verifyEqual(part0_land_filter_rev1(1, tc.Header, row('terrain'), "S", la, lo, elevation_fn=dry), true(3, 1));
        end

        function same_points_as_the_radio_astronomy_filter(tc)
            % Real terrain on the Texas coast, against ras_land_points_rev1
            tc.assumeTrue(isfolder(getenv("MATLAB_ITM_TERRAIN_DIR")), "Set MATLAB_ITM_TERRAIN_DIR.");
            at = struct(base_protection_pts=[29.05 -95.15 10], base_polygon=[29.05 -95.15], sim_radius_km=15);
            ruled = at;
            ruled.land_rule = 'terrain';
            [~, rev] = tc.go(tc.rows(ruled, at), function_handle.empty);
            whole = tc.value(rev, "S2", "sim_array_list_bs");
            want = ras_land_points_rev1(1, whole, "S2");
            tc.verifyEqual(tc.value(rev, "S1", "sim_array_list_bs"), want);
            tc.verifyLessThan(size(want, 1), 0.95*size(whole, 1));
        end

        function a_bay_isnt_taken_for_thinning(tc)
            % Every direction's points run from 1 to 60 km. From 60 to 120
            % degrees the first 25 km are water, and nothing past them is over
            % the limit. Elsewhere, points to 40 km are over it. Without the
            % whole grid, the bay's directions are filled to 26 km. With it,
            % they stay at 1 km, as directions with a point close in do
            [az, r] = ndgrid(0:359, 1:60);
            [la, lo] = reckon(38.5, -98.5, km2deg(r(:) - 1e-6), az(:));
            in_bay = az(:) >= 60 & az(:) <= 120;
            m = 40 - r(:);
            m(in_bay) = -1;
            use = ~(in_bay & r(:) <= 25);
            far = @(z) round(deg2km(distance(38.5, -98.5, z.polygon{1}(1:360, 1), z.polygon{1}(1:360, 2))));
            old = far(p2_radial_zones_rev1([38.5 -98.5], [la(use) lo(use)], m(use), 0, 1));
            new = far(p2_radial_zones_rev1([38.5 -98.5], [la(use) lo(use)], m(use), 0, 1, 1, [la lo]));
            tc.verifyEqual(old(63:119), repmat(26, 57, 1));
            tc.verifyEqual(new(63:119), ones(57, 1));
            tc.verifyEqual(new([1:59, 123:360]), repmat(40, 297, 1));
            % The whole grid with nothing dropped gives the zone without it
            a = p2_radial_zones_rev1([38.5 -98.5], [la lo], m, [0 10], 1);
            tc.verifyEqual(p2_radial_zones_rev1([38.5 -98.5], [la lo], m, [0 10], 1, 1, [la lo]), a);
        end

        function parts_0_to_2_with_a_bay(tc)
            % A bay of 12 km from 60 to 120 degrees, and a run without it. The
            % points kept in Part 2 are the dry ones over the limit, and Part 2
            % runs again when only the whole grid changes
            tc.assumeTrue(isfolder(getenv("MATLAB_ITM_TERRAIN_DIR")), "Set MATLAB_ITM_TERRAIN_DIR.");
            s = struct(sim_radius_km=20, bs_eirp_reductions=20, rx_ant_gain_mb=0, FreqMHz=7200, Noise_TempK=290);
            ruled = s;
            ruled.land_rule = 'terrain';
            csd = tc.rows(ruled, s);
            [~, rev] = tc.go(csd, @(la, lo) tc.bay(la, lo, 12));
            reliability = 50; %#ok<NASGU> saved by name
            save(fullfile(rev, "reliability.mat"), "reliability");
            part1_calc_pathloss_clutter2108_dist_max64_rev18(1, rev, 0, 1, csd, 0, 0, 0)
            part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(1, rev, csd, 0, 0)
            zones = @(k) load(fullfile(rev, "S" + k, "S" + k + "_ITM_7_zones.mat")).zones;
            f = tc.value(rev, "S1", "land_filter");
            all_loss = load(fullfile(rev, "S2", "ITM_pathloss_1_7_S2.mat")).pathloss;
            need = tc.value(rev, "S2", "azi_required_pathloss");
            over = all_loss <= need(1, 2);
            tc.assertGreaterThan(nnz(over & ~f.keep), 5);                  % the bay matters
            tc.verifyEqual(zones(2).n_kept, nnz(over));
            tc.verifyEqual(zones(1).n_kept, nnz(over & f.keep));
            tc.verifyLessThan(zones(1).radial_filled, 360);
            % A record that doesn't match the points stops Part 2
            land_filter = f;
            land_filter.keep(find(f.keep, 1)) = false; %#ok<STRNU> saved by name
            save(fullfile(rev, "S1", "S1_land_filter.mat"), "land_filter");
            tc.verifyError(@() part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev16(1, rev, csd, 0, 0), "p2p:Part2Failed");
        end
    end
end
