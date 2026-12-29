#' @title Fit the Speed at Which Associations Change
#' @description
#' Fits a Gaussian GLM with a log link of the similarity of slices against
#' their lag and returns the loss rate per kyr, for the whole period or
#' for a younger and an older part.
#' @param mat_similarity
#' Symmetric matrix, slices x slices, from
#' [compute_association_slice_similarity()].
#' @param vec_ages
#' Numeric vector. The ages of the slices in years, in matrix order.
#' @param min_lag
#' Non-negative number. The shortest lag used, in years (default 2000).
#' @param age_boundary
#' `NULL` (default) for one speed, or the age in years that separates the
#' younger from the older part.
#' @param flag_slice_quality
#' Logical. If `TRUE`, the model has one term per slice for the quality
#' of its associations and uses all lags, including 0; `min_lag` is then
#' ignored. Default `FALSE`.
#' @return
#' A named numeric vector: `speed`, or `speed_younger` and `speed_older`.
#' `NA` when the fit does not converge.
#' @details
#' The model is `similarity = exp(a - speed * lag)`: with a speed of 0.05
#' the similarity falls by about 5 percent of its value per kyr. With an age
#' boundary, the lag of a pair is divided into the part of the interval
#' younger and the part older than the boundary, each with its own speed.
#' The function gives no interval, because pairs of slices are not
#' independent; see [compute_association_region_jackknife()].
#' @seealso [compute_association_change_measures()]
#' @examples
#' \dontrun{
#' fit_association_change_speed(
#'   mat_similarity = mat_similarity,
#'   vec_ages = seq(1000, 11000, 1000)
#' )
#' }
#' @export
fit_association_change_speed <- function(
  mat_similarity,
  vec_ages,
  min_lag = 2000,
  age_boundary = NULL,
  flag_slice_quality = FALSE
) {
  assertthat::assert_that(
    base::is.matrix(mat_similarity),
    base::is.numeric(mat_similarity),
    base::nrow(mat_similarity) == base::ncol(mat_similarity),
    base::is.numeric(vec_ages),
    base::length(vec_ages) == base::nrow(mat_similarity),
    !base::is.unsorted(vec_ages, strictly = TRUE),
    msg = stringr::str_c(
      "`mat_similarity` must be a square matrix and `vec_ages` its ",
      "increasing ages."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(min_lag) && min_lag >= 0,
    msg = "`min_lag` must be one non-negative number."
  )

  assertthat::assert_that(
    base::is.null(age_boundary) ||
      (
        assertthat::is.number(age_boundary) &&
          age_boundary > base::min(vec_ages) &&
          age_boundary < base::max(vec_ages)
      ),
    msg = "`age_boundary` must be NULL or one age between the slices."
  )

  assertthat::assert_that(
    assertthat::is.flag(flag_slice_quality),
    !base::is.na(flag_slice_quality),
    msg = "`flag_slice_quality` must be TRUE or FALSE."
  )

  mat_index_all <-
    base::which(
      base::upper.tri(mat_similarity, diag = TRUE),
      arr.ind = TRUE
    )

  vec_lag_all <-
    vec_ages[mat_index_all[, 2L]] - vec_ages[mat_index_all[, 1L]]

  vec_flag_used <-
    !base::is.na(mat_similarity[mat_index_all]) &
    (flag_slice_quality | vec_lag_all >= min_lag)

  mat_index <-
    mat_index_all[vec_flag_used, , drop = FALSE]

  vec_age_younger <-
    vec_ages[mat_index[, 1L]]

  vec_age_older <-
    vec_ages[mat_index[, 2L]]

  mat_lag_years <-
    if (
      base::is.null(age_boundary)
    ) {
      base::cbind(speed = vec_age_older - vec_age_younger)
    } else {
      base::cbind(
        speed_younger = base::pmax(
          0,
          base::pmin(vec_age_older, age_boundary) - vec_age_younger
        ),
        speed_older = base::pmax(
          0,
          vec_age_older - base::pmax(vec_age_younger, age_boundary)
        )
      )
    }

  mat_lag <-
    mat_lag_years / 1000

  n_slices <-
    base::length(vec_ages)

  # Either one common level, or one term per slice that both slices of a
  #   pair contribute to (twice for the pair of a slice with itself).
  mat_level <-
    if (
      flag_slice_quality
    ) {
      base::diag(n_slices)[mat_index[, 1L], , drop = FALSE] +
        base::diag(n_slices)[mat_index[, 2L], , drop = FALSE]
    } else {
      base::matrix(data = 1, nrow = base::nrow(mat_index), ncol = 1L)
    }

  vec_start_level <-
    if (
      flag_slice_quality
    ) {
      base::log(base::sqrt(base::pmax(0.05, base::diag(mat_similarity))))
    } else {
      -0.3
    }

  vec_speed_names <-
    base::colnames(mat_lag)

  if (
    base::nrow(mat_index) <= base::ncol(mat_level) + base::ncol(mat_lag)
  ) {
    cli::cli_abort(
      "{base::nrow(mat_index)} pair{?s} of slices {?is/are} too few for the
      model."
    )
  }

  # The start values keep the log link valid; the default start would fail
  #   on a similarity of 0 or below. Convergence is checked below, so the
  #   warning of glm.fit() is not needed.
  mod_speed <-
    base::suppressWarnings(
      stats::glm.fit(
        x = base::cbind(mat_level, -mat_lag),
        y = mat_similarity[mat_index],
        start = base::c(
          vec_start_level,
          base::rep(0.05, times = base::ncol(mat_lag))
        ),
        family = stats::gaussian(link = "log"),
        control = stats::glm.control(maxit = 200)
      )
    )

  vec_coefficients <-
    base::unname(purrr::chuck(mod_speed, "coefficients"))

  vec_speed <-
    vec_coefficients[
      base::ncol(mat_level) + base::seq_along(vec_speed_names)
    ]

  res <-
    if (
      purrr::chuck(mod_speed, "converged")
    ) {
      rlang::set_names(vec_speed, vec_speed_names)
    } else {
      rlang::set_names(
        base::rep(NA_real_, times = base::length(vec_speed_names)),
        vec_speed_names
      )
    }

  return(res)
}
