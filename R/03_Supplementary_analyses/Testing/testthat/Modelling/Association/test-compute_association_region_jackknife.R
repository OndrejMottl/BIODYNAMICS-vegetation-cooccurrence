testthat::test_that(
  "compute_association_region_jackknife() matches a worked case",
  {
    # Estimates without each region: 1, 2 and 6, mean 3, squared deviations
    #   4 + 1 + 9 = 14, variance 2 / 3 * 14, t(2) quantile 4.302653.
    res <-
      compute_association_region_jackknife(
        vec_estimate = base::c(speed = 3.5),
        mat_left_out = base::matrix(
          base::c(1, 2, 6),
          nrow = 1L,
          dimnames = base::list("speed", NULL)
        )
      )

    value_se <-
      base::sqrt(28 / 3)

    testthat::expect_equal(dplyr::pull(res, "standard_error"), value_se)
    testthat::expect_equal(
      dplyr::pull(res, "lwr_95"),
      3.5 - 4.302653 * value_se,
      tolerance = 1e-6
    )
    testthat::expect_equal(
      dplyr::pull(res, "upr_95"),
      3.5 + 4.302653 * value_se,
      tolerance = 1e-6
    )
    testthat::expect_equal(dplyr::pull(res, "df"), 2)
    testthat::expect_identical(dplyr::pull(res, "n_regions"), 3L)
  }
)

testthat::test_that(
  "compute_association_region_jackknife() equals the error of a mean",
  {
    # For a mean of equal groups the jackknife gives the usual standard
    #   error of the group means.
    vec_values <-
      base::c(2, 4, 4, 7, 9)

    mat_left_out <-
      base::matrix(
        base::vapply(
          X = 1:5,
          FUN = function(index) base::mean(vec_values[-index]),
          FUN.VALUE = base::numeric(1)
        ),
        nrow = 1L,
        dimnames = base::list("mean", NULL)
      )

    res <-
      compute_association_region_jackknife(
        vec_estimate = base::c(mean = base::mean(vec_values)),
        mat_left_out = mat_left_out
      )

    testthat::expect_equal(
      dplyr::pull(res, "standard_error"),
      stats::sd(vec_values) / base::sqrt(5)
    )
  }
)

testthat::test_that(
  "compute_association_region_jackknife() names the level and keeps NA",
  {
    res <-
      compute_association_region_jackknife(
        vec_estimate = base::c(a = 1, b = 2),
        mat_left_out = base::matrix(
          base::c(1, NA, 2, 2),
          nrow = 2L,
          dimnames = base::list(base::c("a", "b"), NULL)
        ),
        level = 0.9
      )

    testthat::expect_true(
      base::all(base::c("lwr_90", "upr_90") %in% base::names(res))
    )
    testthat::expect_identical(
      base::is.na(dplyr::pull(res, "lwr_90")),
      base::c(FALSE, TRUE)
    )
  }
)

testthat::test_that(
  "compute_association_region_jackknife() validates its inputs",
  {
    testthat::expect_error(
      compute_association_region_jackknife(
        vec_estimate = base::c(a = 1),
        mat_left_out = base::matrix(1:2, nrow = 1L)
      ),
      "same names"
    )
    testthat::expect_error(
      compute_association_region_jackknife(
        vec_estimate = base::c(a = 1),
        mat_left_out = base::matrix(
          1,
          dimnames = base::list("a", NULL)
        )
      ),
      "two or more regions"
    )
  }
)
