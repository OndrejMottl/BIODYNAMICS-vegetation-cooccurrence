#' @title Build the Cross-Validation Work Items of One Ridge Check Run
#' @description
#' Takes the stored cross-validation work items of a production model and
#' returns those of its selected candidate, with the covariance alpha of
#' the run and the candidate identifier of the run.
#' @param data_work_items
#' A data frame of the production tuning work items of one model, with at
#' least `fold_key`, `tuning_seed`, `repeat_id`, `fold_id`, `candidate_id`
#' and the six regularisation columns (`alpha_cov`, `alpha_coef`,
#' `alpha_spatial`, `lambda_cov`, `lambda_coef`, `lambda_spatial`).
#' @param candidate_id_production
#' Character scalar, the candidate the production cross-validation
#' selected.
#' @param candidate_id_run
#' Character scalar, the candidate identifier of the run.
#' @param alpha_cov_override
#' Numeric scalar in `[0, 1]`, the covariance alpha of the run, or `NA`
#' to keep that of the selected candidate (a control).
#' @return
#' A tibble with one row per fold of the selected candidate, in the order
#' of the stored work items. It keeps every stored column, sets
#' `candidate_id` to `candidate_id_run` and `alpha_cov` to
#' `alpha_cov_override` (unless `NA`), and gives each row a new
#' `work_item_id` built from the run candidate and the fold key.
#' @details
#' The folds, repeats and fit seeds (`tuning_seed`) are those of the
#' selected candidate, so the run is paired with it fold by fold. Every
#' other regularisation setting stays as selected. A selected candidate
#' that occurs twice for the same fold stops the function with an error.
#' @seealso [fit_association_ridge_cv_model()]
#' @examples
#' \dontrun{
#' build_association_ridge_cv_work_items(
#'   data_work_items = data_sjsdm_tuning_work_items,
#'   candidate_id_production = "candidate_008",
#'   candidate_id_run = "candidate_ridge",
#'   alpha_cov_override = 1
#' )
#' }
#' @export
build_association_ridge_cv_work_items <- function(
  data_work_items,
  candidate_id_production,
  candidate_id_run,
  alpha_cov_override
) {
  vec_required_columns <-
    base::c(
      "fold_key",
      "tuning_seed",
      "repeat_id",
      "fold_id",
      "candidate_id",
      "alpha_cov",
      "alpha_coef",
      "alpha_spatial",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial"
    )

  assertthat::assert_that(
    base::is.data.frame(data_work_items),
    base::all(vec_required_columns %in% base::names(data_work_items)),
    msg = stringr::str_c(
      "`data_work_items` must be a data frame with the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    assertthat::is.string(candidate_id_production),
    assertthat::is.string(candidate_id_run),
    msg = "`candidate_id_production` and `candidate_id_run` must be strings."
  )

  assertthat::assert_that(
    base::is.numeric(alpha_cov_override) ||
      base::isTRUE(base::is.na(alpha_cov_override)),
    base::length(alpha_cov_override) == 1L,
    msg = "`alpha_cov_override` must be one number or `NA`."
  )

  assertthat::assert_that(
    base::is.na(alpha_cov_override) ||
      (alpha_cov_override >= 0 && alpha_cov_override <= 1),
    msg = "`alpha_cov_override` must lie in [0, 1]."
  )

  data_selected <-
    data_work_items |>
    dplyr::filter(.data[["candidate_id"]] == candidate_id_production)

  if (
    base::nrow(data_selected) == 0L
  ) {
    cli::cli_abort(
      "No work item of the candidate {.val {candidate_id_production}}."
    )
  }

  if (
    base::anyDuplicated(dplyr::pull(data_selected, "fold_key")) > 0L
  ) {
    cli::cli_abort(
      "The candidate {.val {candidate_id_production}} has a fold twice."
    )
  }

  alpha_cov_run <-
    if (
      base::is.na(alpha_cov_override)
    ) {
      dplyr::pull(data_selected, "alpha_cov")
    } else {
      base::rep(alpha_cov_override, base::nrow(data_selected))
    }

  res <-
    data_selected |>
    dplyr::mutate(
      candidate_id = candidate_id_run,
      alpha_cov = alpha_cov_run,
      work_item_id = stringr::str_c(
        "association_ridge_cv__",
        candidate_id_run,
        "__",
        .data[["fold_key"]]
      )
    )

  return(res)
}
