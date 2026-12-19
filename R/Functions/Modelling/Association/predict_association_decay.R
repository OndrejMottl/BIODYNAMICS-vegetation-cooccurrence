#' @title Predict the Fitted Association Decay Curve
#' @description
#' Evaluates a fitted exponential-plus-floor decay on a grid of
#' separations, with a pointwise 95 % band from the bootstrap draws.
#' @param data_decay_fit
#' The one-row result of [fit_association_decay()].
#' @param data_decay_bootstrap
#' The draws of [compute_association_bootstrap()] with
#' [fit_association_decay()]; only converged draws are used.
#' @param vec_separation
#' Non-negative numeric vector of separations.
#' @return
#' A tibble with one row per separation and the columns `separation`,
#' `similarity_fitted`, `lwr_95` and `upr_95` (2.5th and 97.5th
#' percentiles of the curves of the converged draws). All values are `NA`
#' when the point fit did not converge; the band is `NA` when no draw
#' converged.
#' @seealso [fit_association_decay()]
#' @examples
#' \dontrun{
#' predict_association_decay(
#'   data_decay_fit = data_fit_europe,
#'   data_decay_bootstrap = data_bootstrap_europe,
#'   vec_separation = base::seq(0, 17500, by = 100)
#' )
#' }
#' @export
predict_association_decay <- function(
  data_decay_fit,
  data_decay_bootstrap,
  vec_separation
) {
  vec_parameter_columns <-
    base::c("s0", "floor", "half_life", "flag_converged")

  vec_missing_columns <-
    base::setdiff(vec_parameter_columns, base::colnames(data_decay_fit))

  assertthat::assert_that(
    base::is.data.frame(data_decay_fit),
    base::nrow(data_decay_fit) == 1L,
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_decay_fit` must be one row from fit_association_decay(); ",
      "missing columns: {stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_decay_bootstrap),
    base::all(vec_parameter_columns %in% base::colnames(data_decay_bootstrap)),
    msg = "`data_decay_bootstrap` must hold draws of fit_association_decay()."
  )

  assertthat::assert_that(
    base::is.numeric(vec_separation) &&
      !base::anyNA(vec_separation) &&
      base::all(vec_separation >= 0),
    msg = "`vec_separation` must be non-negative numbers without NA."
  )

  flag_point_converged <-
    base::isTRUE(dplyr::pull(data_decay_fit, "flag_converged"))

  data_draws <-
    data_decay_bootstrap |>
    dplyr::filter(.data[["flag_converged"]] %in% TRUE)

  n_separations <-
    base::length(vec_separation)

  n_draws <-
    base::nrow(data_draws)

  # The curves of all converged draws: one row per separation, one column
  #   per draw
  mat_floor <-
    base::matrix(
      data = dplyr::pull(data_draws, "floor"),
      nrow = n_separations,
      ncol = n_draws,
      byrow = TRUE
    )

  mat_amplitude <-
    base::matrix(
      data = dplyr::pull(data_draws, "s0") - dplyr::pull(data_draws, "floor"),
      nrow = n_separations,
      ncol = n_draws,
      byrow = TRUE
    )

  mat_decay <-
    base::exp(
      -base::outer(
        X = vec_separation,
        Y = base::log(2) / dplyr::pull(data_draws, "half_life")
      )
    )

  mat_curves <-
    mat_floor + mat_amplitude * mat_decay

  vec_similarity_fitted <-
    if (
      flag_point_converged
    ) {
      dplyr::pull(data_decay_fit, "floor") +
        (dplyr::pull(data_decay_fit, "s0") -
          dplyr::pull(data_decay_fit, "floor")) *
          base::exp(
            -vec_separation * base::log(2) /
              dplyr::pull(data_decay_fit, "half_life")
          )
    } else {
      base::rep(NA_real_, base::length(vec_separation))
    }

  flag_band <-
    flag_point_converged && base::nrow(data_draws) > 0L

  vec_lwr_95 <-
    base::seq_along(vec_separation) |>
    purrr::map_dbl(
      .f = ~ dplyr::if_else(
        condition = flag_band,
        true = stats::quantile(
          x = mat_curves[.x, ],
          probs = 0.025,
          names = FALSE,
          na.rm = TRUE
        ),
        false = NA_real_
      )
    )

  vec_upr_95 <-
    base::seq_along(vec_separation) |>
    purrr::map_dbl(
      .f = ~ dplyr::if_else(
        condition = flag_band,
        true = stats::quantile(
          x = mat_curves[.x, ],
          probs = 0.975,
          names = FALSE,
          na.rm = TRUE
        ),
        false = NA_real_
      )
    )

  res <-
    tibble::tibble(
      separation = vec_separation,
      similarity_fitted = vec_similarity_fitted,
      lwr_95 = vec_lwr_95,
      upr_95 = vec_upr_95
    )

  return(res)
}
