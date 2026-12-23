testthat::test_that(
  "fit_association_ridge_cv_model() runs the selected folds as the ridge",
  {
    list_store <-
      base::list(
        data_sjsdm_tuning_work_items_timeslice_14000 =
          build_association_ridge_cv_work_items_fixture(),
        list_sjsdm_prepared_tuning_folds_timeslice_14000 =
          base::list(prepared = TRUE),
        formula_jsdm_environment_timeslice_14000 = "formula",
        config_sjsdm_cv_fitting = base::list(
          cross_validation = base::list(fit_device = "gpu")
        )
      )

    list_fit_calls <-
      base::list()

    vec_targets_read <-
      base::character()

    data_design_row <-
      tibble::tibble(
        source_model_id = "paleo_temporal__europe__genus__timeslice_14000",
        store_path = "Data/targets/paleo_temporal_europe/pipeline",
        target_suffix = "timeslice_14000",
        cv_config_target_name = "config_sjsdm_cv_fitting",
        candidate_id_production = "candidate_008",
        candidate_role = "ridge",
        candidate_id_run = "candidate_ridge",
        alpha_cov_override = 1
      )

    res <-
      fit_association_ridge_cv_model(
        data_design_row = data_design_row,
        read_target_fn = function(
          name,
          store
        ) {
          vec_targets_read <<-
            base::c(vec_targets_read, name)
          purrr::chuck(list_store, name)
        },
        run_work_item_fn = function(
          data_work_item,
          list_prepared_folds,
          fit_function,
          predict_function,
          score_function,
          epsilon
        ) {
          fit_function(
            data_train_input = "train",
            candidate = "candidate",
            seed = dplyr::pull(data_work_item, "tuning_seed")
          )
          base::list(
            data_tuning = dplyr::select(
              data_work_item,
              "repeat_id",
              "fold_id",
              "candidate_id",
              "alpha_cov"
            ) |>
              dplyr::mutate(
                negative_log_likelihood_per_response = 0.25,
                fit_status = "ok"
              )
          )
        },
        fit_candidate_fn = function(...) {
          list_fit_calls <<-
            base::c(list_fit_calls, base::list(base::list(...)))
          NULL
        }
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 4L)
    testthat::expect_true(
      base::all(dplyr::pull(res, "candidate_id") == "candidate_ridge")
    )
    testthat::expect_true(base::all(dplyr::pull(res, "alpha_cov") == 1))
    testthat::expect_equal(
      base::names(res)[1:3],
      base::c("source_model_id", "candidate_role", "candidate_id_production")
    )
    testthat::expect_true("fit_seconds" %in% base::names(res))

    testthat::expect_length(list_fit_calls, 4L)
    testthat::expect_equal(
      purrr::chuck(list_fit_calls, 1L, "sel_abiotic_formula"),
      "formula"
    )
    testthat::expect_equal(purrr::chuck(list_fit_calls, 1L, "device"), "gpu")
    testthat::expect_equal(purrr::chuck(list_fit_calls, 1L, "seed"), 900723L)
    testthat::expect_equal(
      purrr::chuck(list_fit_calls, 1L, "config_sjsdm_cv_fitting"),
      purrr::chuck(list_store, "config_sjsdm_cv_fitting")
    )
    testthat::expect_setequal(vec_targets_read, base::names(list_store))
  }
)

testthat::test_that(
  "fit_association_ridge_cv_model() uses a given device",
  {
    list_store <-
      base::list(
        data_sjsdm_tuning_work_items_genus =
          build_association_ridge_cv_work_items_fixture(),
        list_sjsdm_prepared_tuning_folds_genus = base::list(),
        formula_jsdm_environment_genus = "formula",
        config_sjsdm_cv_fitting_genus = base::list(
          cross_validation = base::list(fit_device = "gpu")
        )
      )

    vec_devices <-
      base::character()

    res <-
      fit_association_ridge_cv_model(
        data_design_row = tibble::tibble(
          source_model_id = "paleo_spatial__eu_r005_l010__genus",
          store_path = "Data/targets/paleo_spatial_local/eu_r005_l010",
          target_suffix = "genus",
          cv_config_target_name = "config_sjsdm_cv_fitting_genus",
          candidate_id_production = "candidate_008",
          candidate_role = "control",
          candidate_id_run = "candidate_008",
          alpha_cov_override = NA_real_
        ),
        device = "cpu",
        read_target_fn = function(
          name,
          store
        ) {
          purrr::chuck(list_store, name)
        },
        run_work_item_fn = function(
          data_work_item,
          list_prepared_folds,
          fit_function,
          predict_function,
          score_function,
          epsilon
        ) {
          fit_function(
            data_train_input = "train",
            candidate = "candidate",
            seed = 1L
          )
          base::list(
            data_tuning = dplyr::select(
              data_work_item,
              "repeat_id",
              "fold_id",
              "candidate_id",
              "alpha_cov"
            )
          )
        },
        fit_candidate_fn = function(...) {
          vec_devices <<-
            base::c(vec_devices, purrr::chuck(base::list(...), "device"))
          NULL
        }
      )

    testthat::expect_true(base::all(vec_devices == "cpu"))
    testthat::expect_true(base::all(dplyr::pull(res, "alpha_cov") == 0.5))
    testthat::expect_true(
      base::all(dplyr::pull(res, "candidate_role") == "control")
    )
  }
)

testthat::test_that(
  "fit_association_ridge_cv_model() rejects invalid input",
  {
    data_design_row <-
      tibble::tibble(
        source_model_id = "model_a",
        store_path = "store",
        target_suffix = "timeslice_14000",
        cv_config_target_name = "config_sjsdm_cv_fitting",
        candidate_id_production = "candidate_008",
        candidate_role = "ridge",
        candidate_id_run = "candidate_ridge",
        alpha_cov_override = 1
      )

    testthat::expect_error(
      fit_association_ridge_cv_model(
        data_design_row = dplyr::select(data_design_row, -"target_suffix")
      ),
      regexp = "data_design_row"
    )

    testthat::expect_error(
      fit_association_ridge_cv_model(
        data_design_row = dplyr::bind_rows(data_design_row, data_design_row)
      ),
      regexp = "data_design_row"
    )

    testthat::expect_error(
      fit_association_ridge_cv_model(
        data_design_row = data_design_row,
        device = 1
      ),
      regexp = "device"
    )

    testthat::expect_error(
      fit_association_ridge_cv_model(
        data_design_row = data_design_row,
        read_target_fn = "not a function"
      ),
      regexp = "functions"
    )
  }
)
