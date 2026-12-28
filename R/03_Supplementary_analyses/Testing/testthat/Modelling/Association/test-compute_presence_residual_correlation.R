testthat::test_that(
  "compute_presence_residual_correlation() equals residual correlations",
  {
    list_data <-
      withr::with_seed(
        seed = 900723L,
        code = base::list(
          mat_presence = base::matrix(
            stats::rbinom(120L, size = 1L, prob = 0.5),
            ncol = 3L,
            dimnames = base::list(NULL, base::c("a", "b", "c"))
          ),
          mat_position = base::matrix(stats::rnorm(80L), ncol = 2L)
        )
      )

    res <-
      rlang::exec(compute_presence_residual_correlation, !!!list_data)

    x <-
      list_data[["mat_position"]][, 1L]
    y <-
      list_data[["mat_position"]][, 2L]

    mat_residual <-
      stats::residuals(
        stats::lm(
          list_data[["mat_presence"]] ~ x + y + base::I(x^2) +
            base::I(y^2) + x:y
        )
      )

    testthat::expect_equal(
      res,
      stats::cor(mat_residual),
      ignore_attr = TRUE
    )
    testthat::expect_identical(
      base::rownames(res),
      base::c("a", "b", "c")
    )
  }
)

testthat::test_that(
  "compute_presence_residual_correlation() gives NA for constant taxa",
  {
    mat_presence <-
      base::cbind(a = base::rep(base::c(0, 1), 10L), b = 1)

    res <-
      compute_presence_residual_correlation(
        mat_presence = mat_presence,
        mat_position = withr::with_seed(
          seed = 900723L,
          code = base::matrix(stats::rnorm(40L), ncol = 2L)
        )
      )

    testthat::expect_equal(res[["a", "a"]], 1)
    testthat::expect_true(base::is.na(res[["a", "b"]]))
  }
)

testthat::test_that(
  "compute_presence_residual_correlation() validates its inputs",
  {
    testthat::expect_error(
      compute_presence_residual_correlation(
        mat_presence = base::matrix(2, 10L, 2L),
        mat_position = base::matrix(1:20, ncol = 2L)
      ),
      "presence/absence"
    )
    testthat::expect_error(
      compute_presence_residual_correlation(
        mat_presence = base::matrix(
          1,
          nrow = 5L,
          ncol = 1L,
          dimnames = base::list(NULL, "a")
        ),
        mat_position = base::matrix(1:10, ncol = 2L)
      ),
      "more than 6 sites"
    )
  }
)
