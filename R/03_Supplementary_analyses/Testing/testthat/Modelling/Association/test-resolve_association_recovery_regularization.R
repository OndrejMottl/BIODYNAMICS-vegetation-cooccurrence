testthat::test_that(
  "resolve_association_recovery_regularization() replaces the penalty",
  {
    data_selection <-
      tibble::tibble(
        candidate_id = "candidate_008",
        alpha_cov = 0.5,
        alpha_coef = 0.5,
        lambda_cov = 0.1,
        lambda_coef = 0.1,
        regularization_source = "unit_cv",
        selection_status = "selected"
      )

    res <-
      resolve_association_recovery_regularization(
        data_selection = data_selection,
        regularization_variant = "ridge",
        lambda_cov = 0.1,
        alpha_cov = 1
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_named(res, base::names(data_selection))
    testthat::expect_equal(dplyr::pull(res, "lambda_cov"), 0.1)
    testthat::expect_equal(dplyr::pull(res, "alpha_cov"), 1)
    testthat::expect_equal(
      dplyr::pull(res, "candidate_id"),
      "recovery_ridge"
    )
    testthat::expect_equal(
      dplyr::pull(res, "regularization_source"),
      "recovery_override"
    )
    testthat::expect_equal(dplyr::pull(res, "alpha_coef"), 0.5)
    testthat::expect_equal(dplyr::pull(res, "lambda_coef"), 0.1)
    testthat::expect_equal(
      dplyr::pull(res, "selection_status"),
      "selected"
    )
  }
)

testthat::test_that(
  "resolve_association_recovery_regularization() removes the penalty",
  {
    res <-
      resolve_association_recovery_regularization(
        data_selection = tibble::tibble(
          candidate_id = "candidate_008",
          alpha_cov = 0.5,
          lambda_cov = 0.1,
          regularization_source = "tier_pooled"
        ),
        regularization_variant = "no_penalty",
        lambda_cov = 0,
        alpha_cov = 0.5
      )

    testthat::expect_equal(dplyr::pull(res, "lambda_cov"), 0)
    testthat::expect_equal(dplyr::pull(res, "alpha_cov"), 0.5)
    testthat::expect_equal(
      dplyr::pull(res, "candidate_id"),
      "recovery_no_penalty"
    )
  }
)

testthat::test_that(
  "resolve_association_recovery_regularization() passes a control through",
  {
    data_selection <-
      tibble::tibble(
        candidate_id = "candidate_008",
        alpha_cov = 0.5,
        lambda_cov = 0.1,
        regularization_source = "unit_cv"
      )

    res <-
      resolve_association_recovery_regularization(
        data_selection = data_selection,
        regularization_variant = "production"
      )

    testthat::expect_identical(res, data_selection)
  }
)

testthat::test_that(
  "resolve_association_recovery_regularization() validates its inputs",
  {
    data_selection <-
      tibble::tibble(
        candidate_id = "candidate_008",
        alpha_cov = 0.5,
        lambda_cov = 0.1,
        regularization_source = "unit_cv"
      )

    testthat::expect_error(
      resolve_association_recovery_regularization(
        data_selection = dplyr::select(data_selection, -"lambda_cov"),
        regularization_variant = "ridge",
        lambda_cov = 0.1,
        alpha_cov = 1
      ),
      regexp = "data_selection"
    )

    testthat::expect_error(
      resolve_association_recovery_regularization(
        data_selection = dplyr::bind_rows(data_selection, data_selection),
        regularization_variant = "ridge",
        lambda_cov = 0.1,
        alpha_cov = 1
      ),
      regexp = "data_selection"
    )

    testthat::expect_error(
      resolve_association_recovery_regularization(
        data_selection = data_selection,
        regularization_variant = "",
        lambda_cov = 0.1,
        alpha_cov = 1
      ),
      regexp = "regularization_variant"
    )

    testthat::expect_error(
      resolve_association_recovery_regularization(
        data_selection = data_selection,
        regularization_variant = "ridge",
        lambda_cov = 0.1
      ),
      regexp = "both"
    )

    testthat::expect_error(
      resolve_association_recovery_regularization(
        data_selection = data_selection,
        regularization_variant = "ridge",
        lambda_cov = -0.1,
        alpha_cov = 1
      ),
      regexp = "lambda_cov"
    )

    testthat::expect_error(
      resolve_association_recovery_regularization(
        data_selection = data_selection,
        regularization_variant = "ridge",
        lambda_cov = 0.1,
        alpha_cov = 1.5
      ),
      regexp = "alpha_cov"
    )

    testthat::expect_error(
      resolve_association_recovery_regularization(
        data_selection = data_selection,
        regularization_variant = "ridge",
        lambda_cov = Inf,
        alpha_cov = 1
      ),
      regexp = "lambda_cov"
    )
  }
)
