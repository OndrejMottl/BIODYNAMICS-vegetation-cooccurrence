#' @title Fit Mixed Models of the Speed at Which Associations Change
#' @description
#' Fits three models of the similarity of slices against their lag and
#' returns the loss rate per kyr with the standard error of each model.
#' @param mat_similarity
#' Symmetric matrix, slices x slices, from
#' [compute_association_slice_similarity()].
#' @param vec_ages
#' Numeric vector. The ages of the slices in years, in matrix order.
#' @param min_lag
#' Non-negative number. The shortest lag used, in years (default 2000).
#' @return
#' A tibble with one row per model: `model_id`, `estimate`,
#' `standard_error`, `df`, `lwr_95`, `upr_95` and `flag_usable`. The
#' numbers are `NA` when the fit is not usable.
#' @details
#' All models are Gaussian with a log link, as in
#' [fit_association_change_speed()]:
#' \itemize{
#'   \item `curve`: the curve alone, with the standard error of the GLM;
#'   \item `slice_effects`: one random effect per slice, to which both
#'     slices of a pair contribute;
#'   \item `slice_effects_time`: the same and an exponential correlation
#'     between pairs of similar ages.
#' }
#' A fit is usable when it converges and, for the mixed models, when its
#' Hessian is positive definite. The models serve as a comparison only:
#' their intervals are too narrow, because they do not describe the
#' errors that slices share through their sites.
#' @seealso [compute_association_mixed_model_check()],
#'   [compute_association_region_jackknife()]
#' @examples
#' \dontrun{
#' fit_association_change_mixed_models(
#'   mat_similarity = mat_similarity,
#'   vec_ages = seq(1000, 11000, 1000)
#' )
#' }
#' @export
fit_association_change_mixed_models <- function(
  mat_similarity,
  vec_ages,
  min_lag = 2000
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

  mat_index_all <-
    base::which(base::upper.tri(mat_similarity), arr.ind = TRUE)

  vec_flag_used <-
    !base::is.na(mat_similarity[mat_index_all]) &
    vec_ages[mat_index_all[, 2L]] - vec_ages[mat_index_all[, 1L]] >=
      min_lag

  mat_index <-
    mat_index_all[vec_flag_used, , drop = FALSE]

  n_slices <-
    base::length(vec_ages)

  if (
    base::nrow(mat_index) <= n_slices
  ) {
    cli::cli_abort(
      "{base::nrow(mat_index)} pair{?s} of slices {?is/are} too few for a
      model with one effect for each of {n_slices} slices."
    )
  }

  vec_age_younger <-
    vec_ages[mat_index[, 1L]] / 1000

  vec_age_older <-
    vec_ages[mat_index[, 2L]] / 1000

  data_pairs <-
    base::data.frame(
      similarity = mat_similarity[mat_index],
      lag = vec_age_older - vec_age_younger,
      ages_pair = glmmTMB::numFactor(vec_age_younger, vec_age_older),
      all_pairs = base::factor(1L)
    )

  # One column per slice, 1 for the two slices of the pair.
  data_pairs[["mat_slices"]] <-
    base::diag(n_slices)[mat_index[, 1L], , drop = FALSE] +
    base::diag(n_slices)[mat_index[, 2L], , drop = FALSE]

  # The start values keep the log link valid. Convergence is checked
  #   below, so the warnings of the fits are not needed. A fit that stops
  #   with an error is recorded as not usable.
  vec_start <-
    base::c(-0.3, -0.05)

  mod_curve <-
    base::suppressWarnings(
      stats::glm(
        formula = similarity ~ lag,
        family = stats::gaussian(link = "log"),
        data = data_pairs,
        start = vec_start,
        control = stats::glm.control(maxit = 200)
      )
    )

  list_mixed_models <-
    base::list(
      slice_effects = similarity ~ lag +
        homdiag(0 + mat_slices | all_pairs),
      slice_effects_time = similarity ~ lag +
        homdiag(0 + mat_slices | all_pairs) +
        exp(ages_pair + 0 | all_pairs)
    ) |>
    purrr::map(
      .f = ~ base::suppressWarnings(
        base::suppressMessages(
          rlang::try_fetch(
            glmmTMB::glmmTMB(
              formula = .x,
              family = stats::gaussian(link = "log"),
              data = data_pairs,
              start = base::list(beta = vec_start),
              control = glmmTMB::glmmTMBControl(parallel = 1L)
            ),
            error = function(cnd) NULL
          )
        )
      )
    )

  data_curve <-
    tibble::tibble(
      model_id = "curve",
      estimate = -stats::coef(mod_curve)[["lag"]],
      standard_error = base::sqrt(stats::vcov(mod_curve)["lag", "lag"]),
      df = stats::df.residual(mod_curve),
      flag_fitted = purrr::chuck(mod_curve, "converged")
    )

  data_mixed_models <-
    list_mixed_models |>
    purrr::map(
      .f = ~ if (
        base::is.null(.x)
      ) {
        tibble::tibble(
          estimate = NA_real_,
          standard_error = NA_real_,
          df = Inf,
          flag_fitted = FALSE
        )
      } else {
        tibble::tibble(
          estimate = -glmmTMB::fixef(.x)[["cond"]][["lag"]],
          standard_error = base::suppressWarnings(
            base::sqrt(stats::vcov(.x)[["cond"]]["lag", "lag"])
          ),
          df = Inf,
          flag_fitted = purrr::chuck(.x, "fit", "convergence") == 0 &&
            base::isTRUE(purrr::chuck(.x, "sdr", "pdHess"))
        )
      }
    ) |>
    purrr::list_rbind(names_to = "model_id")

  res <-
    dplyr::bind_rows(data_curve, data_mixed_models) |>
    dplyr::mutate(
      flag_usable = .data[["flag_fitted"]] &
        base::is.finite(.data[["standard_error"]]),
      estimate = dplyr::if_else(
        condition = .data[["flag_usable"]],
        true = .data[["estimate"]],
        false = NA_real_
      ),
      standard_error = dplyr::if_else(
        condition = .data[["flag_usable"]],
        true = .data[["standard_error"]],
        false = NA_real_
      ),
      half_width = stats::qt(p = 0.975, df = .data[["df"]]) *
        .data[["standard_error"]],
      lwr_95 = .data[["estimate"]] - .data[["half_width"]],
      upr_95 = .data[["estimate"]] + .data[["half_width"]]
    ) |>
    dplyr::select(
      "model_id",
      "estimate",
      "standard_error",
      "df",
      "lwr_95",
      "upr_95",
      "flag_usable"
    )

  return(res)
}
