testthat::test_that("common strengths are equal in all parts and sorted", {
  data_common <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    ) |>
    select_sjsdm_ladder_common_candidates(common_lambda_max = 0.1)

  testthat::expect_equal(data_common$lambda_cov, c(0, 0.01, 0.1))
  testthat::expect_equal(data_common$lambda_coef, data_common$lambda_cov)
  testthat::expect_equal(data_common$lambda_spatial, data_common$lambda_cov)
})

testthat::test_that("a table without a common strength is rejected", {
  testthat::expect_error(
    select_sjsdm_ladder_common_candidates(
      data_candidates = tibble::tibble(
        lambda_cov = 0,
        lambda_coef = 0.1,
        lambda_spatial = 0
      ),
      common_lambda_max = 0.1
    ),
    "common strength"
  )
})
