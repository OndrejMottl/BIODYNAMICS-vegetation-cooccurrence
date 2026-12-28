#' @title Build the Penalty Settings of the Ladder Search
#' @description
#' Builds the fixed table of all penalty settings that the ladder search can
#' reach: one common strength on the associations, climate and space, and
#' the settings one step weaker or stronger in one of the three parts.
#' @param lambda_values
#' Numeric vector of unique finite non-negative penalty strengths, the
#' ladder. At least three values.
#' @param common_lambda_max
#' One value of `lambda_values`: the largest strength that is tried on all
#' three parts together. Larger values are reached only as a step from it.
#' @param alpha_cov,alpha_coef,alpha_spatial
#' Elastic-net mixing values between zero and one. In sjSDM the ridge
#' weight is `alpha * lambda`, so the default of 1 is a pure ridge penalty.
#' @return
#' Tibble with `candidate_id`, the three alpha and the three lambda columns,
#' one row per setting. The identifier names the three strengths and does
#' not depend on the order or number of the other settings.
#' @details
#' The table is the same for every unit of a profile, so its hash identifies
#' the search. Which settings a unit fits is decided by
#' [resolve_sjsdm_ladder_state()].
#' @examples
#' build_sjsdm_ladder_candidates(
#'   lambda_values = c(0, 0.01, 0.1, 1),
#'   common_lambda_max = 0.1
#' )
#' @seealso [build_sjsdm_ladder_neighbours()],
#'   [resolve_sjsdm_ladder_state()]
#' @export
build_sjsdm_ladder_candidates <- function(
  lambda_values,
  common_lambda_max,
  alpha_cov = 1,
  alpha_coef = 1,
  alpha_spatial = 1
) {
  assertthat::assert_that(
    base::is.numeric(lambda_values) &&
      base::length(lambda_values) >= 3L &&
      base::all(base::is.finite(lambda_values)) &&
      base::all(lambda_values >= 0) &&
      !base::any(base::duplicated(lambda_values)),
    msg = stringr::str_c(
      "`lambda_values` must hold at least three unique finite ",
      "non-negative strengths."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(common_lambda_max) &&
      common_lambda_max %in% lambda_values,
    msg = "`common_lambda_max` must be one of `lambda_values`."
  )

  vec_alpha <-
    base::c(
      alpha_cov = alpha_cov,
      alpha_coef = alpha_coef,
      alpha_spatial = alpha_spatial
    )

  assertthat::assert_that(
    base::is.numeric(vec_alpha) &&
      base::length(vec_alpha) == 3L &&
      base::all(base::is.finite(vec_alpha)) &&
      base::all(vec_alpha >= 0 & vec_alpha <= 1),
    msg = "The alpha values must be single numbers between zero and one."
  )

  vec_ladder <-
    base::sort(base::as.numeric(lambda_values))

  # Positions on the ladder: a step changes one part by one position
  data_common <-
    tibble::tibble(
      step_common = base::which(vec_ladder <= common_lambda_max)
    )

  data_steps <-
    tibble::tribble(
      ~shift_cov, ~shift_coef, ~shift_spatial,
      0L, 0L, 0L,
      -1L, 0L, 0L,
      1L, 0L, 0L,
      0L, -1L, 0L,
      0L, 1L, 0L,
      0L, 0L, -1L,
      0L, 0L, 1L
    )

  res <-
    tidyr::crossing(data_common, data_steps) |>
    dplyr::mutate(
      step_cov = .data[["step_common"]] + .data[["shift_cov"]],
      step_coef = .data[["step_common"]] + .data[["shift_coef"]],
      step_spatial = .data[["step_common"]] + .data[["shift_spatial"]]
    ) |>
    dplyr::filter(
      dplyr::if_all(
        dplyr::all_of(base::c("step_cov", "step_coef", "step_spatial")),
        ~ dplyr::between(.x, 1L, base::length(vec_ladder))
      )
    ) |>
    dplyr::distinct(
      .data[["step_cov"]],
      .data[["step_coef"]],
      .data[["step_spatial"]]
    ) |>
    dplyr::arrange(
      .data[["step_cov"]],
      .data[["step_coef"]],
      .data[["step_spatial"]]
    ) |>
    dplyr::mutate(
      alpha_cov = base::as.numeric(vec_alpha[["alpha_cov"]]),
      alpha_coef = base::as.numeric(vec_alpha[["alpha_coef"]]),
      alpha_spatial = base::as.numeric(vec_alpha[["alpha_spatial"]]),
      lambda_cov = vec_ladder[.data[["step_cov"]]],
      lambda_coef = vec_ladder[.data[["step_coef"]]],
      lambda_spatial = vec_ladder[.data[["step_spatial"]]],
      candidate_id = stringr::str_c(
        "ladder_cov_",
        base::format(
          .data[["lambda_cov"]],
          scientific = FALSE,
          trim = TRUE,
          drop0trailing = TRUE
        ),
        "_coef_",
        base::format(
          .data[["lambda_coef"]],
          scientific = FALSE,
          trim = TRUE,
          drop0trailing = TRUE
        ),
        "_spatial_",
        base::format(
          .data[["lambda_spatial"]],
          scientific = FALSE,
          trim = TRUE,
          drop0trailing = TRUE
        )
      )
    ) |>
    dplyr::select(
      "candidate_id",
      "alpha_cov",
      "alpha_coef",
      "alpha_spatial",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial"
    )

  return(res)
}
