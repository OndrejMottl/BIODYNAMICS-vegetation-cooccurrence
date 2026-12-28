#' @title Compute the Loss of Association Similarity Over a Lag Window
#' @description
#' Gives the speed at which similarity decays as the average loss per unit
#' of separation between two fixed separations of a fitted decay curve,
#' with percentile intervals from the bootstrap fits.
#' @param data_pairs
#' A data frame with the numeric columns `separation` and `similarity`,
#' the pairs the decay was fitted to.
#' @param data_decay_fit
#' One row from [fit_association_decay()].
#' @param data_decay_bootstrap
#' Draws of [fit_association_decay()] from
#' [compute_association_bootstrap()].
#' @param min_separation
#' Non-negative number. The smallest separation used in the fit.
#' @param vec_separation_window
#' Two increasing numbers: the start and the end of the window.
#' @param separation_unit
#' Positive number. The loss is given per this many units of separation
#' (default 1000, that is per kyr for separations in years).
#' @return
#' A one-row tibble with `separation_start`, `separation_end`,
#' `similarity_start` and `similarity_end` (fitted similarity at the two
#' separations), `loss_per_unit`, `share_retained` (end divided by start),
#' the limits `*_lwr_95` and `*_upr_95` of the last four, `n_bootstrap`,
#' `n_bootstrap_converged` and `flag_window_in_fit` (the window lies
#' within the separations used in the fit). Estimates are `NA` when the
#' fit did not converge, limits also when no draw converged.
#' @details
#' The half-life of the decay model is the separation over which the
#' similarity *above the floor* halves. Half-life and floor compensate
#' each other in the fit, so the half-life is a poor measure of speed.
#' The loss over a fixed window uses only the fitted curve where there are
#' data. The intervals use the converged draws only.
#' @seealso [fit_association_decay()], [summarise_association_decay()]
#' @examples
#' \dontrun{
#' compute_association_decay_loss(
#'   data_pairs = data_pairs,
#'   data_decay_fit = data_decay_fit,
#'   data_decay_bootstrap = data_decay_bootstrap,
#'   min_separation = 2000,
#'   vec_separation_window = c(2000, 10000)
#' )
#' }
#' @export
compute_association_decay_loss <- function(
  data_pairs,
  data_decay_fit,
  data_decay_bootstrap,
  min_separation,
  vec_separation_window,
  separation_unit = 1000
) {
  assertthat::assert_that(
    base::is.data.frame(data_pairs),
    base::all(
      base::c("separation", "similarity") %in% base::names(data_pairs)
    ),
    msg = "`data_pairs` must hold `separation` and `similarity`."
  )

  vec_parameter_columns <-
    base::c("s0", "floor", "half_life", "flag_converged")

  assertthat::assert_that(
    base::is.data.frame(data_decay_fit),
    base::nrow(data_decay_fit) == 1L,
    base::all(vec_parameter_columns %in% base::names(data_decay_fit)),
    msg = "`data_decay_fit` must be one row from fit_association_decay()."
  )

  assertthat::assert_that(
    base::is.data.frame(data_decay_bootstrap),
    base::all(vec_parameter_columns %in% base::names(data_decay_bootstrap)),
    msg = stringr::str_c(
      "`data_decay_bootstrap` must hold draws of fit_association_decay()."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(min_separation),
    !base::is.na(min_separation),
    min_separation >= 0,
    msg = "`min_separation` must be one non-negative number."
  )

  assertthat::assert_that(
    base::is.numeric(vec_separation_window),
    base::length(vec_separation_window) == 2L,
    !base::anyNA(vec_separation_window),
    vec_separation_window[[1L]] < vec_separation_window[[2L]],
    msg = "`vec_separation_window` must be two increasing numbers."
  )

  assertthat::assert_that(
    assertthat::is.number(separation_unit),
    !base::is.na(separation_unit),
    separation_unit > 0,
    msg = "`separation_unit` must be one positive number."
  )

  value_start <-
    vec_separation_window[[1L]]

  value_end <-
    vec_separation_window[[2L]]

  # The point estimate in the first row, the converged draws below it.
  data_estimates <-
    dplyr::bind_rows(
      dplyr::select(data_decay_fit, dplyr::all_of(vec_parameter_columns)),
      data_decay_bootstrap |>
        dplyr::filter(.data[["flag_converged"]] %in% TRUE) |>
        dplyr::select(dplyr::all_of(vec_parameter_columns))
    ) |>
    dplyr::mutate(
      amplitude = .data[["s0"]] - .data[["floor"]],
      similarity_start = .data[["floor"]] +
        .data[["amplitude"]] *
          base::exp(-value_start * base::log(2) / .data[["half_life"]]),
      similarity_end = .data[["floor"]] +
        .data[["amplitude"]] *
          base::exp(-value_end * base::log(2) / .data[["half_life"]]),
      loss_per_unit = (.data[["similarity_start"]] -
        .data[["similarity_end"]]) *
        separation_unit /
        (value_end - value_start),
      share_retained = .data[["similarity_end"]] /
        .data[["similarity_start"]]
    )

  data_draws <-
    dplyr::slice(data_estimates, -1L)

  flag_limits <-
    base::isTRUE(dplyr::pull(data_decay_fit, "flag_converged")) &&
    base::nrow(data_draws) > 0L

  data_measures <-
    base::c(
      "similarity_start",
      "similarity_end",
      "loss_per_unit",
      "share_retained"
    ) |>
    purrr::map(
      .f = ~ {
        vec_limits <-
          if (
            flag_limits
          ) {
            stats::quantile(
              x = dplyr::pull(data_draws, .x),
              probs = base::c(0.025, 0.975),
              names = FALSE
            )
          } else {
            base::c(NA_real_, NA_real_)
          }

        tibble::tibble(
          "{.x}" := dplyr::pull(data_estimates, .x)[[1L]],
          "{.x}_lwr_95" := vec_limits[[1L]],
          "{.x}_upr_95" := vec_limits[[2L]]
        )
      }
    ) |>
    purrr::list_cbind()

  vec_separation_fit <-
    data_pairs |>
    dplyr::filter(
      !base::is.na(.data[["similarity"]]),
      .data[["separation"]] >= min_separation
    ) |>
    dplyr::pull("separation")

  res <-
    tibble::tibble(
      separation_start = value_start,
      separation_end = value_end
    ) |>
    dplyr::bind_cols(data_measures) |>
    dplyr::mutate(
      n_bootstrap = base::nrow(data_decay_bootstrap),
      n_bootstrap_converged = base::nrow(data_draws),
      flag_window_in_fit = base::length(vec_separation_fit) > 0L &&
        value_start >= base::min(vec_separation_fit) &&
        value_end <= base::max(vec_separation_fit)
    )

  return(res)
}
