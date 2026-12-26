#' @title Resolve the Covariance-Penalty Form of the Association Records
#' @description
#' Decides for every fitted association record which model represents it in
#' the association analyses: the production model without a covariance
#' penalty, the ridge refit of a penalised model, or the production model
#' with its half-lasso penalty because ridge is not supported.
#' @param data_records
#' A data frame of association records, one row per model, with at least
#' `record_id`, `record_status`, `lambda_cov` and `regularization_source`.
#' @param data_ridge_refits
#' A data frame of production-seed refits from
#' [load_association_ridge_refits()], with at least `source_model_id`,
#' `regularization_variant` and `flag_converged`. Only rows of the variant
#' `"ridge"` are used.
#' @param data_rescore_comparison
#' A data frame from [summarise_association_ridge_cv_comparison()], with at
#' least `source_model_id`, `n_repeats_paired`, `difference_ridge` and
#' `flag_ridge_supported`.
#' @return
#' A tibble with one row per fitted record, in the order of
#' `data_records`, and the columns `record_id`, `penalty_form` (`"none"`,
#' `"ridge"` or `"production_kept"`) and `penalty_form_reason`.
#' @details
#' The rules, in order:
#' \enumerate{
#'   \item `lambda_cov` 0: `"none"` (reason `"no_covariance_penalty"`).
#'   \item No converged ridge refit with the production seed:
#'     `"production_kept"` (`"no_converged_ridge_refit"`).
#'   \item Penalty chosen by the model's own cross-validation
#'     (`regularization_source` `"unit_cv"`) with at least two paired
#'     repeats: `"ridge"` when `flag_ridge_supported`
#'     (`"supported_by_cross_validation"`), otherwise `"production_kept"`
#'     (`"not_supported_by_cross_validation"`).
#'   \item Own cross-validation with exactly one paired repeat: `"ridge"`
#'     when the ridge score is no worse, that is `difference_ridge` <= 0
#'     (`"supported_on_single_repeat"`), otherwise `"production_kept"`
#'     (`"not_supported_on_single_repeat"`).
#'   \item Penalty without own cross-validation (`"tier_pooled"` or
#'     `"borrowed_tier"`): `"ridge"`
#'     (`"penalty_without_own_cross_validation"`).
#' }
#' The function stops when no rule can decide: a fitted record without a
#' `lambda_cov`, an unknown regularisation source, or a model with its own
#' cross-validation and a refit but without a usable ridge score (absent
#' from the comparison, no paired repeat, or a missing verdict).
#' @seealso [load_association_ridge_refits()],
#'   [build_association_ridge_record_set()]
#' @examples
#' \dontrun{
#' resolve_association_penalty_form(
#'   data_records = data_association_matrix_records,
#'   data_ridge_refits = purrr::chuck(list_ridge_refits, "data_refits"),
#'   data_rescore_comparison = purrr::chuck(
#'     list_ridge_refits,
#'     "data_rescore_comparison"
#'   )
#' )
#' }
#' @export
resolve_association_penalty_form <- function(
  data_records,
  data_ridge_refits,
  data_rescore_comparison
) {
  vec_record_columns <-
    base::c(
      "record_id",
      "record_status",
      "lambda_cov",
      "regularization_source"
    )

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_record_columns %in% base::names(data_records)),
    msg = stringr::str_c(
      "`data_records` must be a data frame with the columns ",
      stringr::str_c(vec_record_columns, collapse = ", "),
      "."
    )
  )

  vec_refit_columns <-
    base::c("source_model_id", "regularization_variant", "flag_converged")

  assertthat::assert_that(
    base::is.data.frame(data_ridge_refits) &&
      base::all(vec_refit_columns %in% base::names(data_ridge_refits)),
    msg = stringr::str_c(
      "`data_ridge_refits` must be a data frame with the columns ",
      stringr::str_c(vec_refit_columns, collapse = ", "),
      "."
    )
  )

  vec_comparison_columns <-
    base::c(
      "source_model_id",
      "n_repeats_paired",
      "difference_ridge",
      "flag_ridge_supported"
    )

  assertthat::assert_that(
    base::is.data.frame(data_rescore_comparison) &&
      base::all(
        vec_comparison_columns %in% base::names(data_rescore_comparison)
      ),
    msg = stringr::str_c(
      "`data_rescore_comparison` must be a data frame with the columns ",
      stringr::str_c(vec_comparison_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::anyDuplicated(
      dplyr::pull(data_rescore_comparison, "source_model_id")
    ) ==
      0L,
    msg = "`data_rescore_comparison` must hold one row per model."
  )

  vec_models_refitted <-
    data_ridge_refits |>
    dplyr::filter(
      .data[["regularization_variant"]] == "ridge",
      .data[["flag_converged"]]
    ) |>
    dplyr::pull("source_model_id")

  # The rules are tried in this order; a record that meets none of them
  #   keeps a missing reason and stops the function.
  data_resolved <-
    data_records |>
    tibble::as_tibble() |>
    dplyr::filter(.data[["record_status"]] == "fitted") |>
    dplyr::select(dplyr::all_of(vec_record_columns)) |>
    dplyr::left_join(
      dplyr::select(
        data_rescore_comparison,
        dplyr::all_of(vec_comparison_columns)
      ),
      by = dplyr::join_by("record_id" == "source_model_id"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      flag_refitted = .data[["record_id"]] %in% vec_models_refitted,
      flag_own_cv = .data[["regularization_source"]] %in% "unit_cv",
      flag_shared_penalty = .data[["regularization_source"]] %in%
        base::c("tier_pooled", "borrowed_tier"),
      penalty_form_reason = dplyr::case_when(
        base::is.na(.data[["lambda_cov"]]) ~ NA_character_,
        .data[["lambda_cov"]] == 0 ~ "no_covariance_penalty",
        !.data[["flag_refitted"]] ~ "no_converged_ridge_refit",
        .data[["flag_own_cv"]] &
          .data[["n_repeats_paired"]] >= 2L &
          .data[["flag_ridge_supported"]] ~ "supported_by_cross_validation",
        .data[["flag_own_cv"]] &
          .data[["n_repeats_paired"]] >= 2L &
          !.data[["flag_ridge_supported"]] ~
          "not_supported_by_cross_validation",
        .data[["flag_own_cv"]] &
          .data[["n_repeats_paired"]] == 1L &
          .data[["difference_ridge"]] <= 0 ~ "supported_on_single_repeat",
        .data[["flag_own_cv"]] &
          .data[["n_repeats_paired"]] == 1L &
          .data[["difference_ridge"]] > 0 ~ "not_supported_on_single_repeat",
        .data[["flag_shared_penalty"]] ~
          "penalty_without_own_cross_validation",
        .default = NA_character_
      )
    )

  vec_unresolved <-
    data_resolved |>
    dplyr::filter(base::is.na(.data[["penalty_form_reason"]])) |>
    dplyr::pull("record_id")

  if (
    base::length(vec_unresolved) > 0L
  ) {
    cli::cli_abort(
      c(
        "No rule gives the penalty form of
        {base::length(vec_unresolved)} fitted record{?s}.",
        "x" = "{vec_unresolved}",
        "i" = "A fitted record needs a `lambda_cov` and a known
        `regularization_source`; a penalised model with its own
        cross-validation also needs a ridge score on at least one paired
        repeat."
      )
    )
  }

  res <-
    data_resolved |>
    dplyr::mutate(
      penalty_form = dplyr::case_when(
        .data[["penalty_form_reason"]] == "no_covariance_penalty" ~ "none",
        .data[["penalty_form_reason"]] %in%
          base::c(
            "supported_by_cross_validation",
            "supported_on_single_repeat",
            "penalty_without_own_cross_validation"
          ) ~ "ridge",
        .default = "production_kept"
      )
    ) |>
    dplyr::select("record_id", "penalty_form", "penalty_form_reason")

  return(res)
}
