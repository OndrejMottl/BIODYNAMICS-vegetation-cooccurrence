# Builds invented tuning summaries of the ladder search. The loss of a
#   setting grows with its distance in ladder steps from a chosen optimum,
#   plus an offset per division, so the best setting is known.
build_sjsdm_ladder_summary_fixture <- function(
  data_candidates,
  vec_best_lambda,
  vec_repeat_ids = 1:3,
  vec_failed_ids = base::character(0),
  loss_minimum = 0.2,
  source_id = "unit"
) {
  vec_ladder <-
    data_candidates |>
    dplyr::select("lambda_cov", "lambda_coef", "lambda_spatial") |>
    base::unlist(use.names = FALSE) |>
    base::unique() |>
    base::sort()

  vec_best_step <-
    base::match(vec_best_lambda, vec_ladder)

  res <-
    data_candidates |>
    dplyr::mutate(
      loss_base = loss_minimum * (
        1 +
          0.10 * base::abs(
            base::match(.data[["lambda_cov"]], vec_ladder) -
              vec_best_step[[1L]]
          ) +
          0.11 * base::abs(
            base::match(.data[["lambda_coef"]], vec_ladder) -
              vec_best_step[[2L]]
          ) +
          0.12 * base::abs(
            base::match(.data[["lambda_spatial"]], vec_ladder) -
              vec_best_step[[3L]]
          )
      )
    ) |>
    tidyr::crossing(repeat_id = base::as.integer(vec_repeat_ids)) |>
    dplyr::mutate(
      source_id = source_id,
      negative_log_likelihood_per_response =
        .data[["loss_base"]] + 0.001 * .data[["repeat_id"]],
      summary_status = dplyr::if_else(
        .data[["candidate_id"]] %in% vec_failed_ids,
        "incomplete",
        "ok"
      ),
      cv_strategy = "spatially_stratified_group_kfold",
      regularization_source = "unit_cv"
    ) |>
    dplyr::select(-"loss_base")

  return(res)
}
