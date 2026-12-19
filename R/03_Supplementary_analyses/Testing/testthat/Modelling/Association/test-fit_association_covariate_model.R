testthat::test_that(
  "fit_association_covariate_model() recovers known coefficients",
  {
    data_pairs <-
      tidyr::expand_grid(
        separation = base::c(500, 1000, 2000, 4000, 8000),
        n_sites_min = base::c(20L, 60L, 300L),
        n_shared_taxa = base::c(15L, 30L, 45L)
      ) |>
      dplyr::mutate(
        similarity = 1 - 0.1 * base::log(.data[["separation"]]) +
          0.05 * base::log(.data[["n_sites_min"]]) -
          0.2 * base::log(.data[["n_shared_taxa"]])
      )

    res <-
      fit_association_covariate_model(data_pairs = data_pairs)

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(
        "term",
        "estimate",
        "std_error",
        "p_value",
        "lwr_95",
        "upr_95",
        "term_status",
        "r_squared",
        "n_pairs"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, term),
      base::c(
        "(Intercept)",
        "log(separation)",
        "log(n_sites_min)",
        "log(n_shared_taxa)"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, estimate),
      base::c(1, -0.1, 0.05, -0.2),
      tolerance = 1e-8
    )
    testthat::expect_equal(
      base::unique(dplyr::pull(res, r_squared)),
      1,
      tolerance = 1e-8
    )
    testthat::expect_equal(base::unique(dplyr::pull(res, n_pairs)), 45L)
  }
)

testthat::test_that(
  "fit_association_covariate_model() adds turnover and extra terms",
  {
    data_pairs <-
      build_association_decay_fixture() |>
      dplyr::mutate(
        n_sites_min = 20L + .data[["age_1"]] %/% 100,
        n_shared_taxa = 15L + .data[["age_2"]] %/% 1000,
        turnover_share = .data[["age_1"]] / 40000,
        covariance_penalty_class = dplyr::if_else(
          .data[["age_2"]] > 12000,
          "mixed",
          "both_unpenalised"
        ),
        flag_low_coverage_in_pair = FALSE
      )

    res <-
      fit_association_covariate_model(
        data_pairs = data_pairs,
        flag_turnover_share = TRUE,
        vec_extra_terms = base::c(
          "covariance_penalty_class",
          "flag_low_coverage_in_pair"
        )
      )

    testthat::expect_equal(
      dplyr::pull(res, term),
      base::c(
        "(Intercept)",
        "log(separation)",
        "log(n_sites_min)",
        "log(n_shared_taxa)",
        "turnover_share",
        "covariance_penalty_classmixed",
        "flag_low_coverage_in_pair"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, term_status),
      base::c(base::rep("estimated", 6L), "constant_in_data")
    )
    testthat::expect_true(
      base::is.na(
        res |>
          dplyr::filter(.data[["term"]] == "flag_low_coverage_in_pair") |>
          dplyr::pull(estimate)
      )
    )
  }
)

testthat::test_that(
  "fit_association_covariate_model() applies the minimum separation",
  {
    data_pairs <-
      build_association_decay_fixture() |>
      dplyr::mutate(
        n_sites_min = 20L + .data[["age_1"]] %/% 100,
        n_shared_taxa = 15L + .data[["age_2"]] %/% 1000
      )

    res <-
      fit_association_covariate_model(
        data_pairs = data_pairs,
        min_separation = 2000
      )

    n_expected <-
      base::sum(dplyr::pull(data_pairs, separation) >= 2000)

    testthat::expect_equal(base::unique(dplyr::pull(res, n_pairs)), n_expected)
    testthat::expect_true(
      base::all(dplyr::pull(res, lwr_95) < dplyr::pull(res, upr_95))
    )
  }
)

testthat::test_that(
  "fit_association_covariate_model() validates its inputs",
  {
    data_pairs <-
      build_association_decay_fixture() |>
      dplyr::mutate(
        n_sites_min = 20L,
        n_shared_taxa = 15L
      )

    testthat::expect_error(
      fit_association_covariate_model(
        data_pairs = dplyr::select(data_pairs, -"n_sites_min")
      ),
      "n_sites_min"
    )

    testthat::expect_error(
      fit_association_covariate_model(
        data_pairs = data_pairs,
        flag_turnover_share = TRUE
      ),
      "turnover_share"
    )

    testthat::expect_error(
      fit_association_covariate_model(
        data_pairs = dplyr::mutate(data_pairs, separation = 0)
      ),
      "positive"
    )
  }
)
