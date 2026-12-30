function [h, names] = part0_code_sha256_rev1(folder, names)
%PART0_CODE_SHA256_REV1 SHA-256 of the code that Part 0 runs, or of other files.
%   [h, names] = PART0_CODE_SHA256_REV1(mode) hashes the name and text of
%   each function in this folder that part0_sim_points_rev15 uses for
%   mode: base_stations (the default), ue_grid, or grid. Each site's _sim_inputs.mat
%   holds it, so results of older code aren't taken for current ones. Line
%   ends don't count, because git can change them. A change for one mode
%   doesn't touch the sites of the other.
%   h = PART0_CODE_SHA256_REV1(folder, names) hashes other files. A name that
%   isn't in folder is looked up on the path.
%
%   A compiled app can't read its source. There, h is "compiled app" and the
%   matlab_single_entry commit in its build info (p2p_pinned_commit_rev1), as
%   in Part 1, so a site made by another build is computed again. Tests compare the two
%   lists with matlab.codetools.requiredFilesAndProducts, which is too slow
%   to call on every run. The functions in lib, which nobody edits, aren't
%   hashed, and neither are the pinned antenna patterns.
%
%   Built-ins: fileread, java.security.MessageDigest (keyHash considered; it
%   changes from session to session).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    folder (1, 1) string = "base_stations"
    names (:, 1) string = strings(0, 1)
end
if ismember(folder, ["base_stations", "ue_grid", "grid"]) && isempty(names)
    names = ["cell_option_rev1"; "check_option_names_rev1"; "new_pattern_name_rev1"; "claim_host_rev1"; "claim_is_dead_rev1"; "claim_take_rev1"; "drop_mitigation_column_rev1"; ...
        "p2p_pinned_commit_rev1"; "p2p_read_dependencies_rev1"; "p2p_trace_rev1"; "p2p_waitbar_rev1"; "part0_code_sha256_rev1"; "part0_is_current_rev1"; "part0_land_is_current_rev1"; ...
        "part0_sim_points_rev15"; "part0_site_files_rev1"; "part0_site_folder_rev1"; "process_rand_stream_rev1"; "stable_hash_rev1"; ...
        "rx_horizon_gain_rev3"; "s580_ap30b_pattern_rev3"; "save_atomic_rev1"; "server_status_rev3"];
    names = sort([names; own_names(folder)]);
    folder = fileparts(mfilename("fullpath"));
end
md = java.security.MessageDigest.getInstance("SHA-256");
if isdeployed
    h = "compiled app " + p2p_pinned_commit_rev1("matlab_single_entry");
    return
end
for name = names.'
    file = fullfile(folder, name + ".m");
    if ~isfile(file)
        file = which(name);
    end
    text = erase(fileread(file), char(13));
    md.update(unicode2native([char(name), newline, text, newline], "UTF-8"));
end
h = string(lower(reshape(dec2hex(typecast(md.digest(), "uint8"), 2).', 1, [])));
end

function names = own_names(mode)
if mode == "grid"
    names = ["base_buffer_azi_multi_rev5"; "curvspace_app_rev2"; "grid_points_app_rev2"; "grid_points_hybrid_rev1"; ...
        "hybrid_crop_poly_rev1"; "hybrid_inside_area_rev1"; "hybrid_merge_points_rev1"; "hybrid_radial_azimuths_rev1"; ...
        "hybrid_radial_points_rev1"; "hybrid_radial_reach_rev1"; "hybrid_sim_area_rev1"; "hybrid_square_lattice_rev1"; ...
        "hybrid_square_points_rev1"; "hybrid_thin_radials_rev1"; "location_sim_inputs_rev2"; "p2p_site_grid_spacing_rev1"; ...
        "part0_appendix8_azi_gain_rev2"; "part0_appendix8_pattern_rev1"; "part0_dpa_threshold_rev1"; "part0_f1245_pattern_rev1"; ...
        "part0_free_space_reach_rev1"; "part0_grid_points_rev2"; "part0_grid_site_rev1"; "part0_land_filter_rev1"; "part0_min_dist_rev1"; "part0_on_the_sea_rev1"; "part0_us_boundary_rev1"; "file_sha256_rev1"; "part0_rx_pattern_rev1"; ...
        "reach_bound_lookup_rev1"; "reach_bound_rev1"; "rx_limit_rev1"; "sector_gain_rev1"; "wrapper_grid_points_rev3_outside_USA"];
else
    names = ["file_sha256_rev1"; "part0_base_stations_rev3"; "part0_on_the_sea_rev1"; "part0_reset_part2_rev1"; "part0_sim_array_rev1"; ...
        "part0_towers_in_range_rev1"; "part0_tx_geometry_rev1"; "part0_ue_grid_rev1"; "part0_us_boundary_rev1"];
end
end
