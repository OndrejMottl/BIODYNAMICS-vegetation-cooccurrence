#' @title Compute Intervals by Leaving Out One Region of Sites at a Time
#' @description
#' Gives the standard error and the confidence interval of estimates from
#' the same estimates with each region of sites left out in turn.
#' @param vec_estimate
#' Named numeric vector. The estimates from all sites.
#' @param mat_left_out
#' Numeric matrix with the same row names and one column per region: the
#' estimates without that region.
#' @param level
#' Number between 0 and 1. The confidence level (default 0.95).
#' @return
#' A tibble with one row per estimate: `measure`, `estimate`,
#' `standard_error`, `df`, `lwr_95` and `upr_95` (named after `level`),
#' `n_regions`.
#' @details
#' This is the delete-one-group jackknife. With G regions, the variance is
#' (G - 1) / G times the sum of squared deviations of the G estimates from
#' their mean, and the interval uses the t distribution with G - 1 degrees
#' of freedom. A whole region leaves all slices and both groups at once,
#' so that the dependence between slices is carried through. The regions
#' must be of about equal size. An estimate with a missing value in any
#' region has no interval.
#' @seealso [build_association_site_regions()],
#'   [compute_association_continent_difference()]
#' @examples
#' \dontrun{
#' compute_association_region_jackknife(
#'   vec_estimate = vec_estimate,
#'   mat_left_out = mat_left_out
#' )
#' }
#' @export
compute_association_region_jackknife <- function(
  vec_estimate,
  mat_left_out,
  level = 0.95
) {
  assertthat::assert_that(
    base::is.numeric(vec_estimate),
    !base::is.null(base::names(vec_estimate)),
    base::is.matrix(mat_left_out),
    base::is.numeric(mat_left_out),
    base::identical(
      base::rownames(mat_left_out),
      base::names(vec_estimate)
    ),
    msg = stringr::str_c(
      "`mat_left_out` must have one row per element of `vec_estimate`, ",
      "with the same names."
    )
  )

  assertthat::assert_that(
    base::ncol(mat_left_out) >= 2L,
    msg = "`mat_left_out` must hold two or more regions."
  )

  assertthat::assert_that(
    assertthat::is.number(level) && level > 0 && level < 1,
    msg = "`level` must be one number between 0 and 1."
  )

  n_regions <-
    base::ncol(mat_left_out)

  mat_deviation <-
    mat_left_out - base::rowMeans(mat_left_out)

  vec_standard_error <-
    base::sqrt(
      (n_regions - 1) / n_regions * base::rowSums(mat_deviation^2)
    )

  value_quantile <-
    stats::qt(p = 1 - (1 - level) / 2, df = n_regions - 1)

  text_level <-
    base::format(100 * level)

  res <-
    tibble::tibble(
      measure = base::names(vec_estimate),
      estimate = base::unname(vec_estimate),
      standard_error = base::unname(vec_standard_error),
      df = n_regions - 1,
      "lwr_{text_level}" := .data[["estimate"]] -
        value_quantile * .data[["standard_error"]],
      "upr_{text_level}" := .data[["estimate"]] +
        value_quantile * .data[["standard_error"]],
      n_regions = n_regions
    )

  return(res)
}
