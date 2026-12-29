#' @title Build the Neighbours of One Setting on the Ladder
#' @description
#' Returns one setting and the settings that differ from it by one step of
#' the ladder in exactly one of the three penalties.
#' @param data_candidates
#' Table of settings from [build_sjsdm_ladder_candidates()].
#' @param candidate_id
#' Identifier of the setting in the centre.
#' @return
#' Rows of `data_candidates`: the centre and up to six neighbours. At either
#' end of the ladder there are fewer neighbours.
#' @examples
#' build_sjsdm_ladder_candidates(
#'   lambda_values = c(0, 0.01, 0.1, 1),
#'   common_lambda_max = 0.1
#' ) |>
#'   build_sjsdm_ladder_neighbours(
#'     candidate_id = "ladder_cov_0.01_coef_0.01_spatial_0.01"
#'   )
#' @seealso [build_sjsdm_ladder_candidates()]
#' @export
build_sjsdm_ladder_neighbours <- function(
  data_candidates,
  candidate_id
) {
  vec_lambda_columns <-
    base::c("lambda_cov", "lambda_coef", "lambda_spatial")

  assertthat::assert_that(
    base::is.data.frame(data_candidates) &&
      base::all(
        base::c("candidate_id", vec_lambda_columns) %in%
          base::colnames(data_candidates)
      ),
    msg = "`data_candidates` must hold identifiers and lambda columns."
  )

  assertthat::assert_that(
    assertthat::is.string(candidate_id) &&
      base::sum(data_candidates[["candidate_id"]] == candidate_id) == 1L,
    msg = "`candidate_id` must name exactly one setting."
  )

  vec_ladder <-
    data_candidates |>
    dplyr::select(dplyr::all_of(vec_lambda_columns)) |>
    base::unlist(use.names = FALSE) |>
    base::unique() |>
    base::sort()

  data_centre <-
    data_candidates |>
    dplyr::filter(.data[["candidate_id"]] == .env[["candidate_id"]])

  res <-
    data_candidates |>
    dplyr::mutate(
      distance_steps =
        base::abs(
          base::match(.data[["lambda_cov"]], vec_ladder) -
            base::match(data_centre[["lambda_cov"]], vec_ladder)
        ) +
          base::abs(
            base::match(.data[["lambda_coef"]], vec_ladder) -
              base::match(data_centre[["lambda_coef"]], vec_ladder)
          ) +
          base::abs(
            base::match(.data[["lambda_spatial"]], vec_ladder) -
              base::match(data_centre[["lambda_spatial"]], vec_ladder)
          )
    ) |>
    dplyr::filter(.data[["distance_steps"]] <= 1L) |>
    dplyr::select(-"distance_steps")

  return(res)
}
