testthat::test_that(
  "build_association_recovery_record_set() substitutes recovered records",
  {
    list_fixture <-
      build_association_recovery_record_set_fixture()

    res <-
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "ridge"
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      base::c("slice_a", "slice_b")
    )
    testthat::expect_equal(
      dplyr::pull(res, "recovery_status"),
      base::c("production_unpenalised", "recovered")
    )
    testthat::expect_true(
      base::all(
        base::names(list_fixture[["data_production_records"]]) %in%
          base::names(res)
      )
    )

    data_slice_b <-
      dplyr::filter(res, .data[["record_id"]] == "slice_b")

    testthat::expect_equal(dplyr::pull(data_slice_b, "lambda_cov"), 0.1)
    testthat::expect_equal(dplyr::pull(data_slice_b, "alpha_cov"), 1)
    testthat::expect_equal(
      dplyr::pull(data_slice_b, "candidate_id"),
      "recovery_ridge"
    )
    testthat::expect_equal(dplyr::pull(data_slice_b, "age"), 13000)
    testthat::expect_equal(dplyr::pull(data_slice_b, "ceiling_median"), 0.95)
    testthat::expect_equal(
      dplyr::pull(data_slice_b, "mat_residual_correlation")[[1L]][1L, 2L],
      0.4
    )
    testthat::expect_true(
      base::is.na(
        dplyr::pull(
          dplyr::filter(res, .data[["record_id"]] == "slice_a"),
          "ceiling_median"
        )
      )
    )
  }
)

testthat::test_that(
  "build_association_recovery_record_set() keeps each variant apart",
  {
    list_fixture <-
      build_association_recovery_record_set_fixture()

    res <-
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "no_penalty"
      )

    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      base::c("slice_a", "slice_b", "slice_c")
    )
    testthat::expect_equal(
      dplyr::pull(
        dplyr::filter(res, .data[["record_id"]] == "slice_c"),
        "lambda_cov"
      ),
      0
    )
  }
)

testthat::test_that(
  "build_association_recovery_record_set() uses the chosen statistic",
  {
    list_fixture <-
      build_association_recovery_record_set_fixture()

    res <-
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "ridge",
        statistic = "shared"
      )

    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      base::c("slice_a", "slice_b", "slice_c")
    )
  }
)

testthat::test_that(
  "build_association_recovery_record_set() applies the thresholds",
  {
    list_fixture <-
      build_association_recovery_record_set_fixture()

    res_strict <-
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "ridge",
        threshold_sound = 0.99
      )

    testthat::expect_equal(dplyr::pull(res_strict, "record_id"), "slice_a")

    res_lenient <-
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "ridge",
        min_seeds_converged = 5L
      )

    testthat::expect_equal(
      dplyr::pull(res_lenient, "record_id"),
      base::c("slice_a", "slice_b", "slice_d")
    )
  }
)

testthat::test_that(
  "build_association_recovery_record_set() validates its inputs",
  {
    list_fixture <-
      build_association_recovery_record_set_fixture()

    testthat::expect_error(
      build_association_recovery_record_set(
        data_production_records = dplyr::select(
          list_fixture[["data_production_records"]],
          -"lambda_cov"
        ),
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "ridge"
      ),
      regexp = "data_production_records"
    )

    testthat::expect_error(
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = dplyr::select(
          list_fixture[["data_recovery_records"]],
          -"flag_converged"
        ),
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "ridge"
      ),
      regexp = "data_recovery_records"
    )

    testthat::expect_error(
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = dplyr::select(
          list_fixture[["data_ceiling_summary"]],
          -"ceiling_median"
        ),
        regularization_variant = "ridge"
      ),
      regexp = "data_ceiling_summary"
    )

    testthat::expect_error(
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = base::c("ridge", "no_penalty")
      ),
      regexp = "regularization_variant"
    )

    testthat::expect_error(
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "lasso"
      ),
      regexp = "lasso"
    )

    testthat::expect_error(
      build_association_recovery_record_set(
        data_production_records = list_fixture[["data_production_records"]],
        data_recovery_records = list_fixture[["data_recovery_records"]],
        data_ceiling_summary = list_fixture[["data_ceiling_summary"]],
        regularization_variant = "ridge",
        threshold_sound = 1.5
      ),
      regexp = "threshold_sound"
    )
  }
)
