testthat::test_that(
  "build_association_recovery_design() selects the penalised genus models",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture()

    res <-
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = build_association_recovery_config_fixture()
      )

    testthat::expect_s3_class(res, "tbl_df")

    # 4 models x 2 variants x 3 refits, plus one control refit
    testthat::expect_equal(base::nrow(res), 25L)

    testthat::expect_setequal(
      base::unique(dplyr::pull(res, "source_model_id")),
      base::c(
        "paleo_temporal__europe__genus__timeslice_14000",
        "paleo_temporal__america__genus__timeslice_19500",
        "paleo_spatial__eu_r004__genus",
        "paleo_spatial__eu_r005_l010__genus"
      )
    )

    testthat::expect_true(
      base::all(
        base::c(
          "replicate_id",
          "source_model_id",
          "replicate_type",
          "seed",
          "subset_fraction",
          "subset_seed",
          "model_family",
          "continent_id",
          "tier",
          "unit_id",
          "age",
          "covariance_penalty",
          "model_route",
          "store_path",
          "target_suffix",
          "config_target_name",
          "selection_target_name",
          "model_target_name",
          "stage",
          "regularization_variant",
          "lambda_cov_override",
          "alpha_cov_override"
        ) %in%
          base::names(res)
      )
    )

    testthat::expect_equal(
      base::anyDuplicated(dplyr::pull(res, "replicate_id")),
      0L
    )
    testthat::expect_true(
      base::all(dplyr::pull(res, "covariance_penalty") == "penalised")
    )
    testthat::expect_false(
      base::any(dplyr::pull(res, "replicate_type") == "taxon_subset")
    )
  }
)

testthat::test_that(
  "build_association_recovery_design() crosses variants and seeds",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture()

    res <-
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = build_association_recovery_config_fixture()
      )

    data_ridge_europe <-
      res |>
      dplyr::filter(
        .data[["source_model_id"]] ==
          "paleo_temporal__europe__genus__timeslice_14000",
        .data[["regularization_variant"]] == "ridge"
      )

    testthat::expect_equal(
      dplyr::pull(data_ridge_europe, "replicate_id"),
      base::c(
        stringr::str_c(
          "paleo_temporal__europe__genus__timeslice_14000",
          "__ridge__production_seed_10"
        ),
        "paleo_temporal__europe__genus__timeslice_14000__ridge__seed_11",
        "paleo_temporal__europe__genus__timeslice_14000__ridge__seed_12"
      )
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge_europe, "seed"),
      base::c(10L, 11L, 12L)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge_europe, "lambda_cov_override"),
      base::rep(0.1, 3L)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge_europe, "alpha_cov_override"),
      base::rep(1, 3L)
    )

    data_no_penalty <-
      res |>
      dplyr::filter(.data[["regularization_variant"]] == "no_penalty")

    testthat::expect_equal(base::nrow(data_no_penalty), 12L)
    testthat::expect_true(
      base::all(dplyr::pull(data_no_penalty, "lambda_cov_override") == 0)
    )
    testthat::expect_true(
      base::all(dplyr::pull(data_no_penalty, "alpha_cov_override") == 0.5)
    )
  }
)

testthat::test_that(
  "build_association_recovery_design() names the targets of each route",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture()

    res <-
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = build_association_recovery_config_fixture()
      )

    data_america <-
      res |>
      dplyr::filter(
        .data[["source_model_id"]] ==
          "paleo_temporal__america__genus__timeslice_19500"
      ) |>
      dplyr::select(
        "model_route",
        "selection_target_name",
        "model_target_name",
        "config_target_name",
        "target_suffix",
        "stage"
      ) |>
      dplyr::distinct()

    testthat::expect_equal(base::nrow(data_america), 1L)
    testthat::expect_equal(
      dplyr::pull(data_america, "model_route"),
      "low_coverage"
    )
    testthat::expect_equal(
      dplyr::pull(data_america, "selection_target_name"),
      "data_low_coverage_regularization_selection_timeslice_19500"
    )
    testthat::expect_equal(
      dplyr::pull(data_america, "config_target_name"),
      "config_model_fitting"
    )
    testthat::expect_equal(
      dplyr::pull(data_america, "target_suffix"),
      "timeslice_19500"
    )
    testthat::expect_equal(dplyr::pull(data_america, "stage"), "temporal")

    data_local <-
      res |>
      dplyr::filter(
        .data[["source_model_id"]] == "paleo_spatial__eu_r005_l010__genus"
      ) |>
      dplyr::select(
        "config_target_name",
        "selection_target_name",
        "store_path",
        "stage",
        "age"
      ) |>
      dplyr::distinct()

    testthat::expect_equal(base::nrow(data_local), 1L)
    testthat::expect_equal(
      dplyr::pull(data_local, "config_target_name"),
      "config_model_fitting_genus"
    )
    testthat::expect_equal(
      dplyr::pull(data_local, "selection_target_name"),
      "data_sjsdm_regularization_selection_for_fit_genus"
    )
    testthat::expect_equal(
      dplyr::pull(data_local, "store_path"),
      stringr::str_c(
        "Data/targets/paleo_spatial_local/eu_r005_l010/",
        "pipeline_paleo_spatial_resolution"
      )
    )
    testthat::expect_equal(dplyr::pull(data_local, "stage"), "local")
    testthat::expect_true(base::is.na(dplyr::pull(data_local, "age")))
  }
)

testthat::test_that(
  "build_association_recovery_design() adds a pass-through control",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture()

    res <-
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = build_association_recovery_config_fixture()
      )

    data_control <-
      res |>
      dplyr::filter(.data[["regularization_variant"]] == "production")

    testthat::expect_equal(base::nrow(data_control), 1L)
    testthat::expect_equal(
      dplyr::pull(data_control, "replicate_id"),
      stringr::str_c(
        "paleo_temporal__europe__genus__timeslice_14000",
        "__production__production_seed_10"
      )
    )
    testthat::expect_equal(
      dplyr::pull(data_control, "replicate_type"),
      "production_seed"
    )
    testthat::expect_equal(dplyr::pull(data_control, "seed"), 10L)
    testthat::expect_true(
      base::is.na(dplyr::pull(data_control, "lambda_cov_override"))
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(data_control, "alpha_cov_override"))
    )
  }
)

testthat::test_that(
  "build_association_recovery_design() orders rows by stage",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture()

    res <-
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = build_association_recovery_config_fixture()
      )

    vec_stage_order <-
      base::match(
        dplyr::pull(res, "stage"),
        base::c("temporal", "regional", "local")
      )

    testthat::expect_false(base::is.unsorted(vec_stage_order))
  }
)

testthat::test_that(
  "build_association_recovery_design() keeps only the included stages",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture()

    list_config <-
      build_association_recovery_config_fixture()

    list_config[["stages"]] <- "regional"
    list_config[["control_record_ids"]] <-
      base::character()

    res <-
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = list_config
      )

    testthat::expect_equal(base::nrow(res), 6L)
    testthat::expect_equal(
      base::unique(dplyr::pull(res, "source_model_id")),
      "paleo_spatial__eu_r004__genus"
    )
  }
)

testthat::test_that(
  "build_association_recovery_design() restricts to listed records",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture()

    list_config <-
      build_association_recovery_config_fixture()

    list_config[["selection"]][["record_ids"]] <-
      "paleo_spatial__eu_r005_l010__genus"

    res <-
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = list_config
      )

    testthat::expect_setequal(
      base::unique(dplyr::pull(res, "source_model_id")),
      base::c(
        "paleo_spatial__eu_r005_l010__genus",
        "paleo_temporal__europe__genus__timeslice_14000"
      )
    )
    testthat::expect_equal(base::nrow(res), 7L)
  }
)

testthat::test_that(
  "build_association_recovery_design() validates its inputs",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture()

    list_config <-
      build_association_recovery_config_fixture()

    testthat::expect_error(
      build_association_recovery_design(
        data_source_records = dplyr::select(data_source_records, -"n_taxa"),
        list_config = list_config
      ),
      regexp = "data_source_records"
    )

    testthat::expect_error(
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = list_config[base::c("stages", "selection")]
      ),
      regexp = "list_config"
    )

    list_config_stage <- list_config
    list_config_stage[["stages"]] <- "continental"

    testthat::expect_error(
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = list_config_stage
      ),
      regexp = "stages"
    )

    list_config_variant <- list_config
    list_config_variant[["variants"]][["production"]] <-
      base::list(lambda_cov = 0, alpha_cov = 0.5)

    testthat::expect_error(
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = list_config_variant
      ),
      regexp = "production"
    )

    list_config_alpha <- list_config
    list_config_alpha[["variants"]][["ridge"]][["alpha_cov"]] <- 2

    testthat::expect_error(
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = list_config_alpha
      ),
      regexp = "alpha_cov"
    )

    list_config_control <- list_config
    list_config_control[["control_record_ids"]] <-
      "paleo_spatial__eu_r006_l001__genus"

    testthat::expect_error(
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = list_config_control
      ),
      regexp = "control"
    )

    list_config_empty <- list_config
    list_config_empty[["selection"]][["min_n_taxa"]] <- 100L

    testthat::expect_error(
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = list_config_empty
      ),
      regexp = "No record"
    )
  }
)

testthat::test_that(
  "build_association_recovery_design() aborts on a target mismatch",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture() |>
      dplyr::mutate(
        regularization_target_name = dplyr::if_else(
          condition = .data[["unit_id"]] == "eu_r004",
          true = "data_some_other_selection_genus",
          false = .data[["regularization_target_name"]]
        )
      )

    testthat::expect_error(
      build_association_recovery_design(
        data_source_records = data_source_records,
        list_config = build_association_recovery_config_fixture()
      ),
      regexp = "eu_r004"
    )
  }
)
