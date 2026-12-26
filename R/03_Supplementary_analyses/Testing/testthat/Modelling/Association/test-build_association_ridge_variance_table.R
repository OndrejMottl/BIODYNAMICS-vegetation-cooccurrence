testthat::test_that(
  "build_association_ridge_variance_table() replaces the ridge rows",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_penalty_form <-
      tibble::tibble(
        record_id = base::c("unit_a", "unit_b", "unit_c"),
        penalty_form = base::c("none", "ridge", "production_kept")
      )

    data_variance <-
      tidyr::expand_grid(
        record_id = base::c("unit_a", "unit_b", "unit_c"),
        component = base::c("Abiotic", "Associations", "Spatial")
      ) |>
      dplyr::mutate(
        R2_Nagelkerke_adjusted = 9,
        R2_Nagelkerke_percentage = 9,
        R2_Nagelkerke_predictor_inclusive = 9,
        R2_Nagelkerke_predictor_inclusive_percentage = 9,
        predictive_auc_mean = 0.7,
        fitted_auc_n = 5L,
        candidate_id = "candidate_008",
        final_model_built_at = base::as.POSIXct("2026-12-10", tz = "UTC"),
        variance_partition_built_at = base::as.POSIXct(
          "2026-12-10",
          tz = "UTC"
        )
      )

    res <-
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        vec_columns_not_refitted = base::c(
          "predictive_auc_mean",
          "fitted_auc_n"
        )
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(base::names(data_variance), "penalty_form")
    )
    testthat::expect_equal(
      dplyr::select(res, "record_id", "component"),
      dplyr::select(data_variance, "record_id", "component")
    )

    data_ridge <-
      dplyr::filter(res, .data[["record_id"]] == "unit_b")

    # The refit fractions are 0.2, 0.4 and 0.4 without shared parts, so
    #   both allocations give the same values.
    testthat::expect_equal(
      dplyr::pull(data_ridge, "R2_Nagelkerke_adjusted"),
      base::c(0.2, 0.4, 0.4)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "R2_Nagelkerke_percentage"),
      base::c(20, 40, 40)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "R2_Nagelkerke_predictor_inclusive"),
      base::c(0.2, 0.4, 0.4)
    )
    testthat::expect_equal(
      dplyr::pull(
        data_ridge,
        "R2_Nagelkerke_predictor_inclusive_percentage"
      ),
      base::c(20, 40, 40)
    )
    testthat::expect_true(
      base::all(
        base::is.na(dplyr::pull(data_ridge, "predictive_auc_mean")),
        base::is.na(dplyr::pull(data_ridge, "fitted_auc_n"))
      )
    )
    testthat::expect_equal(
      base::unique(dplyr::pull(data_ridge, "candidate_id")),
      "recovery_ridge"
    )
    testthat::expect_true(
      base::all(
        dplyr::pull(data_ridge, "final_model_built_at") ==
          base::as.POSIXct("2026-12-24 08:00:00", tz = "UTC"),
        dplyr::pull(data_ridge, "variance_partition_built_at") ==
          base::as.POSIXct("2026-12-24 08:00:00", tz = "UTC")
      )
    )

    testthat::expect_identical(
      res |>
        dplyr::filter(.data[["record_id"]] != "unit_b") |>
        dplyr::select(-"penalty_form"),
      dplyr::filter(data_variance, .data[["record_id"]] != "unit_b")
    )
    testthat::expect_equal(
      dplyr::pull(res, "penalty_form"),
      base::rep(base::c("none", "ridge", "production_kept"), each = 3L)
    )
  }
)

testthat::test_that(
  "build_association_ridge_variance_table() works with one value column",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    res <-
      build_association_ridge_variance_table(
        data_variance = tibble::tibble(
          record_id = "unit_b",
          component = base::c("Spatial", "Associations", "Abiotic"),
          R2_Nagelkerke_predictor_inclusive_percentage = 9
        ),
        data_penalty_form = tibble::tibble(
          record_id = "unit_b",
          penalty_form = "ridge"
        ),
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        regularization_variant = "no_penalty"
      )

    testthat::expect_named(
      res,
      base::c(
        "record_id",
        "component",
        "R2_Nagelkerke_predictor_inclusive_percentage",
        "penalty_form"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, "R2_Nagelkerke_predictor_inclusive_percentage"),
      base::c(0.4, 0.8, 0.2) / 1.4 * 100
    )
    testthat::expect_equal(
      base::unique(dplyr::pull(res, "penalty_form")),
      "ridge"
    )
  }
)

testthat::test_that(
  "build_association_ridge_variance_table() keeps a table without ridge",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_variance <-
      tibble::tibble(
        record_id = base::rep(base::c("unit_a", "unit_x"), each = 3L),
        component = base::rep(
          base::c("Abiotic", "Associations", "Spatial"),
          2L
        ),
        R2_Nagelkerke_percentage = base::c(1, 2, 3, 4, 5, 6)
      )

    # A record that is not read (unit_x) has no penalty form.
    res <-
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = tibble::tibble(
          record_id = base::c("unit_a", "unit_x"),
          penalty_form = base::c("none", NA)
        ),
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits")
      )

    testthat::expect_identical(
      dplyr::select(res, -"penalty_form"),
      data_variance
    )
    testthat::expect_equal(
      dplyr::pull(res, "penalty_form"),
      base::rep(base::c("none", NA), each = 3L)
    )
  }
)

testthat::test_that(
  "build_association_ridge_variance_table() stops on missing models",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_variance <-
      tibble::tibble(
        record_id = "unit_g",
        component = base::c("Abiotic", "Associations", "Spatial"),
        R2_Nagelkerke_percentage = base::c(1, 2, 3)
      )

    testthat::expect_error(
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = tibble::tibble(
          record_id = "unit_a",
          penalty_form = "none"
        ),
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits")
      ),
      regexp = "unit_g"
    )

    testthat::expect_error(
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = tibble::tibble(
          record_id = "unit_g",
          penalty_form = "ridge"
        ),
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits")
      ),
      regexp = "unit_g"
    )
  }
)

testthat::test_that(
  "build_association_ridge_variance_table() validates its inputs",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_ridge_refits <-
      purrr::chuck(list_fixture, "data_ridge_refits")

    data_variance <-
      tibble::tibble(
        record_id = "unit_a",
        component = base::c("Abiotic", "Associations", "Spatial"),
        R2_Nagelkerke_percentage = base::c(1, 2, 3)
      )

    data_penalty_form <-
      tibble::tibble(record_id = "unit_a", penalty_form = "none")

    testthat::expect_error(
      build_association_ridge_variance_table(
        data_variance = dplyr::select(
          data_variance,
          -"R2_Nagelkerke_percentage"
        ),
        data_penalty_form = data_penalty_form,
        data_ridge_refits = data_ridge_refits
      ),
      regexp = "data_variance"
    )

    testthat::expect_error(
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = dplyr::select(
          data_penalty_form,
          "record_id"
        ),
        data_ridge_refits = data_ridge_refits
      ),
      regexp = "data_penalty_form"
    )

    testthat::expect_error(
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = "refits"
      ),
      regexp = "data_ridge_refits"
    )

    testthat::expect_error(
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = data_ridge_refits,
        regularization_variant = "lasso"
      ),
      regexp = "lasso"
    )

    testthat::expect_error(
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = data_ridge_refits,
        vec_columns_not_refitted = "predictive_auc_mean"
      ),
      regexp = "predictive_auc_mean"
    )

    testthat::expect_error(
      build_association_ridge_variance_table(
        data_variance = dplyr::bind_rows(data_variance, data_variance),
        data_penalty_form = data_penalty_form,
        data_ridge_refits = data_ridge_refits
      ),
      regexp = "one row per model and component"
    )
  }
)

testthat::test_that(
  "build_association_ridge_variance_table() keeps the age of a time slice",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_variance <-
      tidyr::expand_grid(
        record_id = base::c("unit_a", "unit_b"),
        component = base::c("Abiotic", "Associations", "Spatial")
      ) |>
      dplyr::mutate(
        age = base::rep(base::c(500, 13000), each = 3L),
        R2_Nagelkerke_predictor_inclusive_percentage = 9
      )

    res <-
      build_association_ridge_variance_table(
        data_variance = data_variance,
        data_penalty_form = tibble::tibble(
          record_id = base::c("unit_a", "unit_b"),
          penalty_form = base::c("none", "ridge")
        ),
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits")
      )

    testthat::expect_equal(
      dplyr::pull(res, "age"),
      dplyr::pull(data_variance, "age")
    )
  }
)
