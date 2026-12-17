#' @title Classify an sjSDM Unit Pipeline Error
#' @description
#' Distinguishes registered data-feasibility outcomes from unexpected pipeline
#' failures using target-level error metadata.
#' @param data_target_errors
#' Data frame containing at least `name` and `error` columns for errors recorded
#' during one unit execution.
#' @return
#' A list with `status`, `reason_code`, `observed_count`, `required_count`,
#' `root_target`, and `root_error`.
#' @details
#' Expected roots must match both a registered target-name pattern and a stable
#' message pattern. Downstream dependency, missing-object, and empty-pattern
#' errors are allowed only as cascades. Known temporal validation cascades are
#' accepted only when the same time slice has a registered expected root. Any
#' other root remains unexpected. The time slice of a dynamic branch is read
#' from its name without the branch hash (`_timeslice_<age>_<hash>`).
#' A missing-qs reader fallback is a cascade only beside a registered data
#' root. Alone it remains unexplained and must never authorize an exclusion.
#' Counted and legacy insufficient-row MEM errors are registered only at the
#' shared basis target; arbitrary MEM engine failures remain unexpected.
#' Verified zero-positive-eigenvector support is recorded separately as
#' `no_positive_spatial_eigenvectors`, requiring at least one positive vector.
#' @export
classify_sjsdm_unit_pipeline_error <- function(
    data_target_errors = NULL) {
  assertthat::assert_that(
    base::is.data.frame(data_target_errors),
    base::all(
      base::c("name", "error") %in% base::colnames(data_target_errors)
    ),
    msg = "data_target_errors must contain name and error columns."
  )

  data_errors <-
    data_target_errors |>
    dplyr::filter(
      !base::is.na(.data[["error"]]),
      base::nzchar(.data[["error"]])
    )

  data_expected_rules <-
    tibble::tribble(
      ~reason_code, ~target_pattern, ~error_pattern,
      "insufficient_cores",
      "^flag_available_core_count_validated(?:_|$)",
      "^Not enough cores in this spatial window[.]",
      "insufficient_spatial_locations",
      "^list_spatial_mev_core_basis$",
      "^Too few projected locations to construct spatial MEM[.]",
      "no_positive_spatial_eigenvectors",
      "^list_spatial_mev_core_basis$",
      "^No positive spatial MEM eigenvectors are supported[.]",
      "insufficient_spatial_locations",
      "^list_spatial_mev_core_basis$",
      stringr::str_c(
        "^data_coords_projected must have more than 3 rows ",
        "[(]required by spatial MEM construction[)]$"
      ),
      "insufficient_samples",
      "^data_sample_ids_checked(?:_|$)",
      "^Too few samples in this time slice to proceed",
      "no_taxa_after_minimum_proportion",
      "^data_community_rare_filtered(?:_|$)",
      "^No taxa found in data[.].*minimum_proportion",
      "no_taxa_after_minimum_core_count",
      "^data_community_filtered_cores(?:_|$)",
      "^No taxa remain after filtering[.].*minimum_core_count",
      "no_taxa_after_minimum_sample_count",
      "^data_community_filtered_samples(?:_|$)",
      "^No taxa remain after filtering[.].*minimum_sample_count",
      "insufficient_taxa",
      "^list_sjsdm_prepared_tuning_folds(?:_|$)",
      "^Too few taxa remain after filtering to run the model[.]",
      "empty_community",
      "^vec_community_taxa(?:_|$)",
      "^No community taxa found in this spatial window[.]",
      "empty_community",
      paste0(
        "^(?:list_abiotic_collinearity|",
        "flag_available_core_count_validated)(?:_|$)"
      ),
      paste0(
        "^(?:Error in tar_make[(][)]: )?cannot branch over empty target ",
        "[(]vec_community_taxa_checked[)]"
      ),
      "no_abiotic_variation",
      "^list_abiotic_collinearity(?:_|$)",
      paste0(
        "^.*No columns with non-zero variance remain after removing",
        "\\s+constant\\s+columns[.]"
      ),
      "insufficient_abiotic_observations",
      "^list_abiotic_collinearity(?:_|$)",
      stringr::str_c(
        "^.*Too few abiotic observations to evaluate predictor ",
        "collinearity[.]"
      ),
      "no_spatial_records",
      "^data_vegvault_extracted(?:_|$)",
      "^VegVault extraction returned zero rows[.]",
      "no_spatial_records",
      "^data_vegvault_extracted(?:_|$)",
      paste0(
        "^Failed to extract VegVault data for this spatial unit[.].*",
        "empty/opaque error message[.]"
      ),
      "no_viable_functional_type_groups",
      "^n_functional_type_groups_selected_(?:continental|continent)(?:_|$)",
      "^No viable k .*non-constant FT groups"
    )
  vec_expected_rule_index <-
    base::seq_len(base::nrow(data_errors)) |>
    purrr::map_int(
      .f = function(index_error) {
        vec_matches <-
          stringr::str_detect(
            data_errors[["name"]][[index_error]],
            data_expected_rules[["target_pattern"]]
          ) &
          stringr::str_detect(
            data_errors[["error"]][[index_error]],
            stringr::regex(
              data_expected_rules[["error_pattern"]],
              dotall = TRUE
            )
          )
        if (
          base::any(vec_matches)
        ) {
          return(base::which(vec_matches)[[1L]])
        }
        return(NA_integer_)
      }
    )
  flag_expected_root <-
    !base::is.na(vec_expected_rule_index)
  data_temporal_cascade_rules <-
    tibble::tribble(
      ~target_pattern, ~error_pattern,
      "^data_abiotic_wide_timeslice_[0-9]+$",
      "^data_sample_ids must be a data frame$",
      "^data_community_model_matrix_timeslice_[0-9]+$",
      "^data_sample_ids must be a data frame$",
      "^data_cross_validation_locations_timeslice_[0-9]+$",
      "^`data_sample_ids` must be a data frame[.]$",
      "^data_community_prepared_timeslice_[0-9]+$",
      "^mat_community must be a matrix$",
      "^data_cross_validation_fold_resolution_timeslice_[0-9]+$",
      "^`n_locations` must be a single positive integer[.]$",
      "^data_cross_validation_grid_candidates_timeslice_[0-9]+$",
      paste0(
        "^`data_fold_resolution` must contain one row and a ",
        "`cv_strategy` column[.]$"
      ),
      "^data_cross_validation_grid_calibration_timeslice_[0-9]+$",
      "^`data_fold_resolution` must contain exactly one row[.]$",
      paste0(
        "^data_cross_validation_(?:assignments_initial|",
        "partition_diagnostics_initial|assignments|",
        "partition_diagnostics)_timeslice_[0-9]+$"
      ),
      "^`data_locations` must be a non-empty data frame[.]$",
      "^data_cross_validation_feasibility_timeslice_[0-9]+$",
      "^`data_partition_diagnostics` must be a data frame[.]$",
      "^list_sjsdm_prepared_tuning_folds_timeslice_[0-9]+$",
      "^argument is of length zero$",
      # Further cascades observed on 2026-11-16 when a one-sample slice
      #   (Asia 0 ka) was built with the current pipeline (issue #181).
      "^data_abiotic_scaled_list_timeslice_[0-9]+$",
      "^data_abiotic_wide must be a data frame$",
      "^data_community_filtered_timeslice_[0-9]+$",
      "^data_community_matrix must be a matrix$",
      "^data_model_input_timeslice_[0-9]+$",
      "^data_community_filtered must be a matrix$",
      "^data_spatial_mev_samples_timeslice_[0-9]+$",
      "^data_sample_ids must be a data frame$",
      "^data_network_metrics_timeslice_[0-9]+$",
      "^data_to_fit must be a list$",
      paste0(
        "^(?:formula_jsdm_environment|data_cross_validation_assignments|",
        "data_cross_validation_fold_search|",
        "data_cross_validation_partition_diagnostics_search)",
        "_timeslice_[0-9]+$"
      ),
      "^Can't pluck from NULL at level 1[.]$",
      "^list_cross_validation_fold_search_timeslice_[0-9]+$",
      "^`data_partition_diagnostics` must be a data frame[.]$",
      "^list_cross_validation_design_artifact_timeslice_[0-9]+$",
      "^Every data payload field must be a data frame[.]$",
      paste0(
        "^(?:data_sjsdm_all_tuning_work_items|data_sjsdm_tuning_work_items|",
        "data_sjsdm_tier_regularization_artifact|",
        "list_sjsdm_available_tier_decisions)_timeslice_[0-9]+$"
      ),
      "^argument is of length zero$",
      "^data_sjsdm_tuning_branch_work_items_timeslice_[0-9]+$",
      "^Tuning work-item schema is incomplete[.]$",
      # Further cascades observed on 2026-12-17, once the tuning branch of a
      #   slice whose data stopped upstream got a sentinel row: the slice then
      #   reaches the tuning, selection, cross-validation and fit targets.
      "^list_sjsdm_tuning_execution_timeslice_[0-9]+$",
      "^A tuning work-item result is incomplete[.]$",
      paste0(
        "^(?:list_sjsdm_tuning_prediction_cache|",
        "data_sjsdm_candidate_fold_metrics|",
        "data_sjsdm_out_of_fold_predictions|",
        "data_sjsdm_out_of_fold_diagnostics)_timeslice_[0-9]+$"
      ),
      "^Can't pluck from NULL at level 1[.]$",
      paste0(
        "^(?:data_sjsdm_tuning_stage_timings|",
        "data_sjsdm_tuning_fit_attempts)_timeslice_[0-9]+$"
      ),
      "^list_prediction_cache must be a list[.]$",
      "^data_sjsdm_candidate_repeat_summary_timeslice_[0-9]+$",
      "^data_tuning must be a data frame[.]$",
      "^data_sjsdm_tuning_execution_provenance_timeslice_[0-9]+$",
      "^data_tuning is missing execution-provenance columns[.]$",
      paste0(
        "^(?:data_sjsdm_unit_regularization_selection|",
        "mod_jsdm)_timeslice_[0-9]+$"
      ),
      "^argument is of length zero$",
      paste0(
        "^(?:list_sjsdm_cv_tuning_artifact|",
        "list_sjsdm_regularization_selection_artifact|",
        "list_sjsdm_cv_prediction_artifact|",
        "list_sjsdm_cv_evaluation_artifact)_timeslice_[0-9]+$"
      ),
      "^Every data payload field must be a data frame[.]$",
      "^data_sjsdm_regularization_selection_for_fit_timeslice_[0-9]+$",
      "^data_feasibility must contain one feasibility row[.]$",
      "^list_sjsdm_selected_fold_artifacts_timeslice_[0-9]+$",
      "^missing value where TRUE/FALSE needed$",
      paste0(
        "^(?:data_sjsdm_fold_local_metrics|",
        "list_sjsdm_pooled_cv_evaluation)_timeslice_[0-9]+$"
      ),
      "^data_predictions must be a data frame[.]$",
      "^data_sjsdm_cv_model_provenance_timeslice_[0-9]+$",
      "^data_feasibility must contain one complete provenance row[.]$",
      "^list_sjsdm_fold_metric_summaries_timeslice_[0-9]+$",
      "^data_fold_metrics must be a data frame[.]$",
      "^list_sjsdm_metric_repeat_distributions_timeslice_[0-9]+$",
      "^list_fold_metric_summaries must be a list[.]$",
      # The sentinel branch itself: a branch name ends in a hash after the
      #   slice id.
      "^list_sjsdm_tuning_work_item_result_timeslice_[0-9]+_[0-9a-f]{8,}$",
      "^Granular tuning work-item inputs are incomplete[.]$"
    )
  # A branch name carries a hash after the slice id; the hash is dropped so
  #   a branch is matched to the root of its own slice.
  vec_time_slice <-
    stringr::str_match(
      string = data_errors[["name"]],
      pattern = "(timeslice_[0-9]+)(?:_[0-9a-f]{8,})?$"
    )[, 2L]
  vec_expected_time_slice <-
    vec_time_slice[flag_expected_root] |>
    stats::na.omit() |>
    base::unique()
  flag_temporal_validation_cascade <-
    base::seq_len(base::nrow(data_errors)) |>
    purrr::map_lgl(
      .f = function(index_error) {
        time_slice <- vec_time_slice[[index_error]]
        if (
          base::is.na(time_slice) ||
            !time_slice %in% vec_expected_time_slice
        ) {
          return(FALSE)
        }
        vec_matches <-
          stringr::str_detect(
            data_errors[["name"]][[index_error]],
            data_temporal_cascade_rules[["target_pattern"]]
          ) &
          stringr::str_detect(
            data_errors[["error"]][[index_error]],
            data_temporal_cascade_rules[["error_pattern"]]
          )
        return(base::any(vec_matches))
      }
    )
  flag_dependency_cascade <-
    stringr::str_starts(
      data_errors[["error"]],
      "could not load dependency "
    ) |
    stringr::str_detect(
      data_errors[["error"]],
      "^object ['\"].*['\"] not found$"
    ) |
    stringr::str_detect(
      data_errors[["error"]],
      "^cannot branch over empty target"
    ) |
    stringr::str_detect(
      data_errors[["error"]],
      "^there is no package called ['\"]qs['\"]$"
    ) |
    flag_temporal_validation_cascade
  flag_expected <-
    base::any(flag_expected_root) &&
    base::all(flag_expected_root | flag_dependency_cascade)

  root_row <-
    if (
      flag_expected
    ) {
      base::which(flag_expected_root)[[1L]]
    } else if (
      base::any(!flag_expected_root & !flag_dependency_cascade)
    ) {
      base::which(
        !flag_expected_root & !flag_dependency_cascade
      )[[1L]]
    } else if (
      base::nrow(data_errors) > 0L
    ) {
      1L
    } else {
      NA_integer_
    }

  reason_code <-
    if (
      !flag_expected ||
      base::is.na(root_row) ||
        base::is.na(vec_expected_rule_index[[root_row]])
    ) {
      NA_character_
    } else {
      data_expected_rules[["reason_code"]][[
        vec_expected_rule_index[[root_row]]
      ]]
    }
  root_error <-
    if (
      base::is.na(root_row)
    ) {
      NA_character_
    } else {
      data_errors[["error"]][[root_row]]
    }
  mat_counts <-
    stringr::str_match(
      root_error,
      stringr::regex(
        "Found\\s+([0-9]+).*?(?:at least|need)\\s+([0-9]+)",
        dotall = TRUE
      )
    )
  observed_count <-
    base::suppressWarnings(base::as.integer(mat_counts[, 2L]))
  required_count <-
    base::suppressWarnings(base::as.integer(mat_counts[, 3L]))
  if (
    base::is.na(observed_count) &&
      reason_code %in%
        base::c(
          "no_taxa_after_minimum_proportion",
          "no_taxa_after_minimum_core_count",
          "no_taxa_after_minimum_sample_count",
          "empty_community",
          "no_abiotic_variation",
          "insufficient_abiotic_observations",
          "no_spatial_records"
        )
  ) {
    observed_count <- 0L
  }

  return(
    base::list(
      status = if (
        flag_expected
      ) {
        "expected_infeasible"
      } else {
        "unexpected_error"
      },
      reason_code = reason_code,
      observed_count = observed_count,
      required_count = required_count,
      root_target = if (
        base::is.na(root_row)
      ) {
        NA_character_
      } else {
        data_errors[["name"]][[root_row]]
      },
      root_error = root_error
    )
  )
}
