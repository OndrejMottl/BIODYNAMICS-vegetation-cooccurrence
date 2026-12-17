#' @title Resolve sjSDM Regularization for a Low-Coverage Slice
#' @description
#' Decides whether one unit is fitted by the low-coverage route and, if so,
#' which pooled regularization candidate the final fit uses. The route
#' covers units that the main route leaves without a model: units whose full
#' model is infeasible under the main informative-taxon rule, and
#' tier-pooled units whose own tier has no pooled artifact.
#' @param data_feasibility
#' One-row main-route feasibility table returned by
#' [resolve_cross_validation_strategy()], containing `cv_feasibility_status`.
#' @param data_feasibility_low_coverage
#' One-row feasibility table of the same unit under the relaxed
#' low-coverage taxon rule, containing `cv_feasibility_status`. Any status
#' other than `"full_model_infeasible"` means the full model is feasible.
#' @param data_model_context
#' One-row table with `tier_id`, `taxonomic_resolution`, `response_family`,
#' `predictor_structure`, and `candidate_table_hash`.
#' @param data_tier_artifact
#' Tier artifact of the unit's own tier, as returned by
#' [load_sjsdm_tier_tuning_artifact()]: one row, or zero rows when the tier
#' has no pooled artifact.
#' @param data_donor_tier_artifact
#' Tier artifact of the donor tier, as returned by
#' [load_sjsdm_donor_tier_tuning_artifact()]: one row, or zero rows when no
#' donor is configured or the donor has no matching artifact.
#' @return
#' One-row tibble with the model-context columns, `candidate_id`, the six
#' regularization parameters (`alpha_cov`, `alpha_coef`, `alpha_spatial`,
#' `lambda_cov`, `lambda_coef`, `lambda_spatial`), `cv_feasibility_status`
#' (main route), `cv_feasibility_status_low_coverage`,
#' `regularization_source`, `source_tier`, and `selection_status`.
#' `selection_status` is one of:
#' \describe{
#'   \item{`"main_route"`}{The main route fits this unit; no low-coverage
#'     model.}
#'   \item{`"full_model_infeasible"`}{The full model is infeasible also
#'     under the relaxed rule; no model.}
#'   \item{`"selected"`}{Fit the low-coverage model with the returned
#'     parameters. `regularization_source` is `"tier_pooled"` (own tier)
#'     or `"borrowed_tier"` (donor tier); `source_tier` names that tier.}
#'   \item{`"regularization_unavailable"`}{The full model is feasible but
#'     neither the own nor the donor tier has a pooled artifact; no model.}
#' }
#' Rows without a selected candidate have missing parameters,
#' `regularization_source = "none"`, and a missing `source_tier`.
#' @details
#' The own-tier artifact must match all five context columns, come from
#' tier pooling, and name the unit's tier as its source. A donor artifact
#' must match every context column except `tier_id`, come from tier
#' pooling, and name a tier other than the unit's own. Mismatches abort,
#' because a mismatched candidate table would apply penalties tuned for a
#' different model.
#' @seealso [resolve_sjsdm_regularization_for_fit()],
#'   [load_sjsdm_tier_tuning_artifact()],
#'   [load_sjsdm_donor_tier_tuning_artifact()]
#' @examples
#' \dontrun{
#' resolve_sjsdm_low_coverage_regularization(
#'   data_feasibility = data_cross_validation_feasibility,
#'   data_feasibility_low_coverage = data_low_coverage_feasibility,
#'   data_model_context = data_sjsdm_model_context,
#'   data_tier_artifact = data_low_coverage_tier_regularization_artifact,
#'   data_donor_tier_artifact =
#'     data_low_coverage_donor_tier_regularization_artifact
#' )
#' }
#' @export
resolve_sjsdm_low_coverage_regularization <- function(
    data_feasibility = NULL,
    data_feasibility_low_coverage = NULL,
    data_model_context = NULL,
    data_tier_artifact = NULL,
    data_donor_tier_artifact = NULL) {
  vec_context_columns <-
    base::c(
      "tier_id",
      "taxonomic_resolution",
      "response_family",
      "predictor_structure",
      "candidate_table_hash"
    )

  vec_parameter_columns <-
    base::c(
      "alpha_cov",
      "alpha_coef",
      "alpha_spatial",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial"
    )

  vec_candidate_columns <-
    base::c("candidate_id", vec_parameter_columns)

  vec_artifact_columns <-
    base::c(
      vec_context_columns,
      vec_candidate_columns,
      "regularization_source",
      "source_tier"
    )

  vec_supported_statuses <-
    base::c(
      "grouped_kfold_feasible",
      "leave_one_location_out_required",
      "tier_pooled_regularization_required",
      "full_model_infeasible"
    )

  assertthat::assert_that(
    base::is.data.frame(data_feasibility),
    base::nrow(data_feasibility) == 1L,
    "cv_feasibility_status" %in% base::colnames(data_feasibility),
    msg = "data_feasibility must contain one feasibility row."
  )

  assertthat::assert_that(
    base::is.data.frame(data_feasibility_low_coverage),
    base::nrow(data_feasibility_low_coverage) == 1L,
    "cv_feasibility_status" %in%
      base::colnames(data_feasibility_low_coverage),
    msg = "data_feasibility_low_coverage must contain one feasibility row."
  )

  assertthat::assert_that(
    base::is.data.frame(data_model_context),
    base::nrow(data_model_context) == 1L,
    base::all(
      vec_context_columns %in% base::colnames(data_model_context)
    ),
    msg = "data_model_context must contain one complete context row."
  )

  assertthat::assert_that(
    base::is.data.frame(data_tier_artifact),
    base::nrow(data_tier_artifact) <= 1L,
    base::all(
      vec_artifact_columns %in% base::colnames(data_tier_artifact)
    ),
    msg = "data_tier_artifact must be a tier artifact with at most one row."
  )

  assertthat::assert_that(
    base::is.data.frame(data_donor_tier_artifact),
    base::nrow(data_donor_tier_artifact) <= 1L,
    base::all(
      vec_artifact_columns %in% base::colnames(data_donor_tier_artifact)
    ),
    msg = stringr::str_c(
      "data_donor_tier_artifact must be a tier artifact with at most",
      " one row."
    )
  )

  cv_feasibility_status <-
    data_feasibility[["cv_feasibility_status"]][[1L]]

  cv_feasibility_status_low_coverage <-
    data_feasibility_low_coverage[["cv_feasibility_status"]][[1L]]

  assertthat::assert_that(
    base::is.character(cv_feasibility_status),
    cv_feasibility_status %in% vec_supported_statuses,
    base::is.character(cv_feasibility_status_low_coverage),
    cv_feasibility_status_low_coverage %in% vec_supported_statuses,
    msg = "The cross-validation feasibility status is not supported."
  )

  data_context <-
    data_model_context |>
    dplyr::select(dplyr::all_of(vec_context_columns))

  vec_output_columns <-
    base::c(
      vec_context_columns,
      vec_candidate_columns,
      "cv_feasibility_status",
      "cv_feasibility_status_low_coverage",
      "regularization_source",
      "source_tier",
      "selection_status"
    )

  flag_has_own_artifact <-
    base::nrow(data_tier_artifact) == 1L

  flag_has_donor_artifact <-
    base::nrow(data_donor_tier_artifact) == 1L

  # The main route fits units with their own CV and tier-pooled units
  #   whose tier has a pooled artifact; only the rest need this route.
  flag_main_route <-
    cv_feasibility_status %in%
    base::c(
      "grouped_kfold_feasible",
      "leave_one_location_out_required"
    ) ||
    (
      cv_feasibility_status == "tier_pooled_regularization_required" &&
        flag_has_own_artifact
    )

  selection_status_without_model <-
    dplyr::case_when(
      flag_main_route ~ "main_route",
      cv_feasibility_status_low_coverage == "full_model_infeasible" ~
        "full_model_infeasible",
      !flag_has_own_artifact && !flag_has_donor_artifact ~
        "regularization_unavailable",
      .default = NA_character_
    )

  if (
    !base::is.na(selection_status_without_model)
  ) {
    res_no_model <-
      data_context |>
      dplyr::mutate(
        candidate_id = NA_character_,
        alpha_cov = NA_real_,
        alpha_coef = NA_real_,
        alpha_spatial = NA_real_,
        lambda_cov = NA_real_,
        lambda_coef = NA_real_,
        lambda_spatial = NA_real_,
        cv_feasibility_status = cv_feasibility_status,
        cv_feasibility_status_low_coverage =
          cv_feasibility_status_low_coverage,
        regularization_source = "none",
        source_tier = NA_character_,
        selection_status = selection_status_without_model
      ) |>
      dplyr::select(dplyr::all_of(vec_output_columns))

    return(res_no_model)
  }

  # The own tier is preferred; a donor tier is used only when the own tier
  #   has no pooled artifact. The donor must share every context column
  #   except the tier, so that the same candidate table applies.
  data_artifact_selected <-
    if (
      flag_has_own_artifact
    ) {
      data_tier_artifact
    } else {
      data_donor_tier_artifact
    }

  vec_matched_columns <-
    if (
      flag_has_own_artifact
    ) {
      vec_context_columns
    } else {
      base::setdiff(vec_context_columns, "tier_id")
    }

  flag_context_matches <-
    vec_matched_columns |>
    purrr::map_lgl(
      .f = ~ base::identical(
        base::as.character(data_artifact_selected[[.x]]),
        base::as.character(data_context[[.x]])
      )
    ) |>
    base::all()

  artifact_tier_id <-
    data_artifact_selected[["tier_id"]][[1L]]

  unit_tier_id <-
    data_context[["tier_id"]][[1L]]

  flag_tier_matches <-
    data_artifact_selected[["regularization_source"]][[1L]] ==
    "tier_pooled" &&
    data_artifact_selected[["source_tier"]][[1L]] == artifact_tier_id &&
    (
      flag_has_own_artifact ||
        artifact_tier_id != unit_tier_id
    )

  if (
    !flag_context_matches || !flag_tier_matches
  ) {
    cli::cli_abort(
      base::c(
        "The tier tuning artifact does not match the model context.",
        "i" = stringr::str_c(
          "Artifact tier {.val {artifact_tier_id}};",
          " unit tier {.val {unit_tier_id}}."
        )
      )
    )
  }

  res <-
    dplyr::bind_cols(
      data_context,
      data_artifact_selected |>
        dplyr::select(dplyr::all_of(vec_candidate_columns))
    ) |>
    dplyr::mutate(
      cv_feasibility_status = cv_feasibility_status,
      cv_feasibility_status_low_coverage =
        cv_feasibility_status_low_coverage,
      regularization_source = dplyr::if_else(
        flag_has_own_artifact,
        "tier_pooled",
        "borrowed_tier"
      ),
      source_tier = artifact_tier_id,
      selection_status = "selected"
    ) |>
    dplyr::select(dplyr::all_of(vec_output_columns))

  return(res)
}
