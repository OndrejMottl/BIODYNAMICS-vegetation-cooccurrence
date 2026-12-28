testthat::test_that(
  "fit_association_change_speed() recovers a known speed",
  {
    vec_ages <-
      base::seq(1000, 11000, by = 1000)

    mat_lag_kyr <-
      base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) / 1000

    res <-
      fit_association_change_speed(
        mat_similarity = 0.8 * base::exp(-0.07 * mat_lag_kyr),
        vec_ages = vec_ages
      )

    testthat::expect_named(res, "speed")
    testthat::expect_equal(res[["speed"]], 0.07, tolerance = 1e-6)

    # No change gives a speed of 0.
    testthat::expect_equal(
      fit_association_change_speed(
        mat_similarity = 0 * mat_lag_kyr + 0.8,
        vec_ages = vec_ages
      )[["speed"]],
      0,
      tolerance = 1e-6
    )
  }
)

testthat::test_that(
  "fit_association_change_speed() separates two periods",
  {
    vec_ages <-
      base::seq(1000, 11000, by = 1000)

    # Path length with 0.02 per kyr up to 6 ka and 0.1 before.
    vec_path <-
      base::pmin(vec_ages, 6000) /
      1000 *
      0.02 +
      base::pmax(vec_ages - 6000, 0) / 1000 * 0.1

    res <-
      fit_association_change_speed(
        mat_similarity = 0.9 *
          base::exp(-base::abs(base::outer(vec_path, vec_path, FUN = "-"))),
        vec_ages = vec_ages,
        age_boundary = 6000
      )

    testthat::expect_equal(
      res,
      base::c(speed_younger = 0.02, speed_older = 0.1),
      tolerance = 1e-6
    )
  }
)

testthat::test_that(
  "fit_association_change_speed() ignores lags below the minimum",
  {
    vec_ages <-
      base::seq(1000, 8000, by = 1000)

    mat_lag_kyr <-
      base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) / 1000

    mat_similarity <-
      0.8 * base::exp(-0.05 * mat_lag_kyr)

    mat_similarity[mat_lag_kyr < 2] <- 0.1

    testthat::expect_equal(
      fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages
      )[["speed"]],
      0.05,
      tolerance = 1e-6
    )
    testthat::expect_gt(
      base::abs(
        fit_association_change_speed(
          mat_similarity = mat_similarity,
          vec_ages = vec_ages,
          min_lag = 0
        )[["speed"]] -
          0.05
      ),
      0.01
    )
  }
)

testthat::test_that(
  "fit_association_change_speed() removes slice quality",
  {
    vec_ages <-
      base::seq(1000, 8000, by = 1000)

    # Older slices are of lower quality, which looks like change.
    vec_quality <-
      base::seq(0.95, 0.5, length.out = 8L)

    mat_similarity <-
      base::outer(vec_quality, vec_quality) *
      base::exp(
        -0.03 * base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) / 1000
      )

    testthat::expect_equal(
      fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages,
        flag_slice_quality = TRUE
      )[["speed"]],
      0.03,
      tolerance = 1e-6
    )
  }
)

testthat::test_that(
  "fit_association_change_speed() handles negative similarities",
  {
    vec_ages <-
      base::seq(1000, 8000, by = 1000)

    mat_similarity <-
      0.8 *
      base::exp(
        -0.5 * base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) / 1000
      )

    mat_similarity[1L, 8L] <- -0.05
    mat_similarity[8L, 1L] <- -0.05

    testthat::expect_true(
      base::is.finite(
        fit_association_change_speed(
          mat_similarity = mat_similarity,
          vec_ages = vec_ages
        )[["speed"]]
      )
    )
  }
)

testthat::test_that(
  "fit_association_change_speed() validates its inputs",
  {
    mat_similarity <-
      base::matrix(0.5, nrow = 5L, ncol = 5L)

    testthat::expect_error(
      fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = 5:1
      ),
      "increasing ages"
    )
    testthat::expect_error(
      fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = 1:5 * 1000,
        age_boundary = 9000
      ),
      "age_boundary"
    )
    testthat::expect_error(
      fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = 1:5 * 1000,
        min_lag = -1
      ),
      "min_lag"
    )
    testthat::expect_error(
      fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = 1:5 * 1000,
        min_lag = 4000
      ),
      "too few"
    )
  }
)
