# Function inventory

DRAFT//PRE-DECISIONAL. Generated December 9, 2026, by a static trace of
function names from `wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17`
(Generic_Bugsplat `2b6caf4`) and `init_sim_folders_run_NSF_7ghz_rev1`
(7GHz_NSF_RadioAstro `2206cab`), plus `geo_sat_calc_rev1`, which the FSS_Neighborhood rev25 init (`af0f1ed`)
calls for the `cell_sim_data` header this plan adopts; resolved against
Basic_Functions
`a16f680`, General_Movelist `a00157b`, general_terrestrial_pathloss
`17e5134`, and Generic_Bugsplat `2b6caf4`.

How to read it:

- **Repository (copies):** every repository that holds a file of that
  name. "Copies differ" means the files aren't identical; M0 picks one.
- **Server issues found:** `pause` (waits for a key), `cd`, `hardpath`
  (`C:\` or `Z:\`), `COMPUTERNAME` (empty on Linux), `NET` (SEADLib .NET
  assembly, Windows only), `basemap` (downloads map tiles).
- Every function marked reuse or server-safe is copied into `lib/`
  unchanged (`data/SOURCES.md`); server-safe revisions go in `src/`.
- The trace misses functions called only through strings. M0 confirms the
  list with `matlab.codetools.requiredFilesAndProducts` in MATLAB.

| Function | Repository (copies) | Server issues found | Plan |
|---|---|---|---|
| `ITMP2P_mechanism_rev4_embed_height` | general_terrestrial_pathloss | NET | Kept as is behind `tf_itm_dll` = 1 (Windows); `itm_p2p_mechanism_rev1` (matlab_itm) when 0, the default |
| `P2001_mechanism_rev1` | general_terrestrial_pathloss | NET | Not used in rev 1 (ITM only); later `itu_p2001` repo |
| `ParForWaitbarCreateMH_time` | Basic_Functions, General_Movelist, Generic_Bugsplat, general_terrestrial_pathloss (copies differ) | none | Reuse as is (`lib/`) |
| `ParForWaitbarProgressMH_time` | Basic_Functions, General_Movelist, Generic_Bugsplat, general_terrestrial_pathloss (copies differ) | none | Reuse as is (`lib/`) |
| `TIREM5_mechanism_angles_rev4` | general_terrestrial_pathloss | NET | Not used in rev 1 (ITM only); later `matlab_tirem` repo |
| `base_buffer_azi_multi_rev4` | Generic_Bugsplat | basemap | Reuse; offline basemap check (M6) |
| `binary_shape_merge_rev1` | Basic_Functions | none | Reuse as is (`lib/`) |
| `calc_antenna_f1245_rev1` | General_Movelist | none | Reuse as is (`lib/`) |
| `calc_azi_pathloss_rev1` | Generic_Bugsplat | pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `census2020_xor_poly_miti_rev2` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `check_ml_toolbox` | Basic_Functions, General_Movelist, Generic_Bugsplat, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `check_parallel_toolbox` | Basic_Functions, General_Movelist, Generic_Bugsplat, general_terrestrial_pathloss (copies differ) | none | Reuse as is (`lib/`) |
| `check_rev_folders` | Basic_Functions, Generic_Bugsplat, general_terrestrial_pathloss (copies differ) | cd | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `check_tirem_rev1` | general_terrestrial_pathloss | pause | Not used in rev 1 (ITM only) |
| `checkout_cell_status_rev1` | Basic_Functions | pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `clutter_p2108_50` | general_terrestrial_pathloss | none | Not copied: itu_p2108 (`p2108_terrestrial_rev1`) |
| `convert_polyshape2geopolyshape` | Basic_Functions | none | Reuse as is (`lib/`) |
| `create_save_load_azi_required_pathloss_rev2` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `create_save_load_wider_keyhole_rev2` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `create_wider_keyhole_rev1` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `curvspace_app` | Basic_Functions, Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `disp_TextArea_PastText` | Basic_Functions | none | Reuse as is (`lib/`) |
| `disp_multifolder` | Basic_Functions, general_terrestrial_pathloss (copies differ) | none | Reuse as is (`lib/`) |
| `disp_progress` | Basic_Functions, Generic_Bugsplat, general_terrestrial_pathloss (copies differ) | none | Reuse as is (`lib/`) |
| `disp_randfolder` | Basic_Functions, General_Movelist, general_terrestrial_pathloss (copies differ) | none | Reuse as is (`lib/`) |
| `find_points_inside_contour_two_step` | Basic_Functions | none | Reuse as is (`lib/`) |
| `find_refrac_itu452_par_GUI` | general_terrestrial_pathloss | none | Reuse as is when `tf_itm_dll` = 1 (SEADLib path calls it); not used when 0 (matlab_itm finds N0 per path) |
| `find_tropo_itu617_parfor_GUI` | general_terrestrial_pathloss | none | Reuse as is when `tf_itm_dll` = 1 (SEADLib path calls it); not used when 0 (matlab_itm finds the climate per path) |
| `finish_cell_status_rev1` | Basic_Functions | none | Reuse as is (`lib/`) |
| `fix_inf_pathloss_rev1` | general_terrestrial_pathloss | pause | Needed for `tf_itm_dll` = 1 (SEADLib's 1000, 1, and 999 dB values). Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `geo_buffer_azi_rev1` | Basic_Functions | none | Reuse as is (`lib/`) |
| `get_rev_folder_number` | Basic_Functions | cd | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `get_txt_value_GUI` | Basic_Functions, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `grid_points_app` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `horizontal_antenna_loss_app` | General_Movelist | none | Reuse as is (`lib/`) |
| `init_sim_folders_run_NSF_7ghz_rev1` | 7ghz_nsf_radioastro | basemap, cd | Pattern for `init_sim_folder_single_entry_rev1` (new); its run variables and header kept |
| `itm_area_dist_array_sea_rev2` | general_terrestrial_pathloss | NET | Kept as is behind `tf_itm_dll` = 1 (Windows); `itm_area_rev1` (matlab_itm) when 0, the default |
| `load_data_FreqMHz` | General_Movelist, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `load_data_Tpol` | General_Movelist, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `load_data_bs_eirp_reductions` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `load_data_cell_sim_data` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `load_data_confidence` | General_Movelist, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `load_data_grid_spacing` | General_Movelist, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `load_data_mitigation_dB` | General_Movelist | none | Reuse as is (`lib/`) |
| `load_data_reliability` | General_Movelist, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `load_data_sim_scale_factor` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `load_data_tf_clutter` | general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `load_data_tx_height_m` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `load_full_excel_rev1` | Basic_Functions | none | Reuse as is (init only, desktop) |
| `load_full_pathloss_info_multi_rel_rev3` | general_terrestrial_pathloss | pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `map_multi_contours_rev1` | Basic_Functions | basemap | Reuse; offline basemap check (M6) |
| `matlab_longley_rice_angles_rev2` | general_terrestrial_pathloss | none | Not used: matlab_itm replaces it |
| `nearestpoint_app` | Basic_Functions, General_Movelist, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `p2108_terrestrial_clutter_loss_vector` | general_terrestrial_pathloss | none | Not copied: itu_p2108 (`p2108_terrestrial_rev1`) |
| `parfor_rand_parchunk_PropModel_precheck_order_rev9` | general_terrestrial_pathloss | pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `part0_grid_pts_azi_pathloss_folders_rev10_custant` | Generic_Bugsplat | basemap, cd, pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `part0_grid_pts_azi_pathloss_folders_rev7_custant` | Generic_Bugsplat | basemap, cd, pause | Superseded by rev10 |
| `part1_calc_pathloss_clutter2108_dist_max64_rev14` | general_terrestrial_pathloss | cd, pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `part1_calc_pathloss_clutter2108_max64_rev13` | general_terrestrial_pathloss | cd, pause | Superseded by rev14 |
| `part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev14` | Generic_Bugsplat | basemap, cd, pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `pea_impact_overlap_xor_2020_rev2` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `persistent_delete_rev1` | Basic_Functions, general_terrestrial_pathloss (copies differ) | none | Reuse as is (`lib/`) |
| `persistent_var_exist_with_corruption` | Basic_Functions, General_Movelist, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `plasma` | Basic_Functions, Generic_Bugsplat, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `plot_multi_radial_zones_reli_geoplot_rev5` | Generic_Bugsplat | basemap | Reuse; offline basemap check (M6) |
| `plot_multi_zones_reli_geoplot_rev4` | Generic_Bugsplat | basemap | Reuse; offline basemap check (M6) |
| `plot_nationwide_poly_miti_rev2_filename` | Generic_Bugsplat | basemap | Reuse; offline basemap check (M6) |
| `plot_nationwide_single_overlap_rev2_filename` | Generic_Bugsplat | basemap | Reuse; offline basemap check (M6) |
| `plot_pathloss_heatmat_reli_geoplot_rev3` | general_terrestrial_pathloss | basemap | Reuse; offline basemap check (M6) |
| `plot_pea_overlap_2023_rev3_filename` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `plot_prop_mechanism_heatmap_geoplot_rev2` | general_terrestrial_pathloss | basemap | Reuse; offline basemap check (M6) |
| `plot_zone_miti_reli_radial_multi_geoplot_rev5` | Generic_Bugsplat | basemap, pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `polymerge_multi_miti_rev1` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `radial_bound_rev2` | Basic_Functions | none | Reuse as is (`lib/`) |
| `scrap_data_pop_geo_id_pea_2023_rev9` | Generic_Bugsplat | basemap, cd, pause | Superseded by rev12_zone |
| `scrap_data_pop_geo_id_pea_ua_2023_rev12_zone` | Generic_Bugsplat | basemap, cd, pause | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `server_status_rev2` | Basic_Functions, general_terrestrial_pathloss (copies differ) | COMPUTERNAME, cd | Reuse the logic; server-safe `_revN+1` in `src/` that changes only the flagged lines |
| `simple_persistent_var_exist` | Basic_Functions, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `start_parpool_poolsize_app` | Basic_Functions, General_Movelist, general_terrestrial_pathloss | none | Reuse as is (`lib/`) |
| `urban_area_impact_overlap_xor_2020_rev2` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17` | Generic_Bugsplat | cd, pause | Pattern for `wrapper_single_entry_rev1` (new), same seven arguments |
| `wrapper_bugsplat_merge_folders_geoplot_pea2023_rev16` | Generic_Bugsplat | cd, pause | Superseded by rev17 |
| `wrapper_grid_points_rev2_outside_USA` | Generic_Bugsplat | none | Reuse as is (`lib/`) |
| `zone_pea_list_rev1` | General_Movelist | none | Reuse as is (`lib/`) |
| `geo_sat_calc_rev1` | Basic_Functions | not traced (called from FSS_Neighborhood rev25 init) | Reuse as is, in init, for rows with a `Sat_ID` |
| `ant_gain_itu_465_rev2` | Basic_Functions | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `antenna_pattern_rev2` | General_Movelist | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `elevation_usgs_rev1` | Basic_Functions | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `filter_conus_cell_sim_data` | Basic_Functions | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `findTextInCell` | Basic_Functions | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `itu_antenna_appendix8_annex3` | Basic_Functions | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `load_variable_with_retry` | General_Movelist | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `load_variable_with_retry_GPT_rev2` | General_Movelist | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `persistent_var_exist` | Basic_Functions | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
| `retry_cd_folder_rev1` | Basic_Functions | not traced (FSS_Neighborhood init, or a helper of it) | Reuse as is (`lib/`) |
