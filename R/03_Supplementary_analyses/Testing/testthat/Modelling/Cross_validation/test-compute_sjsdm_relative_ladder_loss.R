testthat::test_that("units with proportional losses count the same", {
  data_unit <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    ) |>
    build_sjsdm_ladder_summary_fixture(
      vec_best_lambda = c(0.01, 0.01, 0.01),
      source_id = "a"
    )

  data_relative <-
    compute_sjsdm_relative_ladder_loss(
      data_tuning_summary = dplyr::bind_rows(
        data_unit,
        dplyr::mutate(
          data_unit,
          source_id = "b",
          negative_log_likelihood_per_response =
            6 * .data$negative_log_likelihood_per_response
        )
      ),
      common_lambda_max = 0.1
    )

  testthat::expect_equal(nrow(data_relative), 2L * 3L)
  testthat::expect_true(all(data_relative$repeat_id == 1L))
  testthat::expect_equal(
    data_relative$loss_relative[data_relative$source_id == "a"],
    data_relative$loss_relative[data_relative$source_id == "b"]
  )
})

testthat::test_that("units with a failed common strength are dropped", {
  data_relative <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    ) |>
    build_sjsdm_ladder_summary_fixture(
      vec_best_lambda = c(0.01, 0.01, 0.01),
      vec_failed_ids = "ladder_cov_0_coef_0_spatial_0"
    ) |>
    compute_sjsdm_relative_ladder_loss(common_lambda_max = 0.1)

  testthat::expect_equal(nrow(data_relative), 0L)
})
