#' @title Summarise an Association Decay Fit with Its Null
#' @description
#' Reports the decay parameters with bootstrap intervals, compares the
#' long-separation floor with the permutation null, and gives the share of
#' long-separation pairs that exceed their own null.
#' @param data_pairs
#' The pair table the fit was made on (one group and one similarity mode),
#' with the columns `separation`, `similarity`, `null_upr_95` and
#' `flag_exceeds_null`. Rows with a missing similarity are ignored.
#' @param data_decay_fit
#' The one-row result of [fit_association_decay()] on `data_pairs`.
#' @param data_decay_bootstrap
#' The draws of [compute_association_bootstrap()] with
#' [fit_association_decay()], with the columns of `data_decay_fit` and
#' `draw_index`.
#' @param min_separation
#' The minimum separation used in the fit.
#' @param vec_long_separation_range
#' Numeric vector of length 2. Pairs with a separation in this closed
#' range are the long-separation pairs.
#' @return
#' A one-row tibble with `n_pairs` (pairs with a similarity),
#' `n_pairs_fit`; `s0`, `floor` and `half_life` with `_lwr_95` and
#' `_upr_95` (2.5th and 97.5th percentiles over the converged draws);
#' `n_bootstrap` and `n_bootstrap_converged`; `null_upr_95_mean` (mean
#' null 97.5th percentile over the pairs in the fit);
#' `flag_floor_above_null` (`floor_lwr_95 > null_upr_95_mean`);
#' `n_pairs_long` and `fraction_exceeding_long`.
#' @details
#' Interval and comparison columns are `NA` when the point fit or every
#' draw failed, and the long-separation columns are `NA` (with
#' `n_pairs_long = 0`) when no pair falls in the range.
#' @seealso [fit_association_decay()], [compute_association_bootstrap()]
#' @examples
#' \dontrun{
#' summarise_association_decay(
#'   data_pairs = data_pairs_europe,
#'   data_decay_fit = data_fit_europe,
#'   data_decay_bootstrap = data_bootstrap_europe,
#'   min_separation = 2000,
#'   vec_long_separation_range = base::c(13500, 20000)
#' )
#' }
#' @export
summarise_association_decay <- function(
  data_pairs,
  data_decay_fit,
  data_decay_bootstrap,
  min_separation,
  vec_long_separation_range
) {
  vec_parameter_columns <-
    base::c("n_pairs", "s0", "floor", "half_life", "flag_converged")

  assertthat::assert_that(
    base::is.data.frame(data_pairs),
    base::all(
      base::c(
        "separation",
        "similarity",
        "null_upr_95",
        "flag_exceeds_null"
      ) %in% base::colnames(data_pairs)
    ),
    msg = stringr::str_c(
      "`data_pairs` must contain 'separation', 'similarity', ",
      "'null_upr_95' and 'flag_exceeds_null'."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_decay_fit),
    base::nrow(data_decay_fit) == 1L,
    base::all(vec_parameter_columns %in% base::colnames(data_decay_fit)),
    msg = "`data_decay_fit` must be one row from fit_association_decay()."
  )

  assertthat::assert_that(
    base::is.data.frame(data_decay_bootstrap),
    base::all(
      vec_parameter_columns %in% base::colnames(data_decay_bootstrap)
    ),
    msg = stringr::str_c(
      "`data_decay_bootstrap` must hold draws of fit_association_decay()."
    )
  )

  assertthat::assert_that(
    base::is.numeric(min_separation) &&
      base::length(min_separation) == 1L &&
      !base::is.na(min_separation),
    msg = "`min_separation` must be one number."
  )

  assertthat::assert_that(
    base::is.numeric(vec_long_separation_range) &&
      base::length(vec_long_separation_range) == 2L &&
      !base::anyNA(vec_long_separation_range) &&
      vec_long_separation_range[[1]] <= vec_long_separation_range[[2]],
    msg = stringr::str_c(
      "`vec_long_separation_range` must be two ordered numbers ",
      "(lower and upper separation)."
    )
  )

  data_pairs_defined <-
    data_pairs |>
    dplyr::filter(!base::is.na(.data[["similarity"]]))

  data_pairs_fit <-
    data_pairs_defined |>
    dplyr::filter(.data[["separation"]] >= min_separation)

  data_pairs_long <-
    data_pairs_defined |>
    dplyr::filter(
      .data[["separation"]] >= vec_long_separation_range[[1]],
      .data[["separation"]] <= vec_long_separation_range[[2]]
    )

  data_bootstrap_converged <-
    data_decay_bootstrap |>
    dplyr::filter(.data[["flag_converged"]] %in% TRUE)

  n_bootstrap_converged <- base::nrow(data_bootstrap_converged)

  flag_point_converged <-
    base::isTRUE(dplyr::pull(data_decay_fit, "flag_converged"))

  data_intervals <-
    base::c("s0", "floor", "half_life") |>
    purrr::map(
      .f = ~ {
        vec_draws <-
          dplyr::pull(data_bootstrap_converged, .x)

        vec_limits <-
          if (
            flag_point_converged && n_bootstrap_converged > 0L
          ) {
            stats::quantile(
              x = vec_draws,
              probs = base::c(0.025, 0.975),
              names = FALSE
            )
          } else {
            base::c(NA_real_, NA_real_)
          }

        tibble::tibble(
          "{.x}" := dplyr::pull(data_decay_fit, .x),
          "{.x}_lwr_95" := vec_limits[[1]],
          "{.x}_upr_95" := vec_limits[[2]]
        )
      }
    ) |>
    purrr::list_cbind()

  value_null_upr_95_mean <-
    if (
      base::nrow(data_pairs_fit) > 0L
    ) {
      base::mean(dplyr::pull(data_pairs_fit, "null_upr_95"), na.rm = TRUE)
    } else {
      NA_real_
    }

  n_pairs_long <- base::nrow(data_pairs_long)

  res <-
    tibble::tibble(
      n_pairs = base::nrow(data_pairs_defined),
      n_pairs_fit = base::nrow(data_pairs_fit)
    ) |>
    dplyr::bind_cols(data_intervals) |>
    dplyr::mutate(
      n_bootstrap = base::nrow(data_decay_bootstrap),
      n_bootstrap_converged = n_bootstrap_converged,
      null_upr_95_mean = value_null_upr_95_mean,
      flag_floor_above_null = .data[["floor_lwr_95"]] >
        .data[["null_upr_95_mean"]],
      n_pairs_long = n_pairs_long,
      fraction_exceeding_long = dplyr::if_else(
        condition = n_pairs_long > 0L,
        true = base::mean(dplyr::pull(data_pairs_long, "flag_exceeds_null")),
        false = NA_real_
      )
    )

  return(res)
}
