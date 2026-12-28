#' @title Compute All Measures of Change From One Similarity Matrix
#' @description
#' Gives the similarity retained after a fixed lag, the speed of change
#' for the whole period and for a younger and an older part, and the
#' agreement of the two groups of sites, as one vector.
#' @param mat_similarity
#' Symmetric matrix, slices x slices, between groups, from
#' [compute_association_slice_similarity()].
#' @param vec_ages
#' Numeric vector. The ages of the slices in years, in matrix order.
#' @param lag_retained
#' Positive number. The lag of the retained similarity, in years.
#' @param min_lag
#' Non-negative number. The shortest lag used for the speed, in years.
#' @param age_boundary
#' Number. The age in years that separates the two parts.
#' @return
#' A named numeric vector with `similarity_retained`, `speed`,
#' `speed_younger`, `speed_older`, `speed_older_minus_younger`,
#' `speed_slice_quality` (the speed from the model with one term per
#' slice) and `agreement_same_slice` (mean agreement of the groups about
#' the same slice).
#' @seealso [fit_association_change_speed()],
#'   [compute_association_similarity_retained()],
#'   [compute_association_region_jackknife()]
#' @examples
#' \dontrun{
#' compute_association_change_measures(
#'   mat_similarity = mat_similarity,
#'   vec_ages = seq(1000, 11000, 1000),
#'   lag_retained = 5000,
#'   min_lag = 2000,
#'   age_boundary = 6000
#' )
#' }
#' @export
compute_association_change_measures <- function(
  mat_similarity,
  vec_ages,
  lag_retained,
  min_lag,
  age_boundary
) {
  assertthat::assert_that(
    assertthat::is.number(lag_retained),
    lag_retained %in% base::outer(vec_ages, vec_ages, FUN = "-"),
    lag_retained > 0,
    msg = "`lag_retained` must be a lag between two of the slices."
  )

  vec_retained <-
    compute_association_similarity_retained(
      mat_similarity = mat_similarity,
      vec_ages = vec_ages
    )

  vec_speed_periods <-
    fit_association_change_speed(
      mat_similarity = mat_similarity,
      vec_ages = vec_ages,
      min_lag = min_lag,
      age_boundary = age_boundary
    )

  res <-
    base::c(
      similarity_retained = vec_retained[[
        base::as.character(lag_retained)
      ]],
      fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages,
        min_lag = min_lag
      ),
      vec_speed_periods,
      speed_older_minus_younger = vec_speed_periods[["speed_older"]] -
        vec_speed_periods[["speed_younger"]],
      speed_slice_quality = fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages,
        flag_slice_quality = TRUE
      )[["speed"]],
      agreement_same_slice = base::mean(base::diag(mat_similarity))
    )

  return(res)
}
