#' @title Fit the Decay of Association Similarity with Separation
#' @description
#' Fits the exponential-plus-floor model
#' `S(d) = floor + (s0 - floor) * exp(-d * log(2) / half_life)` by
#' nonlinear least squares to the similarity of model pairs against their
#' separation, using only pairs at or above a minimum separation.
#' @param data_pairs
#' A data frame with the numeric columns `separation` and `similarity`.
#' Rows with a missing similarity are ignored.
#' @param min_separation
#' Non-negative numeric scalar. Only pairs with
#' `separation >= min_separation` enter the fit, because close pairs can
#' share data (for time, adjacent slices share sites and interpolated
#' samples).
#' @return
#' A one-row tibble with `n_pairs` (pairs in the fit), `s0` (similarity
#' extrapolated to zero separation), `floor` (the long-separation
#' asymptote), `half_life` (the separation over which the similarity
#' above the floor halves, in the units of `separation`) and
#' `flag_converged`. The parameters are `NA` when fewer than four pairs
#' are available or no fit converges.
#' @details
#' The fit uses the `"port"` algorithm with a positive lower bound on the
#' half-life and is started from several half-lives (fractions of the
#' median separation); the converged fit with the smallest residual sum of
#' squares is returned. The floor and `s0` are not bounded.
#' @seealso [compute_association_bootstrap()],
#'   [summarise_association_decay()]
#' @examples
#' \dontrun{
#' fit_association_decay(
#'   data_pairs = data_pairs_union_zero,
#'   min_separation = 2000
#' )
#' }
#' @export
fit_association_decay <- function(
  data_pairs,
  min_separation
) {
  assertthat::assert_that(
    base::is.data.frame(data_pairs),
    msg = "`data_pairs` must be a data frame."
  )

  vec_missing_columns <-
    base::setdiff(
      base::c("separation", "similarity"),
      base::colnames(data_pairs)
    )

  assertthat::assert_that(
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_pairs` lacks the columns: ",
      "{stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::is.numeric(min_separation) &&
      base::length(min_separation) == 1L &&
      !base::is.na(min_separation) &&
      min_separation >= 0,
    msg = "`min_separation` must be one non-negative number."
  )

  data_fit <-
    data_pairs |>
    dplyr::filter(
      !base::is.na(.data[["similarity"]]),
      .data[["separation"]] >= min_separation
    ) |>
    dplyr::select("separation", "similarity")

  n_pairs_fit <-
    base::nrow(data_fit)

  res_failed <-
    tibble::tibble(
      n_pairs = n_pairs_fit,
      s0 = NA_real_,
      floor = NA_real_,
      half_life = NA_real_,
      flag_converged = FALSE
    )

  if (
    n_pairs_fit < 4L
  ) {
    return(res_failed)
  }

  vec_separation <-
    dplyr::pull(data_fit, "separation")

  vec_similarity <-
    dplyr::pull(data_fit, "similarity")

  # Starting values: the floor from the most separated quarter of the pairs,
  #   s0 from the least separated quarter, and several half-lives, because
  #   the least-squares surface can have more than one local minimum.
  value_floor_start <-
    base::mean(
      vec_similarity[
        vec_separation >= stats::quantile(vec_separation, probs = 0.75)
      ]
    )

  value_s0_start <-
    base::mean(
      vec_similarity[
        vec_separation <= stats::quantile(vec_separation, probs = 0.25)
      ]
    )

  vec_half_life_start <-
    stats::median(vec_separation) * base::c(0.1, 0.25, 0.5, 1, 2)

  value_half_life_lower <-
    base::max(vec_separation) * 1e-6

  list_fits <-
    vec_half_life_start |>
    purrr::map(
      .f = ~ purrr::possibly(
        .f = stats::nls,
        otherwise = NULL
      )(
        formula = similarity ~
          floor + (s0 - floor) * base::exp(-separation * base::log(2) / h),
        data = data_fit,
        start = base::list(
          floor = value_floor_start,
          s0 = value_s0_start,
          h = .x
        ),
        algorithm = "port",
        lower = base::c(-Inf, -Inf, value_half_life_lower),
        control = stats::nls.control(maxiter = 200L, warnOnly = FALSE)
      )
    ) |>
    purrr::compact()

  if (
    base::length(list_fits) == 0L
  ) {
    return(res_failed)
  }

  vec_residual_ss <-
    list_fits |>
    purrr::map_dbl(.f = ~ base::sum(stats::residuals(.x)^2))

  mod_decay_best <-
    list_fits[[base::which.min(vec_residual_ss)]]

  vec_coefficients <-
    stats::coef(mod_decay_best)

  res <-
    tibble::tibble(
      n_pairs = n_pairs_fit,
      s0 = base::unname(vec_coefficients[["s0"]]),
      floor = base::unname(vec_coefficients[["floor"]]),
      half_life = base::unname(vec_coefficients[["h"]]),
      flag_converged = TRUE
    )

  return(res)
}
