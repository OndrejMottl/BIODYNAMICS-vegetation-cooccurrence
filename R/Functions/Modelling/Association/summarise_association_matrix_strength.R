#' @title Summarise the Strength of Residual Association Matrices
#' @description
#' Reduces the residual correlation matrix of each association record to
#' three numbers that show whether it holds any association: the mean and
#' the largest absolute off-diagonal correlation, and the share of taxon
#' pairs whose absolute correlation exceeds a threshold.
#' @param data_records
#' A data frame with one row per record and the columns `record_id` and
#' `mat_residual_correlation` (a list column of square taxon x taxon
#' correlation matrices).
#' @param threshold_abs_correlation
#' Numeric scalar between 0 and 1. A taxon pair counts as associated when
#' its absolute correlation is above this value. Default `0.1`.
#' @return
#' A tibble with one row per record and the columns `record_id`,
#' `n_taxon_pairs`, `mean_abs_correlation`, `max_abs_correlation` and
#' `share_abs_correlation_above`.
#' @details
#' Each taxon pair is counted once (the upper triangle). A matrix with
#' fewer than two taxa has no pair, so its three statistics are `NA`. A
#' matrix that is not square, or holds missing values, aborts.
#' @seealso [build_association_replicate_record()]
#' @examples
#' summarise_association_matrix_strength(
#'   data_records = tibble::tibble(
#'     record_id = "a",
#'     mat_residual_correlation = base::list(
#'       base::matrix(base::c(1, 0.3, 0.3, 1), nrow = 2L)
#'     )
#'   )
#' )
#' @export
summarise_association_matrix_strength <- function(
  data_records,
  threshold_abs_correlation = 0.1
) {
  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(
        base::c("record_id", "mat_residual_correlation") %in%
          base::names(data_records)
      ),
    msg = stringr::str_c(
      "`data_records` must be a data frame with `record_id` and ",
      "`mat_residual_correlation`."
    )
  )

  assertthat::assert_that(
    base::is.numeric(threshold_abs_correlation) &&
      base::length(threshold_abs_correlation) == 1L &&
      base::is.finite(threshold_abs_correlation) &&
      threshold_abs_correlation >= 0 &&
      threshold_abs_correlation <= 1,
    msg = "`threshold_abs_correlation` must be one number between 0 and 1."
  )

  res <-
    data_records |>
    tibble::as_tibble() |>
    dplyr::select("record_id", "mat_residual_correlation") |>
    dplyr::mutate(
      list_strength = purrr::map2(
        .x = .data[["mat_residual_correlation"]],
        .y = .data[["record_id"]],
        .f = ~ {
          if (
            !base::is.matrix(.x) || base::nrow(.x) != base::ncol(.x)
          ) {
            cli::cli_abort(
              "The matrix of record {.val {.y}} is not square."
            )
          }

          if (
            base::anyNA(.x)
          ) {
            cli::cli_abort(
              "The matrix of record {.val {.y}} holds missing values."
            )
          }

          vec_abs_correlation <-
            base::abs(.x[base::upper.tri(.x)])

          n_taxon_pairs <-
            base::length(vec_abs_correlation)

          if (
            n_taxon_pairs == 0L
          ) {
            return(
              tibble::tibble(
                n_taxon_pairs = 0L,
                mean_abs_correlation = NA_real_,
                max_abs_correlation = NA_real_,
                share_abs_correlation_above = NA_real_
              )
            )
          }

          tibble::tibble(
            n_taxon_pairs = n_taxon_pairs,
            mean_abs_correlation = base::mean(vec_abs_correlation),
            max_abs_correlation = base::max(vec_abs_correlation),
            share_abs_correlation_above = base::mean(
              vec_abs_correlation > threshold_abs_correlation
            )
          )
        }
      )
    ) |>
    dplyr::select("record_id", "list_strength") |>
    tidyr::unnest(cols = "list_strength")

  return(res)
}
