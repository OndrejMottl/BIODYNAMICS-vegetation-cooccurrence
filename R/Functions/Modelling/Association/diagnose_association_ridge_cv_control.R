#' @title Diagnose Whether the Ridge Check Reproduces the Stored Fold Scores
#' @description
#' Compares, fold by fold, the control reruns of the selected production
#' candidates with the fold scores stored by the production
#' cross-validation.
#' @param data_fold_metrics_run
#' A data frame of fold scores from [fit_association_ridge_cv_model()];
#' only rows with `candidate_role == "control"` are used.
#' @param data_fold_metrics_production
#' A data frame of stored fold scores from
#' [load_association_cv_fold_metrics()].
#' @param tolerance
#' Non-negative number, the largest absolute difference in the negative
#' log-likelihood per response value that still counts as reproduced.
#' Default `1e-6`.
#' @return
#' A tibble with one row per control model: `source_model_id`,
#' `candidate_id`, `n_folds` (control folds), `n_folds_matched` (folds
#' with a stored score), `max_abs_difference` and `flag_reproduced`, which
#' is `TRUE` when every control fold has a stored score within
#' `tolerance`.
#' @details
#' The control reruns the selected candidate through the route of the
#' ridge check, with the stored folds and fit seeds, so it must give the
#' stored scores. A difference means the ridge scores are not comparable
#' with the stored ones.
#' @seealso [fit_association_ridge_cv_model()],
#'   [summarise_association_ridge_cv_comparison()]
#' @examples
#' \dontrun{
#' diagnose_association_ridge_cv_control(
#'   data_fold_metrics_run = data_association_ridge_cv_fit,
#'   data_fold_metrics_production = data_association_ridge_cv_production
#' )
#' }
#' @export
diagnose_association_ridge_cv_control <- function(
  data_fold_metrics_run,
  data_fold_metrics_production,
  tolerance = 1e-6
) {
  vec_key_columns <-
    base::c("source_model_id", "candidate_id", "repeat_id", "fold_id")

  vec_required_columns <-
    base::c(vec_key_columns, "negative_log_likelihood_per_response")

  assertthat::assert_that(
    base::is.data.frame(data_fold_metrics_run),
    base::all(
      base::c(vec_required_columns, "candidate_role") %in%
        base::names(data_fold_metrics_run)
    ),
    base::is.data.frame(data_fold_metrics_production),
    base::all(
      vec_required_columns %in% base::names(data_fold_metrics_production)
    ),
    msg = stringr::str_c(
      "Both inputs must hold ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "; `data_fold_metrics_run` also `candidate_role`."
    )
  )

  assertthat::assert_that(
    base::is.numeric(tolerance),
    base::length(tolerance) == 1L,
    tolerance >= 0,
    msg = "`tolerance` must be one non-negative number."
  )

  data_control <-
    data_fold_metrics_run |>
    dplyr::filter(.data[["candidate_role"]] == "control") |>
    dplyr::select(
      dplyr::all_of(vec_key_columns),
      nll_control = "negative_log_likelihood_per_response"
    )

  if (
    base::nrow(data_control) == 0L
  ) {
    cli::cli_abort("`data_fold_metrics_run` holds no control fold score.")
  }

  data_stored <-
    data_fold_metrics_production |>
    dplyr::select(
      dplyr::all_of(vec_key_columns),
      nll_stored = "negative_log_likelihood_per_response"
    )

  res <-
    data_control |>
    dplyr::left_join(
      data_stored,
      by = dplyr::join_by(
        "source_model_id",
        "candidate_id",
        "repeat_id",
        "fold_id"
      ),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      abs_difference = base::abs(
        .data[["nll_control"]] - .data[["nll_stored"]]
      )
    ) |>
    dplyr::summarise(
      n_folds = dplyr::n(),
      n_folds_matched = base::sum(!base::is.na(.data[["abs_difference"]])),
      max_abs_difference = if (
        base::all(base::is.na(.data[["abs_difference"]]))
      ) {
        NA_real_
      } else {
        base::max(.data[["abs_difference"]], na.rm = TRUE)
      },
      .by = base::c("source_model_id", "candidate_id")
    ) |>
    dplyr::mutate(
      flag_reproduced = .data[["n_folds_matched"]] == .data[["n_folds"]] &
        dplyr::coalesce(.data[["max_abs_difference"]] <= tolerance, FALSE)
    )

  return(res)
}
