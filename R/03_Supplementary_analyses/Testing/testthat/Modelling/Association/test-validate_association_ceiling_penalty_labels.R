testthat::test_that(
  "validate_association_ceiling_penalty_labels() passes matching labels",
  {
    data_records <-
      tibble::tibble(
        source_model_id = base::c("europe_6000", "europe_14000"),
        covariance_penalty = base::c("unpenalised", "penalised"),
        lambda_cov = base::c(0, 0.1)
      )

    res <-
      validate_association_ceiling_penalty_labels(
        data_records = data_records
      )

    testthat::expect_identical(res, data_records)
  }
)

testthat::test_that(
  "validate_association_ceiling_penalty_labels() aborts on a mislabel",
  {
    testthat::expect_error(
      validate_association_ceiling_penalty_labels(
        data_records = tibble::tibble(
          source_model_id = base::c("europe_6000", "europe_14000"),
          covariance_penalty = base::c("penalised", "penalised"),
          lambda_cov = base::c(0, 0.1)
        )
      ),
      regexp = "europe_6000"
    )

    testthat::expect_error(
      validate_association_ceiling_penalty_labels(
        data_records = tibble::tibble(
          source_model_id = "america_6000",
          covariance_penalty = "unpenalised",
          lambda_cov = NA_real_
        )
      ),
      regexp = "america_6000"
    )
  }
)

testthat::test_that(
  "validate_association_ceiling_penalty_labels() validates its input",
  {
    testthat::expect_error(
      validate_association_ceiling_penalty_labels(
        data_records = tibble::tibble(source_model_id = "europe_6000")
      ),
      regexp = "data_records"
    )

    testthat::expect_error(
      validate_association_ceiling_penalty_labels(
        data_records = tibble::tibble(
          source_model_id = "europe_6000",
          covariance_penalty = "light",
          lambda_cov = 0
        )
      ),
      regexp = "covariance_penalty"
    )
  }
)
