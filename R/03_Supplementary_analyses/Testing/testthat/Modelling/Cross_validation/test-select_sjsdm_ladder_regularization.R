testthat::test_that("the selection has the columns of the staged search", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  data_selection <-
    select_sjsdm_ladder_regularization(
      data_candidates = data_candidates,
      data_tuning_summary = build_sjsdm_ladder_summary_fixture(
        data_candidates = data_candidates,
        vec_best_lambda = c(0, 0.01, 0.01)
      ),
      vec_repeat_ids = 1:3,
      common_lambda_max = 0.1
    )

  data_empty <-
    build_sjsdm_empty_unit_regularization_selection()

  testthat::expect_equal(names(data_selection), names(data_empty))
  testthat::expect_equal(
    purrr::map_chr(data_selection, typeof),
    purrr::map_chr(data_empty, typeof)
  )
  testthat::expect_equal(data_selection$lambda_cov, 0)
  testthat::expect_equal(data_selection$lambda_coef, 0.01)
  # Mean of the second and third division
  testthat::expect_equal(data_selection$selection_metric_value, 0.2025)
})

testthat::test_that("a winner without all divisions stops the unit", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  data_summary <-
    build_sjsdm_ladder_summary_fixture(
      data_candidates = data_candidates,
      vec_best_lambda = c(0, 0.01, 0.01)
    ) |>
    dplyr::filter(
      .data$repeat_id != 1L |
        .data$candidate_id != "ladder_cov_0_coef_0.01_spatial_0.01"
    )

  testthat::expect_error(
    select_sjsdm_ladder_regularization(
      data_candidates = data_candidates,
      data_tuning_summary = data_summary,
      vec_repeat_ids = 1:3,
      common_lambda_max = 0.1
    ),
    "every division"
  )
})

testthat::test_that("a unit without a usable setting stays empty", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  data_selection <-
    select_sjsdm_ladder_regularization(
      data_candidates = data_candidates,
      data_tuning_summary = build_sjsdm_ladder_summary_fixture(
        data_candidates = data_candidates,
        vec_best_lambda = c(0, 0, 0),
        vec_failed_ids = data_candidates$candidate_id
      ),
      vec_repeat_ids = 1:3,
      common_lambda_max = 0.1
    )

  testthat::expect_equal(nrow(data_selection), 0L)
})
