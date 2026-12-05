testthat::test_that(
  "validate_sjsdm_cv_published_budgets() accepts matching spatial budgets",
  {
    path_root <-
      base::tempfile("published_")
    path_report <-
      base::file.path(path_root, "report")
    path_evidence <-
      base::file.path(path_root, "evidence")
    path_model_tuning <-
      base::file.path(path_root, "tuning")
    base::dir.create(path_report, recursive = TRUE)
    base::dir.create(path_model_tuning, recursive = TRUE)
    readr::write_csv(
      tibble::tibble(
        analysis_id = "paleo_spatial",
        tier_id = base::c(
          "regional", "regional", "regional", "regional", "regional",
          "local"
        ),
        continent_id = base::c(
          "europe", "europe", "america", "europe", "europe", "europe"
        ),
        resolution_id = base::c(
          "genus", "genus", "genus", "family", "functional_type", "genus"
        ),
        scale_id = base::c(
          "eu_r001", "eu_r002", "am_r001", "eu_r001", "eu_r001",
          "eu_r001_l001"
        )
      ),
      base::file.path(path_report, "calibration_unit_inventory.csv"),
      na = "NA"
    )
    readr::write_csv(
      tibble::tibble(
        analysis_id = "paleo_spatial",
        tier_id = "regional",
        continent_id = "europe",
        resolution_id = base::c("genus", "family", "functional_type"),
        scale_id = base::c("eu_r002", "eu_r001", "eu_r001"),
        selection_reason = "maximum_complexity"
      ),
      base::file.path(path_report, "calibration_representatives.csv"),
      na = "NA"
    )
    purrr::pwalk(
      tibble::tibble(
        resolution_id = base::c("genus", "family"),
        scale_id = base::c("eu_r002", "eu_r001"),
        budget_order = base::c(2L, 1L)
      ),
      ~ {
        path_result <-
          base::file.path(
            path_evidence, "project_paleo_spatial_regional", ..2, ..1
          )
        base::dir.create(path_result, recursive = TRUE)
        qs2::qs_save(
          base::list(
            calibration_status = "accepted",
            data_accepted_budget = tibble::tibble(
              budget_order = ..3,
              n_iter_initial = 500L * ..3,
              n_iter_max = 2000L * ..3,
              n_sampling = 200L
            )
          ),
          base::file.path(path_result, "calibration_result.qs")
        )
      }
    )
    readr::write_csv(
      tibble::tibble(
        scale_id = base::c("europe", "eu_r001", "eu_r002", "am_r001"),
        n_iter = 600,
        cv_n_iter_initial = base::c(500, 1000, 1000, 1000),
        cv_n_iter_max = base::c(2000, 4000, 4000, 4000),
        cv_n_sampling = 200,
        cv_n_step_size = NA,
        cv_n_early_stopping = NA
      ),
      base::file.path(
        path_model_tuning,
        "model_tuning_paleo_spatial_genus.csv"
      ),
      na = "NA"
    )
    readr::write_csv(
      tibble::tibble(
        scale_id = "eu_r001",
        cv_n_iter_initial = 500,
        cv_n_iter_max = 2000,
        cv_n_sampling = 200,
        cv_n_step_size = NA,
        cv_n_early_stopping = NA
      ),
      base::file.path(
        path_model_tuning,
        "model_tuning_paleo_spatial_family.csv"
      ),
      na = "NA"
    )

    res <-
      testthat::expect_invisible(
        validate_sjsdm_cv_published_budgets(
          profile_id = "project_paleo_spatial_regional",
          resolution_ids = base::c("genus", "family"),
          path_report = path_report,
          path_evidence = path_evidence,
          path_model_tuning = path_model_tuning,
          file_config = base::tempfile(fileext = ".yml")
        )
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_identical(
      base::sort(dplyr::pull(res, scale_id)),
      base::c("am_r001", "eu_r001", "eu_r001", "eu_r002")
    )
    testthat::expect_true(
      base::all(
        dplyr::pull(res, n_iter_initial) ==
          dplyr::pull(res, published_n_iter_initial)
      )
    )

    readr::write_csv(
      tibble::tibble(
        scale_id = base::c("europe", "eu_r001", "eu_r002", "am_r001"),
        n_iter = 600,
        cv_n_iter_initial = base::c(500, 1000, 1000, 500),
        cv_n_iter_max = base::c(2000, 4000, 4000, 2000),
        cv_n_sampling = 200,
        cv_n_step_size = NA,
        cv_n_early_stopping = NA
      ),
      base::file.path(
        path_model_tuning,
        "model_tuning_paleo_spatial_genus.csv"
      ),
      na = "NA"
    )

    testthat::expect_error(
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_paleo_spatial_regional",
        resolution_ids = base::c("genus", "family"),
        path_report = path_report,
        path_evidence = path_evidence,
        path_model_tuning = path_model_tuning,
        file_config = base::tempfile(fileext = ".yml")
      ),
      regexp = "am_r001"
    )
    testthat::expect_invisible(
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_paleo_spatial_regional",
        resolution_ids = "family",
        path_report = path_report,
        path_evidence = path_evidence,
        path_model_tuning = path_model_tuning,
        file_config = base::tempfile(fileext = ".yml")
      )
    )

    readr::write_csv(
      tibble::tibble(
        scale_id = "europe",
        cv_n_iter_initial = 500,
        cv_n_iter_max = 2000,
        cv_n_sampling = 200,
        cv_n_step_size = NA,
        cv_n_early_stopping = NA
      ),
      base::file.path(
        path_model_tuning,
        "model_tuning_paleo_spatial_family.csv"
      ),
      na = "NA"
    )

    testthat::expect_error(
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_paleo_spatial_regional",
        resolution_ids = "family",
        path_report = path_report,
        path_evidence = path_evidence,
        path_model_tuning = path_model_tuning,
        file_config = base::tempfile(fileext = ".yml")
      ),
      regexp = "eu_r001"
    )
    testthat::expect_error(
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_paleo_spatial_regional",
        resolution_ids = "functional_type",
        path_report = path_report,
        path_evidence = path_evidence,
        path_model_tuning = path_model_tuning,
        file_config = base::tempfile(fileext = ".yml")
      ),
      regexp = "evidence"
    )
  }
)

testthat::test_that(
  "validate_sjsdm_cv_published_budgets() checks the temporal fallback",
  {
    path_root <-
      base::tempfile("published_")
    path_report <-
      base::file.path(path_root, "report")
    path_evidence <-
      base::file.path(path_root, "evidence")
    file_config <-
      base::file.path(path_root, "config.yml")
    base::dir.create(path_report, recursive = TRUE)
    readr::write_csv(
      tibble::tibble(
        analysis_id = "paleo_temporal",
        tier_id = "continental",
        continent_id = base::c("europe", "america", "asia"),
        resolution_id = "genus",
        scale_id = base::c("europe", "america", "asia")
      ),
      base::file.path(path_report, "calibration_unit_inventory.csv"),
      na = "NA"
    )
    readr::write_csv(
      tibble::tibble(
        analysis_id = "paleo_temporal",
        tier_id = "continental",
        continent_id = base::c("america", "europe"),
        resolution_id = "genus",
        scale_id = base::c("america", "europe"),
        selection_reason = "paleo_temporal_profile"
      ),
      base::file.path(path_report, "calibration_representatives.csv"),
      na = "NA"
    )
    purrr::pwalk(
      tibble::tibble(
        continent_id = base::c("america", "europe"),
        budget_order = base::c(2L, 1L)
      ),
      ~ {
        path_result <-
          base::file.path(
            path_evidence,
            stringr::str_c("project_paleo_temporal_", ..1),
            ..1,
            "genus"
          )
        base::dir.create(path_result, recursive = TRUE)
        qs2::qs_save(
          base::list(
            calibration_status = "accepted",
            data_accepted_budget = tibble::tibble(
              budget_order = ..2,
              n_iter_initial = 500L * ..2,
              n_iter_max = 2000L * ..2,
              n_sampling = 200L
            )
          ),
          base::file.path(path_result, "calibration_result.qs")
        )
      }
    )
    base::writeLines(
      base::c(
        "default:",
        "  model_fitting:",
        "    n_iter: 1",
        "project_paleo_temporal_asia:",
        "  model_fitting:",
        "    cross_validation:",
        "      fit_budget:",
        "        calibration_status: \"calibrated\"",
        "        n_iter_initial: 1000",
        "        n_iter_max: 4000",
        "        n_sampling: 200",
        "project_paleo_temporal_europe:",
        "  model_fitting:",
        "    cross_validation:",
        "      fit_budget:",
        "        calibration_status: \"calibrated\"",
        "        n_iter_initial: 1000",
        "        n_iter_max: 4000",
        "        n_sampling: 200"
      ),
      file_config
    )

    res <-
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_paleo_temporal_asia",
        resolution_ids = "genus",
        path_report = path_report,
        path_evidence = path_evidence,
        path_model_tuning = base::tempfile("tuning_"),
        file_config = file_config
      )

    testthat::expect_identical(dplyr::pull(res, scale_id), "asia")
    testthat::expect_identical(
      base::as.integer(dplyr::pull(res, n_iter_max)),
      4000L
    )
    testthat::expect_error(
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_paleo_temporal_europe",
        resolution_ids = "genus",
        path_report = path_report,
        path_evidence = path_evidence,
        path_model_tuning = base::tempfile("tuning_"),
        file_config = file_config
      ),
      regexp = "europe"
    )
  }
)

testthat::test_that(
  "validate_sjsdm_cv_published_budgets() validates its inputs",
  {
    testthat::expect_error(
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_cz_paleo",
        resolution_ids = "genus",
        path_report = base::tempfile()
      ),
      regexp = "profile_id"
    )
    testthat::expect_error(
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_paleo_spatial_regional",
        resolution_ids = "species",
        path_report = base::tempfile()
      ),
      regexp = "resolution_ids"
    )
    testthat::expect_error(
      validate_sjsdm_cv_published_budgets(
        profile_id = "project_paleo_spatial_regional",
        resolution_ids = "genus",
        path_report = base::tempfile("absent_")
      ),
      regexp = "01_run_model_calibration"
    )
  }
)
