#' @title Load the Stored Cross-Validation Fold Scores of Production Models
#' @description
#' Reads the fold scores of every candidate that the production
#' cross-validation fitted, for each model of a ridge check design.
#' @param data_design
#' A data frame from [build_association_ridge_cv_design()] with
#' `source_model_id`, `store_path` and `target_suffix`; a model that
#' occurs in several rows is read once.
#' @param read_target_fn
#' Function with the arguments `name` and `store` that reads one target.
#' Default [targets::tar_read_raw()]; injected in tests.
#' @return
#' A tibble of the stored `data_sjsdm_candidate_fold_metrics_<suffix>` of
#' every model, one row per candidate and fold, preceded by
#' `source_model_id`.
#' @details
#' The production store is only read.
#' @seealso [build_association_ridge_cv_design()],
#'   [summarise_association_ridge_cv_comparison()]
#' @examples
#' \dontrun{
#' load_association_cv_fold_metrics(
#'   data_design = data_association_ridge_cv_design
#' )
#' }
#' @export
load_association_cv_fold_metrics <- function(
  data_design,
  read_target_fn = targets::tar_read_raw
) {
  vec_required_columns <-
    base::c("source_model_id", "store_path", "target_suffix")

  assertthat::assert_that(
    base::is.data.frame(data_design),
    base::nrow(data_design) > 0L,
    base::all(vec_required_columns %in% base::names(data_design)),
    msg = stringr::str_c(
      "`data_design` must be a non-empty data frame with the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.function(read_target_fn),
    msg = "`read_target_fn` must be a function."
  )

  data_models <-
    data_design |>
    dplyr::select("source_model_id", "store_path", "target_suffix") |>
    dplyr::distinct()

  if (
    base::anyDuplicated(dplyr::pull(data_models, "source_model_id")) > 0L
  ) {
    cli::cli_abort("A model has more than one store or target suffix.")
  }

  res <-
    data_models |>
    dplyr::mutate(
      data_fold_metrics = purrr::map2(
        .x = .data[["store_path"]],
        .y = .data[["target_suffix"]],
        .f = ~ read_target_fn(
          name = stringr::str_c("data_sjsdm_candidate_fold_metrics_", .y),
          store = .x
        )
      )
    ) |>
    dplyr::select("source_model_id", "data_fold_metrics") |>
    tidyr::unnest(cols = "data_fold_metrics")

  return(res)
}
