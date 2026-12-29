#' @title Build the Settings Used to Calibrate the Fitting Budget
#' @description
#' Returns the penalty settings that the calibration of the number of
#' iterations compares, for the tuning strategy of a profile.
#' @param config_cross_validation
#' Cross-validation settings of a profile, with `tuning_strategy`,
#' `regularization` and, for the ladder search, `ladder_search`.
#' @return
#' Table of settings. For the ladder search, the common strengths of the
#' first round; otherwise the full grid of
#' [build_sjsdm_regularization_candidates()].
#' @details
#' The table of the ladder search holds all reachable settings. Calibrating
#' on all of them would repeat near-identical fits, and the common
#' strengths span the whole range of penalties.
#' @seealso [build_sjsdm_ladder_candidates()]
#' @export
build_sjsdm_calibration_candidates <- function(config_cross_validation) {
  assertthat::assert_that(
    base::is.list(config_cross_validation) &&
      base::is.list(config_cross_validation[["regularization"]]),
    msg = "`config_cross_validation` must hold the penalty settings."
  )

  config_regularization <-
    config_cross_validation[["regularization"]]

  if (
    !base::identical(
      config_cross_validation[["tuning_strategy"]],
      "ladder"
    )
  ) {
    res_grid <-
      rlang::exec(
        .fn = build_sjsdm_regularization_candidates,
        !!!config_regularization
      )

    return(res_grid)
  }

  common_lambda_max <-
    purrr::chuck(
      config_cross_validation,
      "ladder_search",
      "common_lambda_max"
    )

  res <-
    build_sjsdm_ladder_candidates(
      lambda_values = purrr::chuck(config_regularization, "lambda_cov"),
      common_lambda_max = common_lambda_max,
      alpha_cov = purrr::chuck(config_regularization, "alpha_cov"),
      alpha_coef = purrr::chuck(config_regularization, "alpha_coef"),
      alpha_spatial = purrr::chuck(config_regularization, "alpha_spatial")
    ) |>
    select_sjsdm_ladder_common_candidates(
      common_lambda_max = common_lambda_max
    )

  return(res)
}
