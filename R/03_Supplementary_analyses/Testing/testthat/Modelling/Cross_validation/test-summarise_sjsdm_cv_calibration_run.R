testthat::test_that(
  "summarise_sjsdm_cv_calibration_run() reports budgets and wall time",
  {
    data_representatives <-
      tibble::tibble(
        analysis_id = base::c(
          "paleo_spatial", "paleo_temporal", "paleo_spatial"
        ),
        resolution_id = base::c("genus", "genus", "family"),
        profile_id = base::c(
          "project_paleo_spatial_regional",
          "project_paleo_temporal_america",
          "project_paleo_spatial_local"
        ),
        scale_id = base::c("eu_r005", "america", "eu_r005_l006"),
        component_id = base::c(
          "02_calibrate_project_paleo_spatial_regional_eu_r005_genus",
          "02_calibrate_project_paleo_temporal_america_america_genus",
          "02_calibrate_project_paleo_spatial_local_eu_r005_l006_family"
        )
      )
    data_component_status <-
      tibble::tibble(
        component_id = base::c(
          "01_build_calibration_inventory",
          "02_calibrate_project_paleo_spatial_regional_eu_r005_genus",
          "02_calibrate_project_paleo_temporal_america_america_genus"
        ),
        component_status = base::c("ok", "ok", "error"),
        started_at = base::c(
          "2026-12-06 08:00:00 UTC",
          "2026-12-06 08:10:00 UTC",
          "2026-12-06 09:40:00 UTC"
        ),
        finished_at = base::c(
          "2026-12-06 08:10:00 UTC",
          "2026-12-06 09:40:00 UTC",
          "2026-12-06 10:10:00 UTC"
        )
      )
    data_archive <-
      tibble::tibble(
        profile_id = data_representatives[["profile_id"]],
        scale_id = data_representatives[["scale_id"]],
        resolution_id = data_representatives[["resolution_id"]],
        evidence_status = base::c(
          "incompatible_inputs", "incompatible_inputs", "missing"
        ),
        path_original = "original",
        path_archive = base::c("archive_a", "archive_b", NA),
        previous_budget_order = base::c(1L, 2L, NA),
        previous_n_iter_initial = base::c(500L, 1000L, NA),
        previous_n_iter_max = base::c(2000L, 4000L, NA),
        previous_n_sampling = base::c(200L, 200L, NA)
      )
    data_new_budgets <-
      tibble::tibble(
        profile_id = "project_paleo_spatial_regional",
        scale_id = "eu_r005",
        resolution_id = "genus",
        budget_order = 2L,
        n_iter_initial = 1000L,
        n_iter_max = 4000L,
        n_sampling = 200L
      )

    res <-
      summarise_sjsdm_cv_calibration_run(
        data_representatives = data_representatives,
        data_component_status = data_component_status,
        data_archive = data_archive,
        data_new_budgets = data_new_budgets
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(
        "group_id", "profile_id", "scale_id", "resolution_id",
        "component_status", "wall_time_hours", "previous_evidence_status",
        "path_archive", "budget_order", "n_iter_initial", "n_iter_max",
        "n_sampling", "previous_budget_order", "previous_n_iter_initial",
        "previous_n_iter_max", "previous_n_sampling", "budget_order_change"
      )
    )
    testthat::expect_equal(base::nrow(res), 3L)
    testthat::expect_identical(
      dplyr::pull(res, group_id),
      base::c(
        "paleo_spatial_genus", "paleo_temporal_genus", "paleo_spatial_family"
      )
    )
    testthat::expect_identical(
      dplyr::pull(res, component_status),
      base::c("ok", "error", "not_run")
    )
    testthat::expect_equal(
      dplyr::pull(res, wall_time_hours),
      base::c(1.5, 0.5, NA),
      tolerance = 1e-8
    )
    testthat::expect_identical(
      dplyr::pull(res, budget_order),
      base::c(2L, NA, NA)
    )
    testthat::expect_identical(
      dplyr::pull(res, budget_order_change),
      base::c(1L, NA, NA)
    )
    testthat::expect_identical(
      dplyr::pull(res, previous_n_iter_max),
      base::c(2000L, 4000L, NA)
    )
    testthat::expect_identical(
      dplyr::pull(res, previous_evidence_status),
      base::c("incompatible_inputs", "incompatible_inputs", "missing")
    )
  }
)

testthat::test_that(
  "summarise_sjsdm_cv_calibration_run() handles zero representatives",
  {
    res <-
      summarise_sjsdm_cv_calibration_run(
        data_representatives = tibble::tibble(
          analysis_id = base::character(),
          resolution_id = base::character(),
          profile_id = base::character(),
          scale_id = base::character(),
          component_id = base::character()
        ),
        data_component_status = tibble::tibble(
          component_id = base::character(),
          component_status = base::character(),
          started_at = base::character(),
          finished_at = base::character()
        ),
        data_archive = tibble::tibble(
          profile_id = base::character(),
          scale_id = base::character(),
          resolution_id = base::character(),
          evidence_status = base::character(),
          path_original = base::character(),
          path_archive = base::character(),
          previous_budget_order = base::integer(),
          previous_n_iter_initial = base::integer(),
          previous_n_iter_max = base::integer(),
          previous_n_sampling = base::integer()
        ),
        data_new_budgets = tibble::tibble(
          profile_id = base::character(),
          scale_id = base::character(),
          resolution_id = base::character(),
          budget_order = base::integer(),
          n_iter_initial = base::integer(),
          n_iter_max = base::integer(),
          n_sampling = base::integer()
        )
      )

    testthat::expect_equal(base::nrow(res), 0L)
    testthat::expect_length(res, 17L)
  }
)

testthat::test_that(
  "summarise_sjsdm_cv_calibration_run() validates its inputs",
  {
    data_representatives <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus",
        profile_id = "project_paleo_spatial_regional",
        scale_id = "eu_r005",
        component_id = "component"
      )

    testthat::expect_error(
      summarise_sjsdm_cv_calibration_run(
        data_representatives = dplyr::select(
          data_representatives,
          -component_id
        ),
        data_component_status = tibble::tibble(),
        data_archive = tibble::tibble(),
        data_new_budgets = tibble::tibble()
      ),
      regexp = "data_representatives"
    )
    testthat::expect_error(
      summarise_sjsdm_cv_calibration_run(
        data_representatives = data_representatives,
        data_component_status = tibble::tibble(component_id = "x"),
        data_archive = tibble::tibble(),
        data_new_budgets = tibble::tibble()
      ),
      regexp = "data_component_status"
    )
  }
)
