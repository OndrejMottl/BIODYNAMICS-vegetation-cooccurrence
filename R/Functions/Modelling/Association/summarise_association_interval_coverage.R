#' @title Summarise How Often the Intervals Hold the True Value
#' @description
#' Gives, for every scenario, continent and measure, the coverage of the
#' intervals and the median error, for each continent and for the
#' difference between them, and applies the pass rule.
#' @param data_runs
#' Rows of [compute_association_interval_check()] with the columns
#' `scenario_id`, `continent_id` and `run_index`.
#' @param min_coverage
#' Number between 0 and 1. The smallest coverage that passes.
#' @param max_relative_error
#' Positive number. The largest median error as a share of the truth.
#' @param vec_max_absolute_error
#' Named numeric vector: per measure, the median error that always
#' passes. Only these measures are judged.
#' @param vec_measures_absolute_only
#' Character vector. Measures for which the relative limit does not apply.
#' @param vec_continents_difference
#' Two continents; the second is subtracted from the first.
#' @return
#' A tibble with one row per scenario, continent (or `difference`) and
#' measure: `n_runs`, `truth_median`, `error_median`, `coverage`,
#' `half_width_median`, `max_error` and `flag_passed` (`NA` for measures
#' that are not judged).
#' @details
#' Runs of the two continents are independent; they are paired by their
#' index to obtain differences. A run without an interval does not cover.
#' @seealso [compute_association_interval_check()]
#' @examples
#' \dontrun{
#' summarise_association_interval_coverage(
#'   data_runs = data_runs,
#'   min_coverage = 0.9,
#'   max_relative_error = 0.1,
#'   vec_max_absolute_error = c(speed = 0.005)
#' )
#' }
#' @export
summarise_association_interval_coverage <- function(
  data_runs,
  min_coverage,
  max_relative_error,
  vec_max_absolute_error,
  vec_measures_absolute_only = "similarity_retained",
  vec_continents_difference = base::c("europe", "america")
) {
  vec_required_columns <-
    base::c(
      "scenario_id",
      "continent_id",
      "run_index",
      "measure",
      "estimate",
      "standard_error",
      "df",
      "lwr_95",
      "upr_95",
      "truth"
    )

  assertthat::assert_that(
    base::is.data.frame(data_runs) &&
      base::all(vec_required_columns %in% base::names(data_runs)),
    msg = stringr::str_c(
      "`data_runs` must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(min_coverage),
    min_coverage > 0 && min_coverage < 1,
    assertthat::is.number(max_relative_error) && max_relative_error > 0,
    base::is.numeric(vec_max_absolute_error),
    !base::is.null(base::names(vec_max_absolute_error)),
    base::length(vec_continents_difference) == 2L,
    msg = "The limits of the pass rule must be valid numbers."
  )

  data_difference <-
    data_runs |>
    dplyr::filter(
      .data[["continent_id"]] == vec_continents_difference[[1L]]
    ) |>
    dplyr::inner_join(
      dplyr::filter(
        data_runs,
        .data[["continent_id"]] == vec_continents_difference[[2L]]
      ),
      by = dplyr::join_by("scenario_id", "run_index", "measure"),
      suffix = base::c("_first", "_second"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      truth = .data[["truth_first"]] - .data[["truth_second"]],
      estimate = .data[["estimate_first"]] - .data[["estimate_second"]],
      variance_first = .data[["standard_error_first"]]^2,
      variance_second = .data[["standard_error_second"]]^2,
      variance = .data[["variance_first"]] + .data[["variance_second"]],
      df = .data[["variance"]]^2 /
        (
          .data[["variance_first"]]^2 / .data[["df_first"]] +
            .data[["variance_second"]]^2 / .data[["df_second"]]
        ),
      half_width = stats::qt(p = 0.975, df = .data[["df"]]) *
        base::sqrt(.data[["variance"]]),
      lwr_95 = .data[["estimate"]] - .data[["half_width"]],
      upr_95 = .data[["estimate"]] + .data[["half_width"]],
      continent_id = "difference"
    )

  res <-
    dplyr::bind_rows(data_runs, data_difference) |>
    dplyr::mutate(
      flag_covered = dplyr::coalesce(
        .data[["lwr_95"]] <= .data[["truth"]] &
          .data[["truth"]] <= .data[["upr_95"]],
        FALSE
      )
    ) |>
    dplyr::summarise(
      n_runs = dplyr::n(),
      truth_median = stats::median(.data[["truth"]], na.rm = TRUE),
      error_median = stats::median(
        .data[["estimate"]] - .data[["truth"]],
        na.rm = TRUE
      ),
      coverage = base::mean(.data[["flag_covered"]]),
      half_width_median = stats::median(
        (.data[["upr_95"]] - .data[["lwr_95"]]) / 2,
        na.rm = TRUE
      ),
      .by = base::c("scenario_id", "continent_id", "measure")
    ) |>
    dplyr::mutate(
      max_absolute_error = base::unname(
        vec_max_absolute_error[.data[["measure"]]]
      ),
      max_error = dplyr::if_else(
        condition = .data[["measure"]] %in% vec_measures_absolute_only,
        true = .data[["max_absolute_error"]],
        false = base::pmax(
          .data[["max_absolute_error"]],
          max_relative_error * base::abs(.data[["truth_median"]])
        )
      ),
      flag_passed = .data[["coverage"]] >= min_coverage &
        base::abs(.data[["error_median"]]) <= .data[["max_error"]]
    ) |>
    dplyr::mutate(
      flag_passed = dplyr::if_else(
        condition = base::is.na(.data[["max_absolute_error"]]),
        true = NA,
        false = .data[["flag_passed"]]
      )
    ) |>
    dplyr::select(-"max_absolute_error")

  return(res)
}
