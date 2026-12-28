testthat::test_that("the ladder search calibrates the common strengths", {
  data_candidates <-
    build_sjsdm_calibration_candidates(
      config_cross_validation = list(
        tuning_strategy = "ladder",
        ladder_search = list(common_lambda_max = 0.1),
        regularization = list(
          alpha_cov = 1,
          alpha_coef = 1,
          alpha_spatial = 1,
          lambda_cov = c(0, 0.01, 0.1, 1),
          lambda_coef = c(0, 0.01, 0.1, 1),
          lambda_spatial = c(0, 0.01, 0.1, 1)
        )
      )
    )

  testthat::expect_equal(data_candidates$lambda_coef, c(0, 0.01, 0.1))
})

testthat::test_that("other strategies calibrate their full grid", {
  config_regularization <-
    list(
      alpha_cov = 0.5,
      alpha_coef = 0.5,
      alpha_spatial = 0.5,
      lambda_cov = c(0, 0.1),
      lambda_coef = c(0, 0.1),
      lambda_spatial = c(0, 0.1)
    )

  testthat::expect_identical(
    build_sjsdm_calibration_candidates(
      config_cross_validation = list(
        tuning_strategy = "staged",
        regularization = config_regularization
      )
    ),
    rlang::exec(
      build_sjsdm_regularization_candidates,
      !!!config_regularization
    )
  )
})
