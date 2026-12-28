testthat::test_that("a setting inside the ladder has six neighbours", {
  data_neighbours <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    ) |>
    build_sjsdm_ladder_neighbours(
      candidate_id = "ladder_cov_0.1_coef_0.1_spatial_0.1"
    )

  testthat::expect_equal(nrow(data_neighbours), 7L)
  testthat::expect_true(
    "ladder_cov_1_coef_0.1_spatial_0.1" %in% data_neighbours$candidate_id
  )
})

testthat::test_that("the weakest setting has only stronger neighbours", {
  data_neighbours <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    ) |>
    build_sjsdm_ladder_neighbours(
      candidate_id = "ladder_cov_0_coef_0_spatial_0"
    )

  testthat::expect_equal(nrow(data_neighbours), 4L)
})

testthat::test_that("an unknown setting is rejected", {
  testthat::expect_error(
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1),
      common_lambda_max = 0.1
    ) |>
      build_sjsdm_ladder_neighbours(candidate_id = "missing"),
    "candidate_id"
  )
})
