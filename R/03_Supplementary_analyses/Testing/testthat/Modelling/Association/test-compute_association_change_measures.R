testthat::test_that(
  "compute_association_change_measures() returns all measures",
  {
    vec_ages <-
      base::seq(1000, 11000, by = 1000)

    mat_similarity <-
      0.8 *
      base::exp(
        -0.05 * base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) / 1000
      )

    res <-
      compute_association_change_measures(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages,
        lag_retained = 5000,
        min_lag = 2000,
        age_boundary = 6000
      )

    testthat::expect_equal(
      res,
      base::c(
        similarity_retained = base::exp(-0.25),
        speed = 0.05,
        speed_younger = 0.05,
        speed_older = 0.05,
        speed_older_minus_younger = 0,
        speed_slice_quality = 0.05,
        agreement_same_slice = 0.8
      ),
      tolerance = 1e-6
    )
  }
)

testthat::test_that(
  "compute_association_change_measures() needs an existing lag",
  {
    testthat::expect_error(
      compute_association_change_measures(
        mat_similarity = base::matrix(0.5, nrow = 5L, ncol = 5L),
        vec_ages = 1:5 * 1000,
        lag_retained = 2500,
        min_lag = 1000,
        age_boundary = 3000
      ),
      "lag_retained"
    )
  }
)
