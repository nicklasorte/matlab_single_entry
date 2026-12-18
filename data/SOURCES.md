# Sources

DRAFT//PRE-DECISIONAL. Where every file in `lib/`, `data/`, `reference/`,
and `ext/` came from. Files in `lib/`, `data/`, and `reference/` are copied
unchanged; don't edit them. A change goes in `src/` as the next `_revN`.

One exception: a Google Maps API key in a commented-out `plot_google_map`
line was replaced with `<REDACTED_API_KEY>` in 10 files (marked
"key redacted" below). No code changed; the MD5 column is of the original
file.

Copied on December 9, 2026, from these repository heads: Basic_Functions `a16f680`, General_Movelist `a00157b`, Generic_Bugsplat `2b6caf4`, general_terrestrial_pathloss `17e5134`. On December 18, 2026, the three files Generic_Bugsplat `d276db5` changed were copied again (part 0 rev10, the rev17 wrapper, `census2020_xor_poly_miti_rev2`).

When the same function exists in more than one repository, the copy with
the most recent commit to that file was taken. In all nine such cases that
was Basic_Functions; the other repositories' copies are listed.

## Linked repositories (git submodules in `ext/`)

| Submodule | Commit | Used for |
|---|---|---|
| [matlab_itm](https://github.com/nicklasorte/matlab_itm) | `a59880a` | ITM point to point and area mode, terrain, ITU maps (`tf_itm_dll` = 0) |
| [itu_p2108](https://github.com/nicklasorte/itu_p2108) | `f3fc991` | P.2108 clutter loss (`p2108_terrestrial_rev1`), in place of `clutter_p2108_50` and `p2108_terrestrial_clutter_loss_vector` |
| [FDR_itu_337](https://github.com/nicklasorte/FDR_itu_337) | `c28de28` | SM.337 FDR for `fdr_dB` (`fdr_modelii_compat_rev1` takes the inputs of `FDR_ModelII_vector_rev2`) |

## Functions in `lib/`

| Function | Copied from | Last commit to the file | MD5 (first 8) | Other copies |
|---|---|---|---|---|
| `ITMP2P_mechanism_rev4_embed_height` | general_terrestrial_pathloss | `069a6f2` 2025-06-11 | `a9876535` |  |
| `P2001_mechanism_rev1` | general_terrestrial_pathloss | `10e853a` 2024-01-14 | `a1521fc8` |  |
| `ParForWaitbarCreateMH_time` | Basic_Functions | `2b0d163` 2026-05-11 | `326e4565` | Generic_Bugsplat, General_Movelist, general_terrestrial_pathloss (differ) |
| `ParForWaitbarProgressMH_time` | Basic_Functions | `2b0d163` 2026-05-11 | `36b0e7c6` | Generic_Bugsplat, General_Movelist, general_terrestrial_pathloss (differ) |
| `TIREM5_mechanism_angles_rev4` | general_terrestrial_pathloss | `14bd8e0` 2024-02-27 | `894dfd81` |  |
| `ant_gain_itu_465_rev2` | Basic_Functions | `a16f680` 2026-08-20 | `185a93bd` |  |
| `antenna_pattern_rev2` | General_Movelist | `9eae141` 2026-09-12 | `1592bdbf` |  |
| `base_buffer_azi_multi_rev4` (key redacted) | Generic_Bugsplat | `5cde338` 2025-04-12 | `ca213fb4` |  |
| `binary_shape_merge_rev1` | Basic_Functions | `3fa64d8` 2025-04-24 | `9a03f9cf` |  |
| `calc_antenna_f1245_rev1` | General_Movelist | `2c9f149` 2026-08-31 | `38b0e679` |  |
| `calc_azi_pathloss_rev1` | Generic_Bugsplat | `5cde338` 2025-04-12 | `595a31c0` |  |
| `census2020_xor_poly_miti_rev2` | Generic_Bugsplat | `d276db5` 2026-12-17 | `d91873a6` |  |
| `check_ml_toolbox` | Basic_Functions | `e5af86e` 2025-02-01 | `840c0d9d` | Generic_Bugsplat, General_Movelist, general_terrestrial_pathloss (identical) |
| `check_parallel_toolbox` | Basic_Functions | `e5af86e` 2025-02-01 | `af9bd6a8` | Generic_Bugsplat, General_Movelist, general_terrestrial_pathloss (differ) |
| `check_rev_folders` | Basic_Functions | `b0c179a` 2025-04-12 | `cd175529` | Generic_Bugsplat, general_terrestrial_pathloss (differ) |
| `check_tirem_rev1` | general_terrestrial_pathloss | `14bd8e0` 2024-02-27 | `480af93f` |  |
| `checkout_cell_status_rev1` | Basic_Functions | `a16f680` 2026-08-20 | `2e58c245` |  |
| `convert_polyshape2geopolyshape` | Basic_Functions | `b0c179a` 2025-04-12 | `ad03ea09` |  |
| `create_save_load_azi_required_pathloss_rev2` | Generic_Bugsplat | `5cde338` 2025-04-12 | `71990311` |  |
| `create_save_load_wider_keyhole_rev2` | Generic_Bugsplat | `5cde338` 2025-04-12 | `d4a6d2d0` |  |
| `create_wider_keyhole_rev1` | Generic_Bugsplat | `5cde338` 2025-04-12 | `a5ed56d9` |  |
| `curvspace_app` | Basic_Functions | `e5af86e` 2025-02-01 | `805d1076` | Generic_Bugsplat (identical) |
| `disp_TextArea_PastText` | Basic_Functions | `e5af86e` 2025-02-01 | `843e7b31` |  |
| `disp_multifolder` | Basic_Functions | `e5af86e` 2025-02-01 | `0f158eae` | general_terrestrial_pathloss (differ) |
| `disp_progress` | Basic_Functions | `e5af86e` 2025-02-01 | `25b3a845` | Generic_Bugsplat, general_terrestrial_pathloss (differ) |
| `disp_randfolder` | Basic_Functions | `e5af86e` 2025-02-01 | `499eb8c6` | General_Movelist, general_terrestrial_pathloss (differ) |
| `elevation_usgs_rev1` | Basic_Functions | `ce2dfb1` 2025-07-23 | `3ab9eb59` |  |
| `filter_conus_cell_sim_data` | Basic_Functions | `53938bb` 2026-06-15 | `e6da7c87` |  |
| `findTextInCell` | Basic_Functions | `53938bb` 2026-06-15 | `a91f7880` |  |
| `find_points_inside_contour_two_step` | Basic_Functions | `1817cfa` 2025-02-16 | `88f2176f` |  |
| `find_refrac_itu452_par_GUI` | general_terrestrial_pathloss | `0a8bb31` 2023-11-02 | `da2e9af5` |  |
| `find_tropo_itu617_parfor_GUI` | general_terrestrial_pathloss | `7a522b7` 2025-04-12 | `b5824c77` |  |
| `finish_cell_status_rev1` | Basic_Functions | `b0c179a` 2025-04-12 | `3ba14011` |  |
| `fix_inf_pathloss_rev1` | general_terrestrial_pathloss | `069a6f2` 2025-06-11 | `4b288380` |  |
| `geo_buffer_azi_rev1` | Basic_Functions | `b0c179a` 2025-04-12 | `731e5836` |  |
| `geo_sat_calc_rev1` | Basic_Functions | `a16f680` 2026-08-20 | `db348cb2` |  |
| `get_rev_folder_number` | Basic_Functions | `a16f680` 2026-08-20 | `66f72ce4` |  |
| `get_txt_value_GUI` | Basic_Functions | `b0c179a` 2025-04-12 | `0739afdd` | general_terrestrial_pathloss (identical) |
| `grid_points_app` | Generic_Bugsplat | `c9b2874` 2023-12-19 | `6fcfa580` |  |
| `horizontal_antenna_loss_app` | General_Movelist | `dcca299` 2025-09-19 | `09d01203` |  |
| `itm_area_dist_array_sea_rev2` | general_terrestrial_pathloss | `17e5134` 2026-07-07 | `e2d93712` |  |
| `itu_antenna_appendix8_annex3` | Basic_Functions | `ce2dfb1` 2025-07-23 | `ed682bd6` |  |
| `load_data_FreqMHz` | general_terrestrial_pathloss | `eb9cc13` 2024-01-20 | `3a46ca37` | General_Movelist (identical) |
| `load_data_Tpol` | general_terrestrial_pathloss | `eb9cc13` 2024-01-20 | `db752d23` | General_Movelist (identical) |
| `load_data_bs_eirp_reductions` | Generic_Bugsplat | `4803468` 2025-02-16 | `b01a9b0f` |  |
| `load_data_cell_sim_data` | Generic_Bugsplat | `4803468` 2025-02-16 | `e392edd9` |  |
| `load_data_confidence` | general_terrestrial_pathloss | `eb9cc13` 2024-01-20 | `d5929465` | General_Movelist (identical) |
| `load_data_grid_spacing` | general_terrestrial_pathloss | `eb9cc13` 2024-01-20 | `c7b2e633` | General_Movelist (identical) |
| `load_data_mitigation_dB` | General_Movelist | `ba1db8b` 2025-01-31 | `7b26b84b` |  |
| `load_data_reliability` | general_terrestrial_pathloss | `eb9cc13` 2024-01-20 | `9407d324` | General_Movelist (identical) |
| `load_data_sim_scale_factor` | Generic_Bugsplat | `4803468` 2025-02-16 | `3c1b613c` |  |
| `load_data_tf_clutter` | general_terrestrial_pathloss | `98416f5` 2024-04-10 | `0a3e7daa` |  |
| `load_data_tx_height_m` | Generic_Bugsplat | `4803468` 2025-02-16 | `716cf6c3` |  |
| `load_full_excel_rev1` | Basic_Functions | `e5af86e` 2025-02-01 | `3a60045e` |  |
| `load_full_pathloss_info_multi_rel_rev3` | general_terrestrial_pathloss | `2284d2f` 2025-02-16 | `ef1541e7` |  |
| `load_variable_with_retry` | General_Movelist | `87799aa` 2026-03-07 | `f2618530` |  |
| `load_variable_with_retry_GPT_rev2` | General_Movelist | `87799aa` 2026-03-07 | `8cbea2dc` |  |
| `map_multi_contours_rev1` | Basic_Functions | `a16f680` 2026-08-20 | `7fa0cdd1` |  |
| `matlab_longley_rice_angles_rev2` | general_terrestrial_pathloss | `10e853a` 2024-01-14 | `db50a53c` |  |
| `nearestpoint_app` | general_terrestrial_pathloss | `296009d` 2025-04-12 | `d85daf9a` | Basic_Functions, General_Movelist (identical) |
| `parfor_rand_parchunk_PropModel_precheck_order_rev9` | general_terrestrial_pathloss | `9bff176` 2026-02-22 | `1276ebaa` |  |
| `part0_grid_pts_azi_pathloss_folders_rev10_custant` (key redacted) | Generic_Bugsplat | `d276db5` 2026-12-17 | `d371967c` |  |
| `part0_grid_pts_azi_pathloss_folders_rev7_custant` (key redacted) | Generic_Bugsplat | `b96bec1` 2026-01-13 | `431d43c9` |  |
| `part1_calc_pathloss_clutter2108_dist_max64_rev14` | general_terrestrial_pathloss | `17e5134` 2026-07-07 | `67b0f5ac` |  |
| `part1_calc_pathloss_clutter2108_max64_rev13` | general_terrestrial_pathloss | `17e5134` 2026-07-07 | `474b6d10` |  |
| `part2_bugsplat_maps_azimuth_radial_multi_pop2023_geoplot_rev14` | Generic_Bugsplat | `5c6b6ba` 2026-08-06 | `6580faa8` |  |
| `pea_impact_overlap_xor_2020_rev2` | Generic_Bugsplat | `b96bec1` 2026-01-13 | `370ae983` |  |
| `persistent_delete_rev1` | Basic_Functions | `e5af86e` 2025-02-01 | `c604259d` | general_terrestrial_pathloss (differ) |
| `persistent_var_exist` | Basic_Functions | `e5af86e` 2025-02-01 | `65f21f37` | General_Movelist (identical) |
| `persistent_var_exist_with_corruption` | Basic_Functions | `e5af86e` 2025-02-01 | `2b0de87d` | General_Movelist, general_terrestrial_pathloss (identical) |
| `plasma` | Basic_Functions | `e5af86e` 2025-02-01 | `bc1e72d1` | Generic_Bugsplat, general_terrestrial_pathloss (identical) |
| `plot_multi_radial_zones_reli_geoplot_rev5` (key redacted) | Generic_Bugsplat | `5cde338` 2025-04-12 | `481c4b75` |  |
| `plot_multi_zones_reli_geoplot_rev4` (key redacted) | Generic_Bugsplat | `5cde338` 2025-04-12 | `d0bd40e3` |  |
| `plot_nationwide_poly_miti_rev2_filename` (key redacted) | Generic_Bugsplat | `15287df` 2025-05-17 | `6b35b6b3` |  |
| `plot_nationwide_single_overlap_rev2_filename` | Generic_Bugsplat | `15287df` 2025-05-17 | `29d0c3fe` |  |
| `plot_pathloss_heatmat_reli_geoplot_rev3` (key redacted) | general_terrestrial_pathloss | `296009d` 2025-04-12 | `8e0b8cbd` |  |
| `plot_pea_overlap_2023_rev3_filename` (key redacted) | Generic_Bugsplat | `b96bec1` 2026-01-13 | `b212930e` |  |
| `plot_prop_mechanism_heatmap_geoplot_rev2` (key redacted) | general_terrestrial_pathloss | `296009d` 2025-04-12 | `3091eac1` |  |
| `plot_zone_miti_reli_radial_multi_geoplot_rev5` (key redacted) | Generic_Bugsplat | `5cde338` 2025-04-12 | `553ac74b` |  |
| `polymerge_multi_miti_rev1` | Generic_Bugsplat | `4d0775b` 2025-04-24 | `4e1a7010` |  |
| `radial_bound_rev2` | Basic_Functions | `1817cfa` 2025-02-16 | `7df1e487` |  |
| `retry_cd_folder_rev1` | Basic_Functions | `0d87a89` 2026-06-08 | `6bd3636d` |  |
| `scrap_data_pop_geo_id_pea_2023_rev9` | Generic_Bugsplat | `b96bec1` 2026-01-13 | `417e600b` |  |
| `scrap_data_pop_geo_id_pea_ua_2023_rev12_zone` | Generic_Bugsplat | `5c6b6ba` 2026-08-06 | `9e9b4c5d` |  |
| `server_status_rev2` | Basic_Functions | `e5af86e` 2025-02-01 | `b3ec305d` | general_terrestrial_pathloss (differ) |
| `simple_persistent_var_exist` | Basic_Functions | `e5af86e` 2025-02-01 | `0eadb903` | general_terrestrial_pathloss (identical) |
| `start_parpool_poolsize_app` | Basic_Functions | `e5af86e` 2025-02-01 | `08d28b8c` | General_Movelist, general_terrestrial_pathloss (identical) |
| `urban_area_impact_overlap_xor_2020_rev2` | Generic_Bugsplat | `2cd4712` 2026-01-14 | `0cf1b3bf` |  |
| `wrapper_bugsplat_merge_folders_geoplot_pea2023_p2p_rev17` | Generic_Bugsplat | `d276db5` 2026-12-17 | `df056ec0` |  |
| `wrapper_bugsplat_merge_folders_geoplot_pea2023_rev16` | Generic_Bugsplat | `2cd4712` 2026-01-14 | `0f5a8c8e` |  |
| `wrapper_grid_points_rev2_outside_USA` | Generic_Bugsplat | `5c6b6ba` 2026-08-06 | `ac12565f` |  |
| `zone_pea_list_rev1` | General_Movelist | `111e290` 2026-06-06 | `80b88bb2` |  |

## Data in `data/`

| File | Copied from | Last commit | Loaded by |
|---|---|---|---|
| `TropoClim.mat` | general_terrestrial_pathloss | `0a8bb31` 2023-11-02 | `ITMP2P_mechanism_rev4_embed_height` (`tf_itm_dll` = 1) |
| `data_N050.mat` | general_terrestrial_pathloss | `0a8bb31` 2023-11-02 | `ITMP2P_mechanism_rev4_embed_height` (`tf_itm_dll` = 1) |
| `ds_poly_us_cont_50km.mat` | Generic_Bugsplat | `c9b2874` 2023-12-19 | `wrapper_grid_points_rev2_outside_USA` |
| `us_cont.mat` | Basic_Functions (identical in General_Movelist) | `e5af86e` 2025-02-01 | `filter_conus_cell_sim_data` |

Not copied:

- `SEADLib.dll` and the `C:\USGS` terrain: not in any repository. Needed only
  when `tf_itm_dll` = 1, on Windows.
- `Cascade_new_full_census_2023_UA.mat`, `cell_pea_census_data_2020_2023.mat`,
  `cell_urbanarea_census_data_2020_2023.mat`: the census, PEA, and urban area
  files the part 2 and scrap code load. Their source is
  [census_2020_dataset](https://github.com/nicklasorte/census_2020_dataset);
  staged on the shared drive (PLAN.md open decision 8).
- `api_key.mat`, which sits in all four source repositories.
- `matlab_tirem_rev1`, called by the TIREM branch of
  `parfor_rand_parchunk_PropModel_precheck_order_rev9`; not used (ITM only).

## Reference scripts in `reference/` (not on the path)

| File | Copied from | Why |
|---|---|---|
| `init_sim_folders_run_NSF_7ghz_rev1.m` | 7GHz_NSF_RadioAstro `2206cab` | Init and run pattern |
| `init_sim_folder_FSS_neigh_rev25_fdr_github.m` | FSS_Neighborhood `af0f1ed` | `cell_sim_data` header and threshold formulas |
