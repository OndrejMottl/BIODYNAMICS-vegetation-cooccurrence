testthat::test_that(
  "expected insufficient-core failures allow dependency cascades",
  {
    data_errors <-
      tibble::tibble(
        name = base::c(
          "flag_available_core_count_validated",
          "data_community",
          "data_community_long",
          "data_community_taxa_classification_"
        ),
        error = base::c(
          "Not enough cores in this spatial window. Found 1; need 5.",
          "could not load dependency flag_available_core_count_validated",
          "could not load dependency data_community",
          "object 'vec_community_taxa_checked' not found"
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(data_errors)

    testthat::expect_identical(res[["status"]], "expected_infeasible")
    testthat::expect_identical(
      res[["root_target"]],
      "flag_available_core_count_validated"
    )
    testthat::expect_identical(
      res[["reason_code"]],
      "insufficient_cores"
    )
    testthat::expect_identical(res[["observed_count"]], 1L)
    testthat::expect_identical(res[["required_count"]], 5L)
  }
)

testthat::test_that(
  "all registered data limitations receive stable reason codes",
  {
    data_cases <-
      tibble::tribble(
        ~name, ~error, ~reason_code,
        "data_sample_ids_checked",
        paste(
          "Too few samples in this time slice to proceed with data",
          "preparation and model fitting. Found 4 sample(s) but at least",
          "10 are required."
        ),
        "insufficient_samples",
        "data_community_rare_filtered",
        paste(
          "No taxa found in data. Please check the input data.",
          "The minimum_proportion is too high."
        ),
        "no_taxa_after_minimum_proportion",
        "data_community_filtered_cores",
        paste(
          "No taxa remain after filtering.",
          "The minimum_core_count is too high."
        ),
        "no_taxa_after_minimum_core_count",
        "data_community_filtered_samples",
        paste(
          "No taxa remain after filtering.",
          "The minimum_sample_count is too high."
        ),
        "no_taxa_after_minimum_sample_count",
        "list_sjsdm_prepared_tuning_folds_family",
        paste(
          "Too few taxa remain after filtering to run the model.",
          "Found 3 taxa but at least 5 are required."
        ),
        "insufficient_taxa",
        "list_sjsdm_prepared_tuning_folds_timeslice_1000",
        paste(
          "Too few taxa remain after filtering to run the model.",
          "Found 2 taxa but at least 5 are required."
        ),
        "insufficient_taxa",
        "vec_community_taxa",
        "No community taxa found in this spatial window.",
        "empty_community",
        "list_abiotic_collinearity",
        paste(
          "Error in tar_make(): cannot branch over empty target",
          "(vec_community_taxa_checked)"
        ),
        "empty_community",
        "list_abiotic_collinearity",
        paste(
          "No columns with non-zero variance remain after removing",
          "constant columns. All 7 predictor columns have zero variance."
        ),
        "no_abiotic_variation",
        "data_vegvault_extracted",
        "VegVault extraction returned zero rows.",
        "no_spatial_records",
        "data_vegvault_extracted",
        paste(
          "Failed to extract VegVault data for this spatial unit.",
          "The upstream backend returned an empty/opaque error message."
        ),
        "no_spatial_records",
        "n_functional_type_groups_selected_continental",
        paste(
          "No viable k in 2..6 produces >= 5 non-constant FT groups",
          "after the pipeline filter chain."
        ),
        "no_viable_functional_type_groups"
      )

    purrr::pwalk(
      data_cases,
      function(name, error, reason_code) {
        res <-
          classify_sjsdm_unit_pipeline_error(
            tibble::tibble(
              name = name,
              error = error
            )
          )

        testthat::expect_identical(
          res[["status"]],
          "expected_infeasible"
        )
        testthat::expect_identical(
          res[["reason_code"]],
          reason_code
        )
        if (
          reason_code == "no_spatial_records"
        ) {
          testthat::expect_identical(res[["observed_count"]], 0L)
        }
      }
    )
  }
)

testthat::test_that(
  "generic VegVault extraction failures remain unexpected",
  {
    res <-
      classify_sjsdm_unit_pipeline_error(
        tibble::tibble(
          name = "data_vegvault_extracted",
          error = paste(
            "Failed to extract VegVault data for this spatial unit.",
            "Database connection failed."
          )
        )
      )

    testthat::expect_identical(res[["status"]], "unexpected_error")
    testthat::expect_true(base::is.na(res[["reason_code"]]))
  }
)

testthat::test_that(
  "sample and taxon counts are extracted when messages provide them",
  {
    data_errors <-
      tibble::tibble(
        name = "data_sample_ids_checked_timeslice_1000",
        error = paste(
          "Too few samples in this time slice to proceed with data",
          "preparation and model fitting.",
          "Found 4 sample(s) but at least 10 are required."
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(data_errors)

    testthat::expect_identical(res[["observed_count"]], 4L)
    testthat::expect_identical(res[["required_count"]], 10L)
  }
)

testthat::test_that(
  "temporal validation cascades follow an insufficient-sample root",
  {
    data_errors <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_20000",
          "data_abiotic_wide_timeslice_20000",
          "data_community_model_matrix_timeslice_20000",
          "data_cross_validation_locations_timeslice_20000",
          "data_community_prepared_timeslice_20000",
          "data_cross_validation_fold_resolution_timeslice_20000",
          "data_cross_validation_grid_candidates_timeslice_20000",
          "data_cross_validation_grid_calibration_timeslice_20000",
          "data_cross_validation_assignments_initial_timeslice_20000",
          paste0(
            "data_cross_validation_partition_diagnostics_initial_",
            "timeslice_20000"
          ),
          "data_cross_validation_assignments_timeslice_20000",
          paste0(
            "data_cross_validation_partition_diagnostics_",
            "timeslice_20000"
          ),
          "data_cross_validation_feasibility_timeslice_20000",
          "list_sjsdm_prepared_tuning_folds_timeslice_20000"
        ),
        error = base::c(
          paste(
            "Too few samples in this time slice to proceed with data",
            "preparation and model fitting. Found 4 sample(s) but at",
            "least 10 are required."
          ),
          "data_sample_ids must be a data frame",
          "data_sample_ids must be a data frame",
          "`data_sample_ids` must be a data frame.",
          "mat_community must be a matrix",
          "`n_locations` must be a single positive integer.",
          paste(
            "`data_fold_resolution` must contain one row and a",
            "`cv_strategy` column."
          ),
          "`data_fold_resolution` must contain exactly one row.",
          "`data_locations` must be a non-empty data frame.",
          "`data_locations` must be a non-empty data frame.",
          "`data_locations` must be a non-empty data frame.",
          "`data_locations` must be a non-empty data frame.",
          "`data_partition_diagnostics` must be a data frame.",
          "argument is of length zero"
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(data_errors)

    testthat::expect_identical(res[["status"]], "expected_infeasible")
    testthat::expect_identical(
      res[["reason_code"]],
      "insufficient_samples"
    )
    testthat::expect_identical(
      res[["root_target"]],
      "data_sample_ids_checked_timeslice_20000"
    )
  }
)

testthat::test_that(
  "temporal validation messages without a scientific root remain errors",
  {
    data_errors <-
      tibble::tibble(
        name = "list_sjsdm_prepared_tuning_folds_timeslice_20000",
        error = "argument is of length zero"
      )

    res <-
      classify_sjsdm_unit_pipeline_error(data_errors)

    testthat::expect_identical(res[["status"]], "unexpected_error")
    testthat::expect_true(base::is.na(res[["reason_code"]]))
  }
)

testthat::test_that(
  "temporal cascades require a root in the same time slice",
  {
    data_errors <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_20000",
          "list_sjsdm_prepared_tuning_folds_timeslice_19500"
        ),
        error = base::c(
          paste(
            "Too few samples in this time slice to proceed with data",
            "preparation and model fitting. Found 4 sample(s) but at",
            "least 10 are required."
          ),
          "argument is of length zero"
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(data_errors)

    testthat::expect_identical(res[["status"]], "unexpected_error")
    testthat::expect_true(base::is.na(res[["reason_code"]]))
  }
)

testthat::test_that(
  "unrelated target errors remain unexpected",
  {
    data_errors <-
      tibble::tibble(
        name = base::c(
          "flag_available_core_count_validated",
          "data_traits"
        ),
        error = base::c(
          "Not enough cores in this spatial window. Found 1; need 5.",
          "Trait file is corrupt."
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(data_errors)

    testthat::expect_identical(res[["status"]], "unexpected_error")
    testthat::expect_true(base::is.na(res[["reason_code"]]))
  }
)

testthat::test_that(
  "empty target metadata remains unexpected",
  {
    res <-
      classify_sjsdm_unit_pipeline_error(
        tibble::tibble(
          name = base::character(),
          error = base::character()
        )
      )

    testthat::expect_identical(res[["status"]], "unexpected_error")
    testthat::expect_true(base::is.na(res[["root_target"]]))
    testthat::expect_true(base::is.na(res[["reason_code"]]))
  }
)

testthat::test_that(
  "insufficient abiotic observations are expected infeasibility",
  {
    data_errors <-
      tibble::tibble(
        name = "list_abiotic_collinearity_genus",
        error = stringr::str_c(
          "✖ Too few abiotic observations to evaluate predictor collinearity.",
          " ",
          "ℹ Found 2 row(s) but at least 3 are required."
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(data_errors)

    testthat::expect_identical(res[["status"]], "expected_infeasible")
    testthat::expect_identical(
      res[["reason_code"]],
      "insufficient_abiotic_observations"
    )
    testthat::expect_identical(res[["observed_count"]], 2L)
    testthat::expect_identical(res[["required_count"]], 3L)
  }
)
testthat::test_that(
  "spatial support is expected only at the registered MEM root",
  {
    vec_messages <-
      base::c(
        "Too few projected locations to construct spatial MEM. ",
        "Found 2; need at least 4."
      ) |>
      stringr::str_c(collapse = "")
    list_result <-
      classify_sjsdm_unit_pipeline_error(
        tibble::tibble(
          name = "list_spatial_mev_core_basis",
          error = vec_messages
        )
      )
    testthat::expect_identical(list_result[["status"]],
      "expected_infeasible")
    testthat::expect_identical(list_result[["reason_code"]],
      "insufficient_spatial_locations")
    testthat::expect_identical(list_result[["observed_count"]], 2L)
    testthat::expect_identical(list_result[["required_count"]], 4L)
    testthat::expect_identical(
      classify_sjsdm_unit_pipeline_error(
        tibble::tibble(name = "unregistered_target", error = vec_messages)
      )[["status"]],
      "unexpected_error"
    )
    testthat::expect_identical(
      classify_sjsdm_unit_pipeline_error(
        tibble::tibble(name = "list_spatial_mev_core_basis",
          error = "argument of length 0")
      )[["status"]],
      "unexpected_error"
    )
  }
)

testthat::test_that(
  "legacy MEM row-count errors retain their narrow expected classification",
  {
    list_result <-
      classify_sjsdm_unit_pipeline_error(
        tibble::tibble(
          name = "list_spatial_mev_core_basis",
          error = stringr::str_c(
            "data_coords_projected must have more than 3 rows ",
            "(required by spatial MEM construction)"
          )
        )
      )
    testthat::expect_identical(list_result[["status"]],
      "expected_infeasible")
    testthat::expect_identical(list_result[["reason_code"]],
      "insufficient_spatial_locations")
  }
)
testthat::test_that("Verified empty MEM support is expected infeasibility", {
  list_result <-
    classify_sjsdm_unit_pipeline_error(data_target_errors = tibble::tibble(
      name = "list_spatial_mev_core_basis",
      error = stringr::str_c(
        "No positive spatial MEM eigenvectors are supported. ",
        "Found 0 positive eigenvectors; need at least 1."
      )
    ))
  testthat::expect_identical(list_result[["status"]], "expected_infeasible")
  testthat::expect_identical(list_result[["reason_code"]],
    "no_positive_spatial_eigenvectors")
  testthat::expect_identical(list_result[["observed_count"]], 0L)
  testthat::expect_identical(list_result[["required_count"]], 1L)
})
testthat::test_that("qs fallback requires a registered data root", {
  data_cascade <-
    tibble::tibble(name = "downstream_target",
      error = "there is no package called 'qs'")
  testthat::expect_identical(
    classify_sjsdm_unit_pipeline_error(data_cascade)[["status"]],
    "unexpected_error")
  data_expected <-
    dplyr::bind_rows(tibble::tibble(
      name = "data_community_rare_filtered_family",
      error = "No taxa found in data. The minimum_proportion is too high."),
      data_cascade)
  testthat::expect_identical(
    classify_sjsdm_unit_pipeline_error(data_expected)[["status"]],
    "expected_infeasible")
  testthat::expect_identical(
    classify_sjsdm_unit_pipeline_error(dplyr::bind_rows(data_expected,
      tibble::tibble(name = "other_root", error = "unexpected GPU error")))[[
        "status"]], "unexpected_error")
})

testthat::test_that(
  "classify_sjsdm_unit_pipeline_error() accepts the one-sample cascade",
  {
    # Errors recorded on 16 Nov 2026 when Asia 0 ka (1 sample) was built with
    #   the current temporal pipeline on a store copy (issue #181).
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_abiotic_scaled_list_timeslice_0",
          "data_abiotic_wide_timeslice_0",
          "data_community_filtered_timeslice_0",
          "data_community_model_matrix_timeslice_0",
          "data_community_prepared_timeslice_0",
          "data_cross_validation_assignments_initial_timeslice_0",
          "data_cross_validation_assignments_timeslice_0",
          "data_cross_validation_feasibility_timeslice_0",
          "data_cross_validation_fold_resolution_timeslice_0",
          "data_cross_validation_fold_search_timeslice_0",
          "data_cross_validation_grid_calibration_timeslice_0",
          "data_cross_validation_grid_candidates_timeslice_0",
          "data_cross_validation_locations_timeslice_0",
          "data_cross_validation_partition_diagnostics_initial_timeslice_0",
          "data_cross_validation_partition_diagnostics_search_timeslice_0",
          "data_cross_validation_partition_diagnostics_timeslice_0",
          "data_model_input_timeslice_0",
          "data_network_metrics_timeslice_0",
          "data_sample_ids_checked_timeslice_0",
          "data_sjsdm_all_tuning_work_items_timeslice_0",
          "data_sjsdm_tier_regularization_artifact_timeslice_0",
          "data_sjsdm_tuning_work_items_timeslice_0",
          "data_spatial_mev_samples_timeslice_0",
          "formula_jsdm_environment_timeslice_0",
          "list_cross_validation_design_artifact_timeslice_0",
          "list_cross_validation_fold_search_timeslice_0",
          "list_sjsdm_available_tier_decisions_timeslice_0",
          "list_sjsdm_prepared_tuning_folds_timeslice_0"
        ),
        error = base::c(
          "data_abiotic_wide must be a data frame",
          "data_sample_ids must be a data frame",
          "data_community_matrix must be a matrix",
          "data_sample_ids must be a data frame",
          "mat_community must be a matrix",
          "`data_locations` must be a non-empty data frame.",
          "Can't pluck from NULL at level 1.",
          "`data_partition_diagnostics` must be a data frame.",
          "`n_locations` must be a single positive integer.",
          "Can't pluck from NULL at level 1.",
          "`data_fold_resolution` must contain exactly one row.",
          stringr::str_c(
            "`data_fold_resolution` must contain one row and a `cv_s",
            "trategy` column."
        ),
        "`data_sample_ids` must be a data frame.",
        "`data_locations` must be a non-empty data frame.",
        "Can't pluck from NULL at level 1.",
        "`data_locations` must be a non-empty data frame.",
        "data_community_filtered must be a matrix",
        "data_to_fit must be a list",
        stringr::str_c(
          "Too few samples in this time slice to proceed with data",
          " preparation and model fitting. Found 1 sample(s) but a",
          "t least 10 are required."
        ),
        "argument is of length zero",
        "argument is of length zero",
        "argument is of length zero",
        "data_sample_ids must be a data frame",
        "Can't pluck from NULL at level 1.",
        "Every data payload field must be a data frame.",
        "`data_partition_diagnostics` must be a data frame.",
        "argument is of length zero",
        "argument is of length zero"
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(
        data_target_errors = data_target_errors
      )

    testthat::expect_equal(res[["status"]], "expected_infeasible")
    testthat::expect_equal(res[["reason_code"]], "insufficient_samples")
    testthat::expect_equal(
      res[["root_target"]],
      "data_sample_ids_checked_timeslice_0"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_unit_pipeline_error() rejects a cascade without its root",
  {
    # The one-sample cascade targets without the insufficient-sample root.
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_abiotic_scaled_list_timeslice_0",
          "data_community_filtered_timeslice_0",
          "data_cross_validation_fold_search_timeslice_0",
          "data_sjsdm_tuning_work_items_timeslice_0",
          "formula_jsdm_environment_timeslice_0"
        ),
        error = base::c(
          "data_abiotic_wide must be a data frame",
          "data_community_matrix must be a matrix",
          "Can't pluck from NULL at level 1.",
          "argument is of length zero",
          "Can't pluck from NULL at level 1."
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(
        data_target_errors = data_target_errors
      )

    testthat::expect_equal(res[["status"]], "unexpected_error")
  }
)

testthat::test_that(
  "classify_sjsdm_unit_pipeline_error() accepts the tuning-chain cascade",
  {
    # Errors recorded on 17 Dec 2026 when Asia 0 ka (1 sample) was built after
    #   its tuning branch got a sentinel row: the cascade now reaches the
    #   tuning, selection, cross-validation and fit targets.
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_0",
          "list_sjsdm_tuning_execution_timeslice_0",
          "list_sjsdm_tuning_prediction_cache_timeslice_0",
          "data_sjsdm_candidate_fold_metrics_timeslice_0",
          "data_sjsdm_tuning_stage_timings_timeslice_0",
          "data_sjsdm_tuning_fit_attempts_timeslice_0",
          "data_sjsdm_candidate_repeat_summary_timeslice_0",
          "data_sjsdm_tuning_execution_provenance_timeslice_0",
          "data_sjsdm_unit_regularization_selection_timeslice_0",
          "list_sjsdm_cv_tuning_artifact_timeslice_0",
          "data_sjsdm_regularization_selection_for_fit_timeslice_0",
          "mod_jsdm_timeslice_0",
          "list_sjsdm_selected_fold_artifacts_timeslice_0",
          "list_sjsdm_regularization_selection_artifact_timeslice_0",
          "data_sjsdm_out_of_fold_predictions_timeslice_0",
          "data_sjsdm_out_of_fold_diagnostics_timeslice_0",
          "data_sjsdm_fold_local_metrics_timeslice_0",
          "list_sjsdm_pooled_cv_evaluation_timeslice_0",
          "data_sjsdm_cv_model_provenance_timeslice_0",
          "list_sjsdm_cv_prediction_artifact_timeslice_0",
          "list_sjsdm_fold_metric_summaries_timeslice_0",
          "list_sjsdm_metric_repeat_distributions_timeslice_0",
          "list_sjsdm_cv_evaluation_artifact_timeslice_0"
        ),
        error = base::c(
          stringr::str_c(
            "Too few samples in this time slice to proceed with data",
            " preparation and model fitting. Found 1 sample(s) but a",
            "t least 10 are required."
          ),
          "A tuning work-item result is incomplete.",
          "Can't pluck from NULL at level 1.",
          "Can't pluck from NULL at level 1.",
          "list_prediction_cache must be a list.",
          "list_prediction_cache must be a list.",
          "data_tuning must be a data frame.",
          "data_tuning is missing execution-provenance columns.",
          "argument is of length zero",
          "Every data payload field must be a data frame.",
          "data_feasibility must contain one feasibility row.",
          "argument is of length zero",
          "missing value where TRUE/FALSE needed",
          "Every data payload field must be a data frame.",
          "Can't pluck from NULL at level 1.",
          "Can't pluck from NULL at level 1.",
          "data_predictions must be a data frame.",
          "data_predictions must be a data frame.",
          "data_feasibility must contain one complete provenance row.",
          "Every data payload field must be a data frame.",
          "data_fold_metrics must be a data frame.",
          "list_fold_metric_summaries must be a list.",
          "Every data payload field must be a data frame."
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(
        data_target_errors = data_target_errors
      )

    testthat::expect_equal(res[["status"]], "expected_infeasible")
    testthat::expect_equal(res[["reason_code"]], "insufficient_samples")
    testthat::expect_equal(
      res[["root_target"]],
      "data_sample_ids_checked_timeslice_0"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_unit_pipeline_error() needs the root for the tuning chain",
  {
    # The tuning-chain cascade of another slice does not inherit the
    #   insufficient-sample root of slice 0.
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_0",
          "list_sjsdm_tuning_execution_timeslice_500",
          "mod_jsdm_timeslice_500"
        ),
        error = base::c(
          stringr::str_c(
            "Too few samples in this time slice to proceed with data",
            " preparation and model fitting. Found 1 sample(s) but a",
            "t least 10 are required."
          ),
          "A tuning work-item result is incomplete.",
          "argument is of length zero"
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(
        data_target_errors = data_target_errors
      )

    testthat::expect_equal(res[["status"]], "unexpected_error")
  }
)

testthat::test_that(
  "classify_sjsdm_unit_pipeline_error() accepts the sentinel branch cascade",
  {
    # The sentinel branch of a slice whose data stopped upstream carries a
    #   branch hash after the slice id and fails on its empty inputs.
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_0",
          "list_sjsdm_tuning_work_item_result_timeslice_0_1307ed9d91e22795"
        ),
        error = base::c(
          stringr::str_c(
            "Too few samples in this time slice to proceed with data",
            " preparation and model fitting. Found 1 sample(s) but a",
            "t least 10 are required."
          ),
          "Granular tuning work-item inputs are incomplete."
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(
        data_target_errors = data_target_errors
      )

    testthat::expect_equal(res[["status"]], "expected_infeasible")
    testthat::expect_equal(res[["reason_code"]], "insufficient_samples")
    testthat::expect_equal(
      res[["root_target"]],
      "data_sample_ids_checked_timeslice_0"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_unit_pipeline_error() needs the root for a sentinel branch",
  {
    # The branch hash must not hide the slice id: a sentinel branch of
    #   slice 500 does not inherit the root of slice 0.
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_0",
          "list_sjsdm_tuning_work_item_result_timeslice_500_1307ed9d91e22795"
        ),
        error = base::c(
          stringr::str_c(
            "Too few samples in this time slice to proceed with data",
            " preparation and model fitting. Found 1 sample(s) but a",
            "t least 10 are required."
          ),
          "Granular tuning work-item inputs are incomplete."
        )
      )

    res <-
      classify_sjsdm_unit_pipeline_error(
        data_target_errors = data_target_errors
      )

    testthat::expect_equal(res[["status"]], "unexpected_error")
  }
)
