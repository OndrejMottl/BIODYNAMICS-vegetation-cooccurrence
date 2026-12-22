testthat::test_that(
  "summarise_association_matrix_strength() summarises each matrix",
  {
    mat_structured <-
      base::matrix(
        data = base::c(
          1, 0.5, -0.2,
          0.5, 1, 0.05,
          -0.2, 0.05, 1
        ),
        nrow = 3L
      )

    mat_identity <-
      base::diag(3L)

    data_records <-
      tibble::tibble(
        record_id = base::c("structured", "identity"),
        mat_residual_correlation = base::list(mat_structured, mat_identity)
      )

    res <-
      summarise_association_matrix_strength(
        data_records = data_records
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(
        "record_id",
        "n_taxon_pairs",
        "mean_abs_correlation",
        "max_abs_correlation",
        "share_abs_correlation_above"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      base::c("structured", "identity")
    )
    testthat::expect_equal(dplyr::pull(res, "n_taxon_pairs"), base::c(3L, 3L))
    testthat::expect_equal(
      dplyr::pull(res, "mean_abs_correlation"),
      base::c((0.5 + 0.2 + 0.05) / 3, 0),
      tolerance = 1e-8
    )
    testthat::expect_equal(
      dplyr::pull(res, "max_abs_correlation"),
      base::c(0.5, 0),
      tolerance = 1e-8
    )
    testthat::expect_equal(
      dplyr::pull(res, "share_abs_correlation_above"),
      base::c(2 / 3, 0),
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "summarise_association_matrix_strength() applies the threshold",
  {
    res <-
      summarise_association_matrix_strength(
        data_records = tibble::tibble(
          record_id = "a",
          mat_residual_correlation = base::list(
            base::matrix(
              data = base::c(1, 0.3, 0.6, 0.3, 1, 0.1, 0.6, 0.1, 1),
              nrow = 3L
            )
          )
        ),
        threshold_abs_correlation = 0.5
      )

    testthat::expect_equal(
      dplyr::pull(res, "share_abs_correlation_above"),
      1 / 3,
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "summarise_association_matrix_strength() gives NA without a taxon pair",
  {
    res <-
      summarise_association_matrix_strength(
        data_records = tibble::tibble(
          record_id = "single",
          mat_residual_correlation = base::list(base::matrix(1, nrow = 1L))
        )
      )

    testthat::expect_equal(dplyr::pull(res, "n_taxon_pairs"), 0L)
    testthat::expect_true(
      base::is.na(dplyr::pull(res, "mean_abs_correlation"))
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res, "max_abs_correlation"))
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res, "share_abs_correlation_above"))
    )
  }
)

testthat::test_that(
  "summarise_association_matrix_strength() validates its inputs",
  {
    testthat::expect_error(
      summarise_association_matrix_strength(
        data_records = tibble::tibble(record_id = "a")
      ),
      regexp = "data_records"
    )

    testthat::expect_error(
      summarise_association_matrix_strength(
        data_records = tibble::tibble(
          record_id = "a",
          mat_residual_correlation = base::list(base::diag(2L))
        ),
        threshold_abs_correlation = 1.5
      ),
      regexp = "threshold_abs_correlation"
    )

    testthat::expect_error(
      summarise_association_matrix_strength(
        data_records = tibble::tibble(
          record_id = "a",
          mat_residual_correlation = base::list(
            base::matrix(1, nrow = 2L, ncol = 3L)
          )
        )
      ),
      regexp = "square"
    )

    testthat::expect_error(
      summarise_association_matrix_strength(
        data_records = tibble::tibble(
          record_id = "a",
          mat_residual_correlation = base::list(
            base::matrix(base::c(1, NA, NA, 1), nrow = 2L)
          )
        )
      ),
      regexp = "missing"
    )
  }
)
