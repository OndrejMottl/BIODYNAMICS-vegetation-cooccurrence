testthat::test_that(
  "calibration has one master and three recovery components",
  {
    path_stage <-
      here::here("R/02_Main_analyses/02_Model_calibration")
    path_components <-
      base::file.path(path_stage, "_components")
    vec_expected_components <-
      base::c(
        "01_build_sjsdm_cv_calibration_inventory.R",
        "02_run_one_sjsdm_cv_fit_budget_calibration.R",
        "03_publish_sjsdm_cv_fit_budgets.R"
      )

    testthat::expect_true(
      base::file.exists(
        base::file.path(path_stage, "01_run_model_calibration.R")
      )
    )
    testthat::expect_true(
      base::all(
        base::file.exists(
          base::file.path(path_components, vec_expected_components)
        )
      )
    )
    testthat::expect_false(
      base::dir.exists(
        here::here("R/02_Main_analyses/00_Model_calibration")
      )
    )
  }
)

testthat::test_that(
  "calibration master enumerates registered representatives",
  {
    text_master <-
      readr::read_file(
        here::here(
          "R/02_Main_analyses/02_Model_calibration/",
          "01_run_model_calibration.R"
        )
      )

    testthat::expect_match(
      text_master,
      "calibration_representatives.csv",
      fixed = TRUE
    )
    testthat::expect_match(
      text_master,
      "continue_on_error = TRUE",
      fixed = TRUE
    )
    testthat::expect_match(
      text_master,
      "03_publish_sjsdm_cv_fit_budgets.R",
      fixed = TRUE
    )
    testthat::expect_match(
      text_master,
      "Check_configuration.R",
      fixed = TRUE
    )
  }
)

testthat::test_that(
  "calibration recovery reconstructs disposable prepared inputs",
  {
    text_component <-
      readr::read_file(
        here::here(
          "R/02_Main_analyses/02_Model_calibration/_components/",
          "02_run_one_sjsdm_cv_fit_budget_calibration.R"
        )
      )

    testthat::expect_match(
      text_component,
      "build_sjsdm_regularization_candidates(",
      fixed = TRUE
    )
    testthat::expect_match(
      text_component,
      "build_jsdm_environment_formula(",
      fixed = TRUE
    )
    testthat::expect_false(
      stringr::str_detect(
        text_component,
        paste0(
          "targets::tar_read_raw\\(\\s*name = stringr::str_c",
          '\\(\\s*"data_sjsdm_regularization_candidates"'
        )
      )
    )
  }
)

testthat::test_that(
  "temporal calibration uses its shared fitting configuration target",
  {
    text_component <-
      readr::read_file(
        here::here(
          "R/02_Main_analyses/02_Model_calibration/_components/",
          "02_run_one_sjsdm_cv_fit_budget_calibration.R"
        )
      )

    testthat::expect_match(
      text_component,
      'target_model_fitting_config <-',
      fixed = TRUE
    )
    testthat::expect_match(
      text_component,
      '} else \\{\\r?\\n\\s+"config_model_fitting"'
    )
    testthat::expect_match(
      text_component,
      "name = target_model_fitting_config",
      fixed = TRUE
    )
  }
)

testthat::test_that(
  "calibration migrates accepted results from stricter contracts",
  {
    text_component <-
      readr::read_file(
        here::here(
          "R/02_Main_analyses/02_Model_calibration/_components/",
          "02_run_one_sjsdm_cv_fit_budget_calibration.R"
        )
      )
    text_publication <-
      readr::read_file(
        here::here(
          "R/02_Main_analyses/02_Model_calibration/_components/",
          "03_publish_sjsdm_cv_fit_budgets.R"
        )
      )
    text_migration <-
      readr::read_file(here::here(
        "R/Functions/Modelling/Cross_validation/",
        "prepare_sjsdm_cv_calibration_result_migration.R"
      ))

    testthat::expect_match(
      text_component,
      "sjsdm_cv_adaptive_calibration_v3",
      fixed = TRUE
    )
    testthat::expect_match(
      text_migration,
      "reused_stricter_v2_result",
      fixed = TRUE
    )
    testthat::expect_match(
      text_migration,
      "reused_stricter_v3_policy_result",
      fixed = TRUE
    )
    testthat::expect_match(
      text_publication,
      "validate_sjsdm_cv_calibration_evidence(",
      fixed = TRUE
    )
    testthat::expect_match(
      text_component, "sjsdm_cv_adaptive_calibration_v4", fixed = TRUE
    )
    testthat::expect_match(text_component,
      "prepare_sjsdm_cv_calibration_result_migration(", fixed = TRUE)
    testthat::expect_match(text_component,
      "sjsdm_cv_adaptive_calibration_v5", fixed = TRUE)
    testthat::expect_match(text_publication,
      "validate_sjsdm_cv_preparation_freshness(", fixed = TRUE)
  }
)

testthat::test_that(
  "legacy audit and invalidation are one-time workflows",
  {
    path_migration <-
      here::here(
        "R/03_Supplementary_analyses/One_time/Cross_validation/",
        "Fit_budget_migration"
      )
    testthat::expect_true(
      base::all(
        base::file.exists(
          base::file.path(
            path_migration,
            base::c(
              "audit_completed_sjsdm_continental_results.R",
              "build_sjsdm_cv_invalidation_manifest.R"
            )
          )
        )
      )
    )
  }
)
testthat::test_that("Calibration rejects stale shared MEM feasibility", {
  list_source <-
    base::parse(file = here::here(
      "R/02_Main_analyses/02_Model_calibration/_components/",
      "01_build_sjsdm_cv_calibration_inventory.R"
    ))
  expression_inventory <-
    purrr::keep(.x = base::as.list(list_source), .p = ~
      base::is.call(.x) && base::identical(.x[[1L]], base::as.name("<-")) &&
        base::identical(.x[[2L]], base::as.name("data_inventory")))[[1L]]
  environment_inventory <-
    base::new.env(parent = base::globalenv())
  environment_inventory[["data_units"]] <-
    tibble::tibble(target_suffix = "genus", store_path = "cached-store")
  environment_inventory[["load_targets_store_metadata"]] <-
    function(...) tibble::tibble(
      name = "list_spatial_mev_core_basis",
      error = stringr::str_c(
        "No positive spatial MEM eigenvectors are supported. ",
        "Found 0 positive eigenvectors; need at least 1."
      )
    )
  testthat::local_mocked_bindings(
    tar_read_raw = function(...) tibble::tibble(
      n_locations = 5L, n_samples = 100L, n_taxa = 10L,
      cv_strategy = "leave_one_location_out",
      cv_feasibility_status = "feasible", effective_folds = 5L
    ),
    .package = "targets"
  )
  base::eval(expr = expression_inventory, envir = environment_inventory)
  testthat::expect_identical(
    environment_inventory[["data_inventory"]][["preparation_status"]],
    "expected_infeasible"
  )
})

testthat::test_that(
  "calibration scripts resolve and honour the group scope",
  {
    path_stage <-
      here::here("R/02_Main_analyses/02_Model_calibration")
    text_master <-
      readr::read_file(
        base::file.path(path_stage, "01_run_model_calibration.R")
      )
    text_inventory <-
      readr::read_file(
        base::file.path(
          path_stage,
          "_components/01_build_sjsdm_cv_calibration_inventory.R"
        )
      )
    text_publication <-
      readr::read_file(
        base::file.path(
          path_stage,
          "_components/03_publish_sjsdm_cv_fit_budgets.R"
        )
      )

    purrr::walk(
      base::list(text_master, text_inventory, text_publication),
      ~ testthat::expect_match(
        .x,
        "resolve_sjsdm_cv_calibration_group_ids()",
        fixed = TRUE
      )
    )
    purrr::walk(
      base::list(text_master, text_inventory, text_publication),
      ~ testthat::expect_match(
        .x,
        "filter_sjsdm_cv_calibration_groups(",
        fixed = TRUE
      )
    )
    testthat::expect_match(
      text_master,
      "save_sjsdm_cv_calibration_evidence_archive(",
      fixed = TRUE
    )
    testthat::expect_match(
      text_master,
      "summarise_sjsdm_cv_calibration_run(",
      fixed = TRUE
    )
    testthat::expect_match(
      text_inventory,
      "save_sjsdm_cv_calibration_group_rows(",
      fixed = TRUE
    )
    testthat::expect_match(
      text_publication,
      "save_sjsdm_cv_spatial_fit_budgets(",
      fixed = TRUE
    )
    testthat::expect_false(
      stringr::str_detect(
        text_publication,
        "readr::write_csv[(][[:space:]]*data_assigned"
      )
    )
  }
)

testthat::test_that(
  "every fitting component checks its fitted resolutions",
  {
    vec_components <-
      base::list.files(
        here::here("R/02_Main_analyses/03_Model_fitting/_components"),
        pattern = "^0[1-9]_fit_.*[.]R$",
        full.names = TRUE
      )

    testthat::expect_length(vec_components, 9L)
    purrr::walk(
      vec_components,
      ~ testthat::expect_match(
        readr::read_file(.x),
        stringr::str_c(
          "validate_calibration_function =[[:space:]]+",
          "validate_sjsdm_cv_production_calibration_for_resolutions,"
        ),
        info = .x
      )
    )
  }
)

testthat::test_that(
  "the fossil rebuild driver calibrates the three fossil groups",
  {
    text_driver <-
      readr::read_file(
        here::here(
          "R/03_Supplementary_analyses/One_time/Staged_rebuild/",
          "run_fossil_genus_family_rebuild.R"
        )
      )

    testthat::expect_match(
      text_driver,
      "BIODYNAMICS_CALIBRATION_GROUP_IDS",
      fixed = TRUE
    )
    testthat::expect_match(
      text_driver,
      "paleo_spatial_genus,paleo_spatial_family,paleo_temporal_genus",
      fixed = TRUE
    )
    testthat::expect_match(
      text_driver,
      "01_run_model_calibration.R",
      fixed = TRUE
    )
    testthat::expect_match(
      text_driver,
      "build_main_analysis_recovery_commands(",
      fixed = TRUE
    )
  }
)

testthat::test_that(
  "master and publication stop before any work in a dry run",
  {
    path_stage <-
      here::here("R/02_Main_analyses/02_Model_calibration")
    vec_paths <-
      base::file.path(
        path_stage,
        base::c(
          "01_run_model_calibration.R",
          "_components/03_publish_sjsdm_cv_fit_budgets.R"
        )
      )

    purrr::walk(
      vec_paths,
      ~ {
        text_script <- readr::read_file(.x)
        position_flag <-
          stringr::str_locate(
            text_script,
            "Sys[.]getenv[(][[:space:]]*\"BIODYNAMICS_CALIBRATION_DRY_RUN\""
          )[1, "start"]
        position_abort <-
          stringr::str_locate(text_script, "cli::cli_abort[(]")[1, "start"]
        position_scope <-
          stringr::str_locate(
            text_script,
            "<-[[:space:]]+resolve_sjsdm_cv_calibration_group_ids[(][)]"
          )[1, "start"]

        testthat::expect_false(base::is.na(position_flag), info = .x)
        testthat::expect_false(base::is.na(position_abort), info = .x)
        testthat::expect_true(position_flag < position_abort, info = .x)
        testthat::expect_true(position_abort < position_scope, info = .x)
      }
    )
  }
)
