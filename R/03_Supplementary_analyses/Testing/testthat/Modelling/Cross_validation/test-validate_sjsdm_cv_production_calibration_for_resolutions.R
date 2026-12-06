testthat::test_that(
  "validate_..._for_resolutions() skips unfitted resolutions",
  {
    path_report <-
      base::tempfile("report_")
    base::dir.create(path_report)
    readr::write_csv(
      tibble::tibble(
        analysis_id = base::c(
          "paleo_spatial", "paleo_spatial", "paleo_spatial",
          "paleo_spatial", "modern_spatial"
        ),
        tier_id = base::c(
          "regional", "regional", "regional", "local", "regional"
        ),
        continent_id = "europe",
        resolution_id = base::c(
          "genus", "family", "functional_type", "genus", "genus"
        ),
        scale_id = base::c(
          "eu_r005", "eu_r005", "eu_r005", "eu_r005_l006", "eu_r005"
        ),
        store_path = "store",
        target_suffix = base::c(
          "genus", "family", "functional_type", "genus", "genus"
        ),
        is_temporal = FALSE
      ),
      base::file.path(path_report, "calibration_representatives.csv"),
      na = "NA"
    )
    environment_calls <-
      base::new.env()

    res <-
      validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_paleo_spatial_regional",
        resolution_ids = base::c("genus", "family"),
        path_report = path_report,
        validate_calibration_function = function(
            profile_id,
            data_representatives) {
          base::assign(
            "data_checked",
            data_representatives,
            envir = environment_calls
          )
          base::assign("profile_id", profile_id, envir = environment_calls)
          base::invisible(NULL)
        },
        validate_budgets_function = function(
            profile_id,
            resolution_ids,
            path_report) {
          base::assign(
            "vec_budget_resolutions",
            resolution_ids,
            envir = environment_calls
          )
          base::assign("path_budgets", path_report, envir = environment_calls)
          base::invisible(NULL)
        }
      )
    data_checked <-
      base::get("data_checked", envir = environment_calls)

    testthat::expect_null(res)
    testthat::expect_identical(
      base::get("profile_id", envir = environment_calls),
      "project_paleo_spatial_regional"
    )
    testthat::expect_identical(
      dplyr::pull(data_checked, resolution_id),
      base::c("genus", "family")
    )
    testthat::expect_identical(
      base::unique(dplyr::pull(data_checked, tier_id)),
      "regional"
    )
    testthat::expect_identical(
      base::unique(dplyr::pull(data_checked, analysis_id)),
      "paleo_spatial"
    )
    testthat::expect_identical(
      base::get("vec_budget_resolutions", envir = environment_calls),
      base::c("genus", "family")
    )
    testthat::expect_identical(
      base::get("path_budgets", envir = environment_calls),
      path_report
    )
  }
)

testthat::test_that(
  "validate_..._for_resolutions() defaults follow the fitted scope",
  {
    path_report <-
      base::tempfile("report_")
    base::dir.create(path_report)
    readr::write_csv(
      tibble::tibble(
        analysis_id = base::c(
          "paleo_spatial", "paleo_spatial", "paleo_spatial",
          "modern_spatial", "modern_spatial", "modern_spatial"
        ),
        tier_id = "continental",
        continent_id = "europe",
        resolution_id = base::rep(
          base::c("genus", "family", "functional_type"),
          2L
        ),
        scale_id = "europe",
        store_path = "store",
        target_suffix = base::c(
          "genus", "family", "functional_type",
          "genus", "family", "ft_modern"
        ),
        is_temporal = FALSE
      ),
      base::file.path(path_report, "calibration_representatives.csv"),
      na = "NA"
    )
    environment_calls <-
      base::new.env()

    withr::with_envvar(
      new = base::c(BIODYNAMICS_PALEO_RESOLUTION_IDS = "family,genus"),
      code = validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_paleo_spatial_continental",
        path_report = path_report,
        validate_calibration_function = function(
            profile_id,
            data_representatives) {
          base::assign(
            "vec_paleo",
            dplyr::pull(data_representatives, resolution_id),
            envir = environment_calls
          )
        },
        validate_budgets_function = function(
            profile_id,
            resolution_ids,
            path_report) {
          base::assign(
            "vec_paleo_budgets",
            resolution_ids,
            envir = environment_calls
          )
        }
      )
    )
    withr::with_envvar(
      new = base::c(BIODYNAMICS_PALEO_RESOLUTION_IDS = "genus"),
      code = validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_modern_spatial_continental",
        path_report = path_report,
        validate_calibration_function = function(
            profile_id,
            data_representatives) {
          base::assign(
            "vec_modern",
            dplyr::pull(data_representatives, resolution_id),
            envir = environment_calls
          )
        },
        validate_budgets_function = function(
            profile_id,
            resolution_ids,
            path_report) {
          base::assign(
            "vec_modern_budgets",
            resolution_ids,
            envir = environment_calls
          )
        }
      )
    )

    testthat::expect_identical(
      base::get("vec_paleo", envir = environment_calls),
      base::c("genus", "family")
    )
    testthat::expect_identical(
      base::get("vec_paleo_budgets", envir = environment_calls),
      base::c("genus", "family")
    )
    testthat::expect_identical(
      base::get("vec_modern", envir = environment_calls),
      base::c("genus", "family", "functional_type")
    )
    testthat::expect_identical(
      base::get("vec_modern_budgets", envir = environment_calls),
      base::c("genus", "family", "functional_type")
    )
  }
)

testthat::test_that(
  "validate_..._for_resolutions() checks temporal Asia through America",
  {
    path_report <-
      base::tempfile("report_")
    base::dir.create(path_report)
    readr::write_csv(
      tibble::tibble(
        analysis_id = "paleo_temporal",
        tier_id = "continental",
        continent_id = base::c("america", "europe"),
        resolution_id = "genus",
        scale_id = base::c("america", "europe"),
        store_path = base::c("store_america", "store_europe"),
        target_suffix = base::c("timeslice_2500", "timeslice_2000"),
        is_temporal = TRUE
      ),
      base::file.path(path_report, "calibration_representatives.csv"),
      na = "NA"
    )
    readr::write_csv(
      tibble::tibble(
        analysis_id = base::c(
          "paleo_temporal", "paleo_temporal", "paleo_temporal",
          "paleo_spatial"
        ),
        tier_id = "continental",
        continent_id = base::c("europe", "america", "asia", "asia"),
        resolution_id = "genus",
        scale_id = base::c("europe", "america", "asia", "asia"),
        cv_budget_source_scale_id = base::c(
          "europe", "america", "america", "europe"
        )
      ),
      base::file.path(path_report, "assigned_production_budgets.csv"),
      na = "NA"
    )
    environment_calls <-
      base::new.env()

    validate_sjsdm_cv_production_calibration_for_resolutions(
      profile_id = "project_paleo_temporal_asia",
      path_report = path_report,
      validate_calibration_function = function(
          profile_id,
          data_representatives) {
        base::assign(
          "vec_asia",
          dplyr::pull(data_representatives, scale_id),
          envir = environment_calls
        )
      },
      validate_budgets_function = function(
          profile_id,
          resolution_ids,
          path_report) {
        base::assign(
          "vec_asia_budgets",
          resolution_ids,
          envir = environment_calls
        )
      }
    )
    validate_sjsdm_cv_production_calibration_for_resolutions(
      profile_id = "project_paleo_temporal_europe",
      path_report = path_report,
      validate_calibration_function = function(
          profile_id,
          data_representatives) {
        base::assign(
          "vec_europe",
          dplyr::pull(data_representatives, scale_id),
          envir = environment_calls
        )
      },
      validate_budgets_function = function(
          profile_id,
          resolution_ids,
          path_report) {
        NULL
      }
    )

    testthat::expect_identical(
      base::get("vec_asia", envir = environment_calls),
      "america"
    )
    testthat::expect_identical(
      base::get("vec_asia_budgets", envir = environment_calls),
      "genus"
    )
    testthat::expect_identical(
      base::get("vec_europe", envir = environment_calls),
      "europe"
    )
  }
)

testthat::test_that(
  "validate_..._for_resolutions() stops without representatives",
  {
    path_report <-
      base::tempfile("report_")
    base::dir.create(path_report)
    readr::write_csv(
      tibble::tibble(
        analysis_id = "paleo_spatial",
        tier_id = "regional",
        continent_id = "europe",
        resolution_id = "functional_type",
        scale_id = "eu_r005",
        store_path = "store",
        target_suffix = "functional_type",
        is_temporal = FALSE
      ),
      base::file.path(path_report, "calibration_representatives.csv"),
      na = "NA"
    )

    testthat::expect_error(
      validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_paleo_spatial_regional",
        resolution_ids = base::c("genus", "family"),
        path_report = path_report,
        validate_calibration_function = function(...) NULL,
        validate_budgets_function = function(...) NULL
      ),
      regexp = "No calibration representative"
    )
  }
)

testthat::test_that(
  "validate_..._for_resolutions() stops when a check fails",
  {
    path_report <-
      base::tempfile("report_")
    base::dir.create(path_report)
    readr::write_csv(
      tibble::tibble(
        analysis_id = "modern_spatial",
        tier_id = "local",
        continent_id = "europe",
        resolution_id = "genus",
        scale_id = "eu_r001_l001",
        store_path = "store",
        target_suffix = "genus",
        is_temporal = FALSE
      ),
      base::file.path(path_report, "calibration_representatives.csv"),
      na = "NA"
    )

    testthat::expect_error(
      validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_modern_spatial_local",
        resolution_ids = "genus",
        path_report = path_report,
        validate_calibration_function = function(...) NULL,
        validate_budgets_function = function(...) {
          cli::cli_abort("Published budget differs.")
        }
      ),
      regexp = "Published budget differs"
    )
    testthat::expect_error(
      validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_modern_spatial_local",
        resolution_ids = "genus",
        path_report = path_report,
        validate_calibration_function = function(...) {
          cli::cli_abort("Production fitting is blocked.")
        },
        validate_budgets_function = function(...) NULL
      ),
      regexp = "Production fitting is blocked"
    )
  }
)

testthat::test_that(
  "validate_..._for_resolutions() validates its inputs",
  {
    testthat::expect_error(
      validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_cz_paleo",
        path_report = base::tempfile()
      ),
      regexp = "profile_id"
    )
    testthat::expect_error(
      validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_paleo_spatial_local",
        resolution_ids = "species",
        path_report = base::tempfile()
      ),
      regexp = "resolution_ids"
    )
    testthat::expect_error(
      validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_paleo_temporal_asia",
        resolution_ids = "family",
        path_report = base::tempfile()
      ),
      regexp = "resolution_ids"
    )
    testthat::expect_error(
      validate_sjsdm_cv_production_calibration_for_resolutions(
        profile_id = "project_paleo_spatial_local",
        resolution_ids = "genus",
        path_report = base::tempfile("absent_")
      ),
      regexp = "01_run_model_calibration"
    )
  }
)
