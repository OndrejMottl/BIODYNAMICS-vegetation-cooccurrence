#' @title Select the Common Strengths of the Ladder Search
#' @description
#' Keeps the settings with the same penalty strength on the associations,
#' climate and space, up to the largest common strength.
#' @param data_candidates
#' Table of settings from [build_sjsdm_ladder_candidates()].
#' @param common_lambda_max
#' Largest strength that is tried on all three parts together.
#' @return
#' `data_candidates` reduced to the common strengths, weakest first.
#' @examples
#' build_sjsdm_ladder_candidates(
#'   lambda_values = c(0, 0.01, 0.1, 1),
#'   common_lambda_max = 0.1
#' ) |>
#'   select_sjsdm_ladder_common_candidates(common_lambda_max = 0.1)
#' @seealso [build_sjsdm_ladder_candidates()]
#' @export
select_sjsdm_ladder_common_candidates <- function(
  data_candidates,
  common_lambda_max
) {
  assertthat::assert_that(
    base::is.data.frame(data_candidates) &&
      base::all(
        base::c("lambda_cov", "lambda_coef", "lambda_spatial") %in%
          base::colnames(data_candidates)
      ),
    msg = "`data_candidates` must hold the three lambda columns."
  )

  assertthat::assert_that(
    assertthat::is.number(common_lambda_max),
    msg = "`common_lambda_max` must be one number."
  )

  # The strengths come from one ladder, so equality is exact
  res <-
    data_candidates |>
    dplyr::filter(
      .data[["lambda_cov"]] == .data[["lambda_coef"]],
      .data[["lambda_cov"]] == .data[["lambda_spatial"]],
      .data[["lambda_cov"]] <= .env[["common_lambda_max"]]
    ) |>
    dplyr::arrange(.data[["lambda_cov"]])

  assertthat::assert_that(
    base::nrow(res) > 0L,
    msg = "No setting has one common strength."
  )

  return(res)
}
