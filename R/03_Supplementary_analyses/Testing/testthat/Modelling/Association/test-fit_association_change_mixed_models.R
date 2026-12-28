testthat::test_that(
  "fit_association_change_mixed_models() recovers a known speed",
  {
    vec_ages <-
      base::seq(1000, 11000, by = 1000)

    vec_slice_effect <-
      withr::with_seed(
        seed = 900723L,
        code = stats::rnorm(11L, sd = 0.05)
      )

    mat_noise <-
      withr::with_seed(
        seed = 900724L,
        code = base::matrix(stats::rnorm(121L, sd = 0.01), nrow = 11L)
      )

    mat_similarity <-
      base::exp(
        -0.2 +
          base::outer(vec_slice_effect, vec_slice_effect, FUN = "+") -
          0.05 * base::abs(base::outer(vec_ages, vec_ages, "-")) / 1000
      ) +
      (mat_noise + base::t(mat_noise)) / 2

    res <-
      fit_association_change_mixed_models(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages
      )

    testthat::expect_identical(
      dplyr::pull(res, "model_id"),
      base::c("curve", "slice_effects", "slice_effects_time")
    )

    # The curve is the model of the main analysis.
    testthat::expect_equal(
      dplyr::pull(res, "estimate")[[1L]],
      fit_association_change_speed(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages
      )[["speed"]],
      tolerance = 1e-6
    )
    testthat::expect_equal(dplyr::pull(res, "df")[[1L]], 45 - 2)

    data_slice_effects <-
      dplyr::filter(res, .data[["model_id"]] == "slice_effects")

    testthat::expect_true(dplyr::pull(data_slice_effects, "flag_usable"))
    testthat::expect_equal(
      dplyr::pull(data_slice_effects, "estimate"),
      0.05,
      tolerance = 0.1
    )
    testthat::expect_equal(
      dplyr::pull(data_slice_effects, "upr_95") -
        dplyr::pull(data_slice_effects, "estimate"),
      stats::qnorm(0.975) *
        dplyr::pull(data_slice_effects, "standard_error")
    )

    # The slice effects explain most of the scatter around the curve.
    testthat::expect_lt(
      dplyr::pull(data_slice_effects, "standard_error"),
      dplyr::pull(res, "standard_error")[[1L]]
    )
  }
)

testthat::test_that(
  "fit_association_change_mixed_models() uses pairs from the shortest lag",
  {
    vec_ages <-
      base::seq(1000, 9000, by = 1000)

    mat_noise <-
      withr::with_seed(
        seed = 900725L,
        code = base::matrix(stats::rnorm(81L, sd = 0.02), nrow = 9L)
      )

    mat_similarity <-
      0.8 *
      base::exp(
        -0.05 * base::abs(base::outer(vec_ages, vec_ages, "-")) / 1000
      ) +
      (mat_noise + base::t(mat_noise)) / 2

    mat_similarity_neighbours_changed <-
      mat_similarity

    mat_similarity_neighbours_changed[
      base::abs(base::outer(vec_ages, vec_ages, "-")) == 1000
    ] <- 0.1

    res <-
      fit_association_change_mixed_models(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages,
        min_lag = 2000
      )

    testthat::expect_identical(base::nrow(res), 3L)
    testthat::expect_equal(
      res,
      fit_association_change_mixed_models(
        mat_similarity = mat_similarity_neighbours_changed,
        vec_ages = vec_ages,
        min_lag = 2000
      )
    )
  }
)

testthat::test_that(
  "fit_association_change_mixed_models() validates its inputs",
  {
    testthat::expect_error(
      fit_association_change_mixed_models(
        mat_similarity = base::diag(3L),
        vec_ages = base::c(1000, 2000)
      ),
      "square matrix"
    )
    testthat::expect_error(
      fit_association_change_mixed_models(
        mat_similarity = base::diag(3L),
        vec_ages = base::c(1000, 2000, 3000),
        min_lag = -1
      ),
      "min_lag"
    )
    testthat::expect_error(
      fit_association_change_mixed_models(
        mat_similarity = base::diag(3L),
        vec_ages = base::c(1000, 2000, 3000)
      ),
      "too few"
    )
  }
)
