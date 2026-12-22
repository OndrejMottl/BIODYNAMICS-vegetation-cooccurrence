testthat::test_that(
  "build_association_ridge_cv_design() selects models with their own CV",
  {
    res <-
      build_association_ridge_cv_design(
        data_source_records =
          build_association_ridge_cv_source_records_fixture(),
        list_config = build_association_ridge_cv_config_fixture()
      )

    testthat::expect_s3_class(res, "tbl_df")

    # Two selected models with a ridge run each, plus one control run
    testthat::expect_equal(base::nrow(res), 3L)

    testthat::expect_setequal(
      base::unique(dplyr::pull(res, "source_model_id")),
      base::c(
        "paleo_temporal__europe__genus__timeslice_14000",
        "paleo_spatial__eu_r005_l010__genus"
      )
    )

    testthat::expect_true(
      base::all(
        base::c(
          "source_model_id",
          "model_family",
          "continent_id",
          "tier",
          "unit_id",
          "age",
          "n_taxa",
          "n_sites",
          "store_path",
          "target_suffix",
          "cv_config_target_name",
          "candidate_id_production",
          "candidate_role",
          "candidate_id_run",
          "alpha_cov_override"
        ) %in%
          base::names(res)
      )
    )
  }
)

testthat::test_that(
  "build_association_ridge_cv_design() sets the run of each role",
  {
    res <-
      build_association_ridge_cv_design(
        data_source_records =
          build_association_ridge_cv_source_records_fixture(),
        list_config = build_association_ridge_cv_config_fixture()
      )

    data_ridge <-
      dplyr::filter(res, .data[["candidate_role"]] == "ridge")

    data_control <-
      dplyr::filter(res, .data[["candidate_role"]] == "control")

    testthat::expect_equal(base::nrow(data_ridge), 2L)
    testthat::expect_true(
      base::all(dplyr::pull(data_ridge, "candidate_id_run") ==
        "candidate_ridge")
    )
    testthat::expect_true(
      base::all(dplyr::pull(data_ridge, "alpha_cov_override") == 1)
    )

    testthat::expect_equal(
      dplyr::pull(data_control, "source_model_id"),
      "paleo_temporal__europe__genus__timeslice_14000"
    )
    testthat::expect_equal(
      dplyr::pull(data_control, "candidate_id_run"),
      "candidate_008"
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(data_control, "alpha_cov_override"))
    )
  }
)

testthat::test_that(
  "build_association_ridge_cv_design() names the CV settings per family",
  {
    res <-
      build_association_ridge_cv_design(
        data_source_records =
          build_association_ridge_cv_source_records_fixture(),
        list_config = build_association_ridge_cv_config_fixture()
      ) |>
      dplyr::filter(.data[["candidate_role"]] == "ridge") |>
      dplyr::arrange(.data[["model_family"]])

    testthat::expect_equal(
      dplyr::pull(res, "cv_config_target_name"),
      base::c("config_sjsdm_cv_fitting_genus", "config_sjsdm_cv_fitting")
    )
    testthat::expect_equal(
      dplyr::pull(res, "target_suffix"),
      base::c("genus", "timeslice_14000")
    )
  }
)

testthat::test_that(
  "build_association_ridge_cv_design() limits the selection to record_ids",
  {
    list_config <-
      build_association_ridge_cv_config_fixture()

    list_config[["selection"]][["record_ids"]] <-
      "paleo_temporal__europe__genus__timeslice_14000"

    res <-
      build_association_ridge_cv_design(
        data_source_records =
          build_association_ridge_cv_source_records_fixture(),
        list_config = list_config
      )

    testthat::expect_equal(
      base::unique(dplyr::pull(res, "source_model_id")),
      "paleo_temporal__europe__genus__timeslice_14000"
    )
    testthat::expect_equal(base::nrow(res), 2L)
  }
)

testthat::test_that(
  "build_association_ridge_cv_design() rejects invalid input",
  {
    data_source_records <-
      build_association_ridge_cv_source_records_fixture()

    list_config <-
      build_association_ridge_cv_config_fixture()

    testthat::expect_error(
      build_association_ridge_cv_design(
        data_source_records = dplyr::select(
          data_source_records,
          -"regularization_source"
        ),
        list_config = list_config
      ),
      regexp = "data_source_records"
    )

    testthat::expect_error(
      build_association_ridge_cv_design(
        data_source_records = data_source_records,
        list_config = list_config[base::c("selection", "ridge_candidate")]
      ),
      regexp = "list_config"
    )

    list_config_alpha <-
      list_config

    list_config_alpha[["ridge_candidate"]][["alpha_cov"]] <-
      2

    testthat::expect_error(
      build_association_ridge_cv_design(
        data_source_records = data_source_records,
        list_config = list_config_alpha
      ),
      regexp = "alpha_cov"
    )

    list_config_control <-
      list_config

    list_config_control[["control_record_ids"]] <-
      "paleo_temporal__america__genus__timeslice_19500"

    testthat::expect_error(
      build_association_ridge_cv_design(
        data_source_records = data_source_records,
        list_config = list_config_control
      ),
      regexp = "control"
    )

    list_config_family <-
      list_config

    list_config_family[["cv_config_target_names"]] <-
      base::list(paleo_temporal = "config_sjsdm_cv_fitting")

    testthat::expect_error(
      build_association_ridge_cv_design(
        data_source_records = data_source_records,
        list_config = list_config_family
      ),
      regexp = "configuration target"
    )

    list_config_none <-
      list_config

    list_config_none[["selection"]][["min_n_taxa"]] <-
      100L

    testthat::expect_error(
      build_association_ridge_cv_design(
        data_source_records = data_source_records,
        list_config = list_config_none
      ),
      regexp = "selection rule"
    )
  }
)
