testthat::test_that("build_sjsdm_ladder_candidates() lists reachable steps", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  testthat::expect_named(
    data_candidates,
    c(
      "candidate_id",
      "alpha_cov",
      "alpha_coef",
      "alpha_spatial",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial"
    )
  )

  # Three common strengths, six settings in each of the two gaps between
  #   them, and three steps from 0.1 to 1
  testthat::expect_equal(nrow(data_candidates), 3L + 6L + 6L + 3L)
  testthat::expect_false(any(duplicated(data_candidates$candidate_id)))
  testthat::expect_true(all(data_candidates$alpha_cov == 1))
  testthat::expect_false(
    any(
      data_candidates$lambda_cov == 1 &
        data_candidates$lambda_coef == 1
    )
  )
})

testthat::test_that("build_sjsdm_ladder_candidates() ignores input order", {
  data_sorted <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.001, 0.003, 0.01),
      common_lambda_max = 0.01
    )

  data_unsorted <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0.01, 0, 0.003, 0.001),
      common_lambda_max = 0.01
    )

  testthat::expect_identical(data_sorted, data_unsorted)
  testthat::expect_true(
    "ladder_cov_0.003_coef_0.003_spatial_0.001" %in%
      data_sorted$candidate_id
  )
})

testthat::test_that("build_sjsdm_ladder_candidates() rejects bad input", {
  testthat::expect_error(
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.1),
      common_lambda_max = 0.1
    ),
    "lambda_values"
  )

  testthat::expect_error(
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.1, 1),
      common_lambda_max = 0.5
    ),
    "common_lambda_max"
  )

  testthat::expect_error(
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.1, 1),
      common_lambda_max = 0.1,
      alpha_cov = 2
    ),
    "alpha"
  )
})
