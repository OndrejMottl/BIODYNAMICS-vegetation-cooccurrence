#' @title Compute the Difference of Two Continents With Its Interval
#' @description
#' Subtracts the estimates of a second continent from those of a first
#' one, with a Welch interval from their standard errors.
#' @param data_first,data_second
#' Tables from [compute_association_region_jackknife()] with the columns
#' `measure`, `estimate`, `standard_error` and `df`.
#' @param level
#' Number between 0 and 1. The confidence level (default 0.95).
#' @return
#' A tibble with one row per measure held by both tables: `measure`,
#' `estimate` (first minus second), `standard_error`, `df`, `lwr_95` and
#' `upr_95` (named after `level`).
#' @details
#' The two continents share no sites, so the variances add. The degrees of
#' freedom follow Welch and Satterthwaite.
#' @seealso [compute_association_region_jackknife()]
#' @examples
#' \dontrun{
#' compute_association_continent_difference(
#'   data_first = data_europe,
#'   data_second = data_america
#' )
#' }
#' @export
compute_association_continent_difference <- function(
  data_first,
  data_second,
  level = 0.95
) {
  vec_required_columns <-
    base::c("measure", "estimate", "standard_error", "df")

  assertthat::assert_that(
    base::is.data.frame(data_first) &&
      base::all(vec_required_columns %in% base::names(data_first)),
    base::is.data.frame(data_second) &&
      base::all(vec_required_columns %in% base::names(data_second)),
    msg = stringr::str_c(
      "Both tables must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(level) && level > 0 && level < 1,
    msg = "`level` must be one number between 0 and 1."
  )

  text_level <-
    base::format(100 * level)

  res <-
    dplyr::inner_join(
      dplyr::select(data_first, dplyr::all_of(vec_required_columns)),
      dplyr::select(data_second, dplyr::all_of(vec_required_columns)),
      by = dplyr::join_by("measure"),
      suffix = base::c("_first", "_second"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      variance_first = .data[["standard_error_first"]]^2,
      variance_second = .data[["standard_error_second"]]^2,
      estimate = .data[["estimate_first"]] - .data[["estimate_second"]],
      standard_error = base::sqrt(
        .data[["variance_first"]] + .data[["variance_second"]]
      ),
      df = (.data[["variance_first"]] + .data[["variance_second"]])^2 /
        (
          .data[["variance_first"]]^2 / .data[["df_first"]] +
            .data[["variance_second"]]^2 / .data[["df_second"]]
        ),
      half_width = stats::qt(p = 1 - (1 - level) / 2, df = .data[["df"]]) *
        .data[["standard_error"]],
      "lwr_{text_level}" := .data[["estimate"]] - .data[["half_width"]],
      "upr_{text_level}" := .data[["estimate"]] + .data[["half_width"]]
    ) |>
    dplyr::select(
      "measure",
      "estimate",
      "standard_error",
      "df",
      dplyr::all_of(
        stringr::str_c(base::c("lwr_", "upr_"), text_level)
      )
    )

  return(res)
}
