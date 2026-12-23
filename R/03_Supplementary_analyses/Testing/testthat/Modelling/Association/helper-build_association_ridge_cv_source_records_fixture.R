# Seven association records of production models: penalised genus models
#   with their own cross-validation that the ridge check selects (a
#   European slice and a local unit), and records it must skip (a borrowed
#   penalty, unpenalised, too few taxa, family resolution, not fitted)
build_association_ridge_cv_source_records_fixture <- function() {
  res <-
    tibble::tribble(
      ~record_id, ~model_family, ~continent_id, ~tier, ~unit_id, ~age,
      ~resolution_id, ~record_status, ~n_taxa, ~n_sites, ~lambda_cov,
      ~candidate_id, ~regularization_source, ~related_target_suffix,
      "paleo_temporal__europe__genus__timeslice_14000", "paleo_temporal",
      "europe", "continental", "europe", 14000, "genus", "fitted", 30L, 82L,
      0.1, "candidate_008", "unit_cv", "timeslice_14000",
      "paleo_temporal__america__genus__timeslice_19500", "paleo_temporal",
      "america", "continental", "america", 19500, "genus", "fitted", 24L,
      30L, 0.1, "candidate_008", "tier_pooled", "timeslice_19500",
      "paleo_temporal__europe__genus__timeslice_6000", "paleo_temporal",
      "europe", "continental", "europe", 6000, "genus", "fitted", 52L, 561L,
      0, "candidate_004", "unit_cv", "timeslice_6000",
      "paleo_spatial__eu_r005_l010__genus", "paleo_spatial", "europe",
      "local", "eu_r005_l010", NA_real_, "genus", "fitted", 21L, 16L, 0.1,
      "candidate_008", "unit_cv", "genus",
      "paleo_spatial__eu_r009_l003__genus", "paleo_spatial", "europe",
      "local", "eu_r009_l003", NA_real_, "genus", "fitted", 8L, 12L, 0.1,
      "candidate_008", "unit_cv", "genus",
      "paleo_spatial__eu_r004__family", "paleo_spatial", "europe",
      "regional", "eu_r004", NA_real_, "family", "fitted", 15L, 20L, 0.1,
      "candidate_008", "unit_cv", "family",
      "paleo_spatial__eu_r006_l001__genus", "paleo_spatial", "europe",
      "local", "eu_r006_l001", NA_real_, "genus", "model_target_missing",
      NA_integer_, NA_integer_, NA_real_, NA_character_, NA_character_,
      "genus"
    ) |>
    dplyr::mutate(
      store_path = dplyr::if_else(
        condition = .data[["model_family"]] == "paleo_temporal",
        true = stringr::str_c(
          "Data/targets/paleo_temporal_",
          .data[["continent_id"]],
          "/pipeline_paleo_temporal"
        ),
        false = stringr::str_c(
          "Data/targets/paleo_spatial_",
          .data[["tier"]],
          "/",
          .data[["unit_id"]],
          "/pipeline_paleo_spatial_resolution"
        )
      )
    )

  return(res)
}
