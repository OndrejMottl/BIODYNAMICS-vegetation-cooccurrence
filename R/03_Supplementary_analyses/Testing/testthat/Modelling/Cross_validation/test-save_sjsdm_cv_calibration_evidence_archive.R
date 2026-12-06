testthat::test_that(
  "save_sjsdm_cv_calibration_evidence_archive() moves incompatible only",
  {
    path_evidence <-
      base::tempfile("evidence_")
    data_representatives <-
      tibble::tibble(
        analysis_id = base::c(
          "paleo_spatial", "paleo_spatial", "paleo_temporal",
          "paleo_temporal", "paleo_spatial"
        ),
        tier_id = base::c(
          "regional", "regional", "continental", "continental", "local"
        ),
        continent_id = base::c(
          "europe", "europe", "america", "europe", "europe"
        ),
        resolution_id = base::c("genus", "family", "genus", "genus", "genus"),
        scale_id = base::c(
          "eu_r005", "eu_r005", "america", "europe", "eu_r005_l006"
        ),
        store_path = "store",
        target_suffix = base::c(
          "genus", "family", "timeslice_8500", "timeslice_500", "genus"
        ),
        is_temporal = base::c(FALSE, FALSE, TRUE, TRUE, FALSE)
      )
    vec_folders <-
      base::file.path(
        path_evidence,
        base::c(
          "project_paleo_spatial_regional/eu_r005/genus",
          "project_paleo_spatial_regional/eu_r005/family",
          "project_paleo_temporal_america/america/genus",
          "project_paleo_temporal_europe/europe/genus"
        )
      )
    vec_statuses <-
      base::c(
        "incompatible_inputs", "accepted", "incompatible_inputs",
        "compatible_legacy"
      )
    purrr::walk2(
      vec_folders,
      vec_statuses,
      ~ {
        base::dir.create(.x, recursive = TRUE)
        qs2::qs_save(
          base::list(
            calibration_status = "accepted",
            test_status = .y,
            data_accepted_budget = tibble::tibble(
              budget_order = 2L,
              n_iter_initial = 1000L,
              n_iter_max = 4000L,
              n_sampling = 200L
            )
          ),
          base::file.path(.x, "calibration_result.qs")
        )
        base::writeLines(
          "checkpoint",
          base::file.path(.x, "calibration_checkpoint.qs")
        )
      }
    )

    res <-
      save_sjsdm_cv_calibration_evidence_archive(
        data_representatives = data_representatives,
        run_id = "20261206_090000",
        path_evidence = path_evidence,
        read_target_function = function(name, store) base::list(),
        validate_evidence_function = function(list_result, ...) {
          base::list(status = list_result[["test_status"]])
        },
        verbose = FALSE
      )
    path_archive_root <-
      base::file.path(
        path_evidence, "_archive", "20261206_090000_incompatible_inputs"
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(
        "profile_id", "scale_id", "resolution_id", "evidence_status",
        "path_original", "path_archive", "previous_budget_order",
        "previous_n_iter_initial", "previous_n_iter_max",
        "previous_n_sampling"
      )
    )
    testthat::expect_identical(
      dplyr::pull(res, evidence_status),
      base::c(
        "incompatible_inputs", "accepted", "incompatible_inputs",
        "compatible_legacy", "missing"
      )
    )
    testthat::expect_identical(
      dplyr::pull(res, profile_id),
      base::c(
        "project_paleo_spatial_regional", "project_paleo_spatial_regional",
        "project_paleo_temporal_america", "project_paleo_temporal_europe",
        "project_paleo_spatial_local"
      )
    )
    testthat::expect_false(base::dir.exists(vec_folders[[1L]]))
    testthat::expect_false(base::dir.exists(vec_folders[[3L]]))
    testthat::expect_true(base::dir.exists(vec_folders[[2L]]))
    testthat::expect_true(base::dir.exists(vec_folders[[4L]]))
    testthat::expect_true(
      base::all(
        base::file.exists(
          base::file.path(
            path_archive_root,
            "project_paleo_spatial_regional/eu_r005/genus",
            base::c("calibration_result.qs", "calibration_checkpoint.qs")
          )
        )
      )
    )
    testthat::expect_true(
      base::file.exists(
        base::file.path(
          path_archive_root,
          "project_paleo_temporal_america/america/genus",
          "calibration_result.qs"
        )
      )
    )
    testthat::expect_identical(
      base::is.na(dplyr::pull(res, path_archive)),
      base::c(FALSE, TRUE, FALSE, TRUE, TRUE)
    )
    testthat::expect_identical(
      dplyr::pull(res, previous_budget_order),
      base::c(2L, 2L, 2L, 2L, NA)
    )
    testthat::expect_identical(
      dplyr::pull(res, previous_n_iter_max),
      base::c(4000L, 4000L, 4000L, 4000L, NA)
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_evidence_archive() reads current targets",
  {
    path_evidence <-
      base::tempfile("evidence_")
    data_representatives <-
      tibble::tibble(
        analysis_id = base::c("modern_spatial", "paleo_temporal"),
        tier_id = base::c("continental", "continental"),
        continent_id = base::c("europe", "america"),
        resolution_id = base::c("functional_type", "genus"),
        scale_id = base::c("europe", "america"),
        store_path = base::c("store_spatial", "store_temporal"),
        target_suffix = base::c("ft_modern", "timeslice_8500"),
        is_temporal = base::c(FALSE, TRUE)
      )
    vec_folders <-
      base::file.path(
        path_evidence,
        base::c(
          "project_modern_spatial_continental/europe/functional_type",
          "project_paleo_temporal_america/america/genus"
        )
      )
    purrr::walk(
      vec_folders,
      ~ {
        base::dir.create(.x, recursive = TRUE)
        qs2::qs_save(
          base::list(calibration_status = "accepted"),
          base::file.path(.x, "calibration_result.qs")
        )
      }
    )
    environment_calls <-
      base::new.env()
    base::assign("vec_calls", base::character(), envir = environment_calls)

    res <-
      save_sjsdm_cv_calibration_evidence_archive(
        data_representatives = data_representatives,
        run_id = "run",
        path_evidence = path_evidence,
        read_target_function = function(name, store) {
          base::assign(
            "vec_calls",
            base::c(
              base::get("vec_calls", envir = environment_calls),
              stringr::str_c(store, ":", name)
            ),
            envir = environment_calls
          )
          base::list(target_name = name)
        },
        validate_evidence_function = function(
            list_result,
            list_prepared_folds,
            config_model_fitting) {
          base::force(list_prepared_folds)
          base::force(config_model_fitting)
          base::list(status = "accepted")
        },
        verbose = FALSE
      )

    testthat::expect_identical(
      base::get("vec_calls", envir = environment_calls),
      base::c(
        "store_spatial:list_sjsdm_prepared_tuning_folds_ft_modern",
        "store_spatial:config_model_fitting_ft_modern",
        "store_temporal:list_sjsdm_prepared_tuning_folds_timeslice_8500",
        "store_temporal:config_model_fitting"
      )
    )
    testthat::expect_true(
      base::all(base::is.na(dplyr::pull(res, previous_budget_order)))
    )
    testthat::expect_true(base::all(base::dir.exists(vec_folders)))
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_evidence_archive() keeps an occupied target",
  {
    path_evidence <-
      base::tempfile("evidence_")
    path_folder <-
      base::file.path(
        path_evidence, "project_paleo_spatial_continental/europe/genus"
      )
    path_occupied <-
      base::file.path(
        path_evidence, "_archive", "run_incompatible_inputs",
        "project_paleo_spatial_continental/europe/genus"
      )
    base::dir.create(path_folder, recursive = TRUE)
    base::dir.create(path_occupied, recursive = TRUE)
    qs2::qs_save(
      base::list(calibration_status = "accepted"),
      base::file.path(path_folder, "calibration_result.qs")
    )

    testthat::expect_error(
      save_sjsdm_cv_calibration_evidence_archive(
        data_representatives = tibble::tibble(
          analysis_id = "paleo_spatial",
          tier_id = "continental",
          continent_id = "europe",
          resolution_id = "genus",
          scale_id = "europe",
          store_path = "store",
          target_suffix = "genus",
          is_temporal = FALSE
        ),
        run_id = "run",
        path_evidence = path_evidence,
        read_target_function = function(name, store) base::list(),
        validate_evidence_function = function(...) {
          base::list(status = "incompatible_inputs")
        },
        verbose = FALSE
      ),
      regexp = "already exists"
    )
    testthat::expect_true(
      base::file.exists(base::file.path(path_folder, "calibration_result.qs"))
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_evidence_archive() reports moves verbosely",
  {
    path_evidence <-
      base::tempfile("evidence_")
    data_representatives <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        tier_id = "continental",
        continent_id = "europe",
        resolution_id = "genus",
        scale_id = "europe",
        store_path = "store",
        target_suffix = "genus",
        is_temporal = FALSE
      )
    path_folder <-
      base::file.path(
        path_evidence, "project_paleo_spatial_continental/europe/genus"
      )
    base::dir.create(path_folder, recursive = TRUE)
    qs2::qs_save(
      base::list(calibration_status = "accepted"),
      base::file.path(path_folder, "calibration_result.qs")
    )

    testthat::expect_message(
      save_sjsdm_cv_calibration_evidence_archive(
        data_representatives = data_representatives,
        run_id = "run",
        path_evidence = path_evidence,
        read_target_function = function(name, store) base::list(),
        validate_evidence_function = function(...) {
          base::list(status = "incompatible_inputs")
        },
        verbose = TRUE
      ),
      regexp = "Archived"
    )
    testthat::expect_silent(
      save_sjsdm_cv_calibration_evidence_archive(
        data_representatives = data_representatives,
        run_id = "run_two",
        path_evidence = path_evidence,
        read_target_function = function(name, store) base::list(),
        validate_evidence_function = function(...) {
          base::list(status = "incompatible_inputs")
        },
        verbose = FALSE
      )
    )
  }
)

testthat::test_that(
  "save_sjsdm_cv_calibration_evidence_archive() validates its inputs",
  {
    data_representatives <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        tier_id = "continental",
        continent_id = "europe",
        resolution_id = "genus",
        scale_id = "europe",
        store_path = "store",
        target_suffix = "genus",
        is_temporal = FALSE
      )

    testthat::expect_error(
      save_sjsdm_cv_calibration_evidence_archive(
        data_representatives = dplyr::select(
          data_representatives,
          -target_suffix
        ),
        run_id = "run",
        path_evidence = base::tempfile()
      ),
      regexp = "data_representatives"
    )
    testthat::expect_error(
      save_sjsdm_cv_calibration_evidence_archive(
        data_representatives = data_representatives,
        run_id = "",
        path_evidence = base::tempfile()
      ),
      regexp = "run_id"
    )
    testthat::expect_error(
      save_sjsdm_cv_calibration_evidence_archive(
        data_representatives = data_representatives,
        run_id = "run",
        path_evidence = base::tempfile(),
        validate_evidence_function = "not a function"
      ),
      regexp = "function"
    )
  }
)
