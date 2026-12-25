# Nine association records of production models, as the association-record
#   file holds them: penalised genus models that the recovery selects (a
#   European main slice, an American low-coverage slice, a regional and a
#   local unit), and records it must skip (unpenalised, too few taxa,
#   family resolution, not fitted); every selection status is "selected"
build_association_recovery_source_records_fixture <- function() {
  res <-
    tibble::tribble(
      ~record_id, ~model_family, ~continent_id, ~tier, ~unit_id, ~age,
      ~resolution_id, ~model_source, ~record_status, ~n_taxa, ~lambda_cov,
      ~related_target_suffix,
      "paleo_temporal__europe__genus__timeslice_14000", "paleo_temporal",
      "europe", "continental", "europe", 14000, "genus", "main", "fitted",
      30L, 0.1, "timeslice_14000",
      "paleo_temporal__europe__genus__timeslice_6000", "paleo_temporal",
      "europe", "continental", "europe", 6000, "genus", "main", "fitted",
      52L, 0, "timeslice_6000",
      "paleo_temporal__america__genus__timeslice_19500", "paleo_temporal",
      "america", "continental", "america", 19500, "genus", "low_coverage",
      "fitted", 24L, 0.1, "timeslice_19500",
      "paleo_temporal__asia__genus__timeslice_1500", "paleo_temporal",
      "asia", "continental", "asia", 1500, "genus", "low_coverage",
      "fitted", 7L, 0.1, "timeslice_1500",
      "paleo_spatial__eu_r004__genus", "paleo_spatial", "europe",
      "regional", "eu_r004", NA_real_, "genus", "main", "fitted", 17L, 0.1,
      "genus",
      "paleo_spatial__eu_r005_l010__genus", "paleo_spatial", "europe",
      "local", "eu_r005_l010", NA_real_, "genus", "main", "fitted", 21L,
      0.1, "genus",
      "paleo_spatial__eu_r009_l003__genus", "paleo_spatial", "europe",
      "local", "eu_r009_l003", NA_real_, "genus", "main", "fitted", 8L, 0.1,
      "genus",
      "paleo_spatial__eu_r004__family", "paleo_spatial", "europe",
      "regional", "eu_r004", NA_real_, "family", "main", "fitted", 15L,
      0.1, "family",
      "paleo_spatial__eu_r006_l001__genus", "paleo_spatial", "europe",
      "local", "eu_r006_l001", NA_real_, "genus", "main",
      "model_target_missing", NA_integer_, NA_real_, "genus"
    ) |>
    dplyr::mutate(
      selection_status = "selected",
      store_path = dplyr::case_when(
        .data[["model_family"]] == "paleo_temporal" ~ stringr::str_c(
          "Data/targets/paleo_temporal_",
          .data[["continent_id"]],
          "/pipeline_paleo_temporal"
        ),
        .default = stringr::str_c(
          "Data/targets/paleo_spatial_",
          .data[["tier"]],
          "/",
          .data[["unit_id"]],
          "/pipeline_paleo_spatial_resolution"
        )
      ),
      regularization_target_name = dplyr::if_else(
        condition = .data[["model_source"]] == "main",
        true = "data_sjsdm_regularization_selection_for_fit_",
        false = "data_low_coverage_regularization_selection_"
      ) |>
        stringr::str_c(.data[["related_target_suffix"]]),
      model_target_name = dplyr::if_else(
        condition = .data[["model_source"]] == "main",
        true = "mod_jsdm_selected_",
        false = "mod_low_coverage_jsdm_selected_"
      ) |>
        stringr::str_c(.data[["related_target_suffix"]])
    )

  return(res)
}
