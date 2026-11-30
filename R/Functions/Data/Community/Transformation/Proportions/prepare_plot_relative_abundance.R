#' @title Prepare Plot Relative Abundance
#' @description
#' Converts the recorded values of vegetation plots (cover or counts) to
#' relative abundance: each value divided by the total of its plot.
#' @param data_community
#' A data frame with one row per plot and taxon. It must contain the
#' columns `sample_name` (the plot) and `value` (the recorded cover or
#' count: numeric, not negative and not missing).
#' @return
#' The input data frame with `value` replaced by the relative abundance,
#' that is the value divided by the sum of `value` within its
#' `sample_name`. The values of each plot sum to 1. All other columns and
#' the row order are kept.
#' @details
#' Plot sources record values on different scales: sPlotOpen records
#' cover, BIEN records counts. Relative abundance puts both on the scale
#' of the pollen proportions of [prepare_community_proportions()], so
#' that one minimum-proportion threshold
#' ([filter_community_by_minimum_proportion()]) can be applied to plots
#' of every source.
#'
#' The total of a plot includes every taxon recorded in it, so the
#' conversion belongs before any taxon filter, as for pollen. The
#' function stops with an error when a value is negative or missing, or
#' when the values of a plot sum to zero.
#' @seealso [prepare_community_proportions()],
#'   [filter_community_by_minimum_proportion()]
#' @export
prepare_plot_relative_abundance <- function(data_community) {
  assertthat::assert_that(
    base::is.data.frame(data_community),
    msg = "'data_community' must be a data frame."
  )
  assertthat::assert_that(
    base::all(
      base::c("sample_name", "value") %in% base::names(data_community)
    ),
    msg = "'data_community' must contain columns 'sample_name' and 'value'."
  )
  assertthat::assert_that(
    base::is.numeric(data_community[["value"]]),
    msg = "The 'value' column of 'data_community' must be numeric."
  )

  vec_values <-
    data_community[["value"]]

  is_invalid_value <-
    base::is.na(vec_values) | vec_values < 0

  if (
    base::any(is_invalid_value)
  ) {
    n_invalid_values <-
      base::sum(is_invalid_value)

    cli::cli_abort(
      c(
        "Plot values cannot be negative or missing.",
        "x" = "{n_invalid_values} value{?s} affected."
      )
    )
  }

  data_plot_totals <-
    data_community |>
    dplyr::summarise(
      plot_total = base::sum(.data[["value"]]),
      .by = "sample_name"
    )

  vec_empty_plots <-
    data_plot_totals |>
    dplyr::filter(.data[["plot_total"]] == 0) |>
    dplyr::pull("sample_name")

  if (
    base::length(vec_empty_plots) > 0L
  ) {
    cli::cli_abort(
      c(
        "The values of a plot cannot sum to zero.",
        "x" = "Plot{?s} affected: {.val {vec_empty_plots}}."
      )
    )
  }

  res_relative_abundance <-
    data_community |>
    dplyr::mutate(
      value = .data[["value"]] / base::sum(.data[["value"]]),
      .by = "sample_name"
    )

  return(res_relative_abundance)
}
