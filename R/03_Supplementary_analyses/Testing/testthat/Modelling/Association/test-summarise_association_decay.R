testthat::test_that(
  "summarise_association_decay() reports parameters with intervals",
  {
    data_pairs <-
      tibble::tibble(
        separation = base::c(1000, 2000, 3000, 14000, 15000, 25000),
        similarity = base::c(0.6, 0.5, 0.4, 0.2, 0.05, NA),
        null_upr_95 = base::c(0.05, 0.1, 0.1, 0.1, 0.1, 0.1),
        flag_exceeds_null = base::c(TRUE, TRUE, TRUE, TRUE, FALSE, NA)
      )

    data_decay_fit <-
      tibble::tibble(
        n_pairs = 4L,
        s0 = 0.7,
        floor = 0.15,
        half_life = 2100,
        flag_converged = TRUE
      )

    data_decay_bootstrap <-
      tibble::tibble(
        draw_index = 1:5,
        n_pairs = 4L,
        s0 = base::c(0.6, 0.65, 0.7, 0.75, NA),
        floor = base::c(0.1, 0.12, 0.15, 0.2, NA),
        half_life = base::c(1800, 2000, 2100, 2500, NA),
        flag_converged = base::c(TRUE, TRUE, TRUE, TRUE, FALSE)
      )

    res <-
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_bootstrap,
        min_separation = 2000,
        vec_long_separation_range = base::c(13500, 20000)
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_named(
      res,
      base::c(
        "n_pairs",
        "n_pairs_fit",
        "s0",
        "s0_lwr_95",
        "s0_upr_95",
        "floor",
        "floor_lwr_95",
        "floor_upr_95",
        "half_life",
        "half_life_lwr_95",
        "half_life_upr_95",
        "n_bootstrap",
        "n_bootstrap_converged",
        "share_bootstrap_converged",
        "min_separation_fit",
        "max_separation_fit",
        "n_half_lives_spanned",
        "flag_intervals_within_bounds",
        "flag_identifiable",
        "null_upr_95_mean",
        "flag_floor_above_null",
        "n_pairs_long",
        "fraction_exceeding_long"
      )
    )
    testthat::expect_equal(dplyr::pull(res, n_pairs), 5L)
    testthat::expect_equal(dplyr::pull(res, n_pairs_fit), 4L)
    testthat::expect_equal(dplyr::pull(res, half_life), 2100)
    testthat::expect_equal(
      dplyr::pull(res, half_life_lwr_95),
      stats::quantile(
        base::c(1800, 2000, 2100, 2500),
        probs = 0.025,
        names = FALSE
      )
    )
    testthat::expect_equal(dplyr::pull(res, n_bootstrap), 5L)
    testthat::expect_equal(dplyr::pull(res, n_bootstrap_converged), 4L)
    testthat::expect_equal(dplyr::pull(res, null_upr_95_mean), 0.1)
    testthat::expect_true(dplyr::pull(res, flag_floor_above_null))
    testthat::expect_equal(dplyr::pull(res, n_pairs_long), 2L)
    testthat::expect_equal(dplyr::pull(res, fraction_exceeding_long), 0.5)
    testthat::expect_equal(dplyr::pull(res, share_bootstrap_converged), 0.8)
    testthat::expect_equal(dplyr::pull(res, min_separation_fit), 2000)
    testthat::expect_equal(dplyr::pull(res, max_separation_fit), 15000)
    testthat::expect_equal(
      dplyr::pull(res, n_half_lives_spanned),
      (15000 - 2000) / 2100
    )
    testthat::expect_true(dplyr::pull(res, flag_intervals_within_bounds))
    testthat::expect_false(dplyr::pull(res, flag_identifiable))

    res_lenient <-
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_bootstrap,
        min_separation = 2000,
        vec_long_separation_range = base::c(13500, 20000),
        min_share_bootstrap_converged = 0.75
      )

    testthat::expect_true(dplyr::pull(res_lenient, flag_identifiable))

    res_short_span <-
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_bootstrap,
        min_separation = 2000,
        vec_long_separation_range = base::c(13500, 20000),
        min_share_bootstrap_converged = 0.75,
        min_half_lives_spanned = 8
      )

    testthat::expect_false(dplyr::pull(res_short_span, flag_identifiable))
  }
)

testthat::test_that(
  "summarise_association_decay() flags intervals outside -1 to 1",
  {
    data_pairs <-
      tibble::tibble(
        separation = base::c(2000, 3000, 4000, 5000),
        similarity = base::c(0.9, 0.6, 0.4, 0.3),
        null_upr_95 = 0.1,
        flag_exceeds_null = TRUE
      )

    data_decay_fit <-
      tibble::tibble(
        n_pairs = 4L,
        s0 = 0.95,
        floor = 0.2,
        half_life = 1500,
        flag_converged = TRUE
      )

    data_decay_bootstrap <-
      tibble::tibble(
        draw_index = 1:4,
        n_pairs = 4L,
        s0 = base::c(0.9, 0.95, 1.05, 1.1),
        floor = base::c(-1.5, 0.1, 0.2, 0.3),
        half_life = base::c(1200, 1400, 1600, 1800),
        flag_converged = TRUE
      )

    res <-
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_bootstrap,
        min_separation = 2000,
        vec_long_separation_range = base::c(13500, 20000)
      )

    testthat::expect_false(dplyr::pull(res, flag_intervals_within_bounds))
    testthat::expect_true(dplyr::pull(res, flag_identifiable))
  }
)

testthat::test_that(
  "summarise_association_decay() handles failed fits and no long pairs",
  {
    data_pairs <-
      tibble::tibble(
        separation = base::c(2000, 3000),
        similarity = base::c(0.5, 0.4),
        null_upr_95 = base::c(0.1, 0.1),
        flag_exceeds_null = base::c(TRUE, TRUE)
      )

    data_decay_fit <-
      tibble::tibble(
        n_pairs = 2L,
        s0 = NA_real_,
        floor = NA_real_,
        half_life = NA_real_,
        flag_converged = FALSE
      )

    data_decay_bootstrap <-
      tibble::tibble(
        draw_index = 1:2,
        n_pairs = 2L,
        s0 = NA_real_,
        floor = NA_real_,
        half_life = NA_real_,
        flag_converged = FALSE
      )

    res <-
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_bootstrap,
        min_separation = 2000,
        vec_long_separation_range = base::c(13500, 20000)
      )

    testthat::expect_true(base::is.na(dplyr::pull(res, half_life_lwr_95)))
    testthat::expect_true(base::is.na(dplyr::pull(res, flag_floor_above_null)))
    testthat::expect_equal(dplyr::pull(res, n_pairs_long), 0L)
    testthat::expect_true(
      base::is.na(dplyr::pull(res, fraction_exceeding_long))
    )
    testthat::expect_equal(dplyr::pull(res, share_bootstrap_converged), 0)
    testthat::expect_false(dplyr::pull(res, flag_identifiable))
  }
)

testthat::test_that(
  "summarise_association_decay() validates its inputs",
  {
    data_pairs <-
      tibble::tibble(
        separation = 2000,
        similarity = 0.5,
        null_upr_95 = 0.1,
        flag_exceeds_null = TRUE
      )

    data_decay_fit <-
      tibble::tibble(
        n_pairs = 1L,
        s0 = NA_real_,
        floor = NA_real_,
        half_life = NA_real_,
        flag_converged = FALSE
      )

    testthat::expect_error(
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = dplyr::bind_rows(data_decay_fit, data_decay_fit),
        data_decay_bootstrap = data_decay_fit,
        min_separation = 2000,
        vec_long_separation_range = base::c(13500, 20000)
      ),
      "one row"
    )

    testthat::expect_error(
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_fit,
        min_separation = 2000,
        vec_long_separation_range = 13500
      ),
      "vec_long_separation_range"
    )

    testthat::expect_error(
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_fit,
        min_separation = 2000,
        vec_long_separation_range = base::c(13500, 20000),
        min_share_bootstrap_converged = 1.5
      ),
      "min_share_bootstrap_converged"
    )

    testthat::expect_error(
      summarise_association_decay(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_fit,
        min_separation = 2000,
        vec_long_separation_range = base::c(13500, 20000),
        min_half_lives_spanned = 0
      ),
      "min_half_lives_spanned"
    )
  }
)
