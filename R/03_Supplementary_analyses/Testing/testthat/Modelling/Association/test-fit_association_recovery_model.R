testthat::test_that(
  "fit_association_recovery_model() refits with the variant's penalty",
  {
    list_store <-
      build_association_replicate_store_fixture()

    list_fit_arguments <- NULL

    vec_targets_read <-
      base::character()

    data_design_row <-
      tibble::tibble(
        replicate_id = "temporal_europe_6000__ridge__seed_11",
        source_model_id = "temporal_europe_6000",
        replicate_type = "seed",
        seed = 11L,
        subset_fraction = NA_real_,
        subset_seed = NA_integer_,
        store_path = "Data/targets/temporal/pipeline_paleo_temporal",
        target_suffix = "timeslice_6000",
        config_target_name = "config_model_fitting",
        selection_target_name =
          "data_sjsdm_regularization_selection_for_fit_timeslice_6000",
        model_target_name = "mod_jsdm_selected_timeslice_6000",
        regularization_variant = "ridge",
        lambda_cov_override = 0.1,
        alpha_cov_override = 1
      )

    res <-
      fit_association_recovery_model(
        data_design_row = data_design_row,
        device = "cpu",
        read_target_fn = function(
          name,
          store
        ) {
          vec_targets_read <<-
            base::c(vec_targets_read, name)
          purrr::chuck(list_store, name)
        },
        fit_fn = function(...) {
          list_fit_arguments <<-
            base::list(...)
          list_store[["mod_jsdm_selected_timeslice_6000"]]
        }
      )

    testthat::expect_equal(list_fit_arguments[["lambda_cov"]], 0.1)
    testthat::expect_equal(list_fit_arguments[["alpha_cov"]], 1)
    testthat::expect_equal(list_fit_arguments[["seed"]], 11L)
    testthat::expect_equal(list_fit_arguments[["lambda_coef"]], 0.1)
    testthat::expect_equal(list_fit_arguments[["lambda_spatial"]], 0.1)
    testthat::expect_equal(list_fit_arguments[["alpha_coef"]], 0.5)
    testthat::expect_equal(list_fit_arguments[["alpha_spatial"]], 0.5)
    testthat::expect_equal(list_fit_arguments[["iter"]], 50L)
    testthat::expect_equal(list_fit_arguments[["sampling"]], 10L)
    testthat::expect_equal(list_fit_arguments[["device"]], "cpu")
    testthat::expect_identical(
      list_fit_arguments[["data_to_fit"]],
      list_store[["data_model_input_timeslice_6000"]]
    )
    testthat::expect_true(
      "data_sjsdm_regularization_selection_for_fit_timeslice_6000" %in%
        vec_targets_read
    )

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      "temporal_europe_6000__ridge__seed_11"
    )
    testthat::expect_equal(dplyr::pull(res, "regularization_variant"), "ridge")
    testthat::expect_equal(dplyr::pull(res, "lambda_cov"), 0.1)
    testthat::expect_equal(dplyr::pull(res, "alpha_cov"), 1)
    testthat::expect_equal(dplyr::pull(res, "candidate_id"), "recovery_ridge")
    testthat::expect_equal(
      dplyr::pull(res, "regularization_source"),
      "recovery_override"
    )
  }
)

testthat::test_that(
  "fit_association_recovery_model() keeps production settings of a control",
  {
    list_store <-
      build_association_replicate_store_fixture()

    list_fit_arguments <- NULL

    res <-
      fit_association_recovery_model(
        data_design_row = tibble::tibble(
          replicate_id =
            "temporal_europe_6000__production__production_seed_900723",
          source_model_id = "temporal_europe_6000",
          replicate_type = "production_seed",
          seed = 900723L,
          subset_fraction = NA_real_,
          subset_seed = NA_integer_,
          store_path = "Data/targets/temporal/pipeline_paleo_temporal",
          target_suffix = "timeslice_6000",
          config_target_name = "config_model_fitting",
          selection_target_name =
            "data_sjsdm_regularization_selection_for_fit_timeslice_6000",
          model_target_name = "mod_jsdm_selected_timeslice_6000",
          regularization_variant = "production",
          lambda_cov_override = NA_real_,
          alpha_cov_override = NA_real_
        ),
        device = "cpu",
        read_target_fn = function(
          name,
          store
        ) {
          purrr::chuck(list_store, name)
        },
        fit_fn = function(...) {
          list_fit_arguments <<-
            base::list(...)
          list_store[["mod_jsdm_selected_timeslice_6000"]]
        }
      )

    testthat::expect_equal(list_fit_arguments[["lambda_cov"]], 0)
    testthat::expect_equal(list_fit_arguments[["alpha_cov"]], 0.5)
    testthat::expect_equal(list_fit_arguments[["seed"]], 900723L)
    testthat::expect_equal(dplyr::pull(res, "candidate_id"), "candidate_004")
    testthat::expect_equal(
      dplyr::pull(res, "regularization_source"),
      "unit_cv"
    )
    testthat::expect_equal(
      dplyr::pull(res, "regularization_variant"),
      "production"
    )
  }
)

testthat::test_that(
  "fit_association_recovery_model() requires the override columns",
  {
    list_store <-
      build_association_replicate_store_fixture()

    testthat::expect_error(
      fit_association_recovery_model(
        data_design_row = tibble::tibble(
          replicate_id = "temporal_europe_6000__seed_11",
          source_model_id = "temporal_europe_6000",
          replicate_type = "seed",
          seed = 11L,
          subset_fraction = NA_real_,
          subset_seed = NA_integer_,
          store_path = "Data/targets/temporal/pipeline_paleo_temporal",
          target_suffix = "timeslice_6000",
          config_target_name = "config_model_fitting",
          selection_target_name =
            "data_sjsdm_regularization_selection_for_fit_timeslice_6000",
          model_target_name = "mod_jsdm_selected_timeslice_6000"
        ),
        device = "cpu",
        read_target_fn = function(
          name,
          store
        ) {
          purrr::chuck(list_store, name)
        },
        fit_fn = function(...) {
          testthat::fail("The model must not be fitted.")
        }
      ),
      regexp = "regularization_variant"
    )

    testthat::expect_error(
      fit_association_recovery_model(
        data_design_row = tibble::tibble(
          replicate_id = "temporal_europe_6000__ridge__seed_11",
          selection_target_name =
            "data_sjsdm_regularization_selection_for_fit_timeslice_6000",
          regularization_variant = "ridge",
          lambda_cov_override = 0.1,
          alpha_cov_override = 1
        ),
        device = "cpu",
        read_target_fn = "not a function",
        fit_fn = function(...) {
          testthat::fail("The model must not be fitted.")
        }
      ),
      regexp = "read_target_fn"
    )
  }
)

testthat::test_that(
  "fit_association_recovery_model() refuses a model infeasible by design",
  {
    list_store <-
      build_association_replicate_store_fixture(
        selection_status = "full_model_infeasible"
      )

    testthat::expect_error(
      fit_association_recovery_model(
        data_design_row = tibble::tibble(
          replicate_id = "temporal_europe_6000__ridge__seed_11",
          source_model_id = "temporal_europe_6000",
          replicate_type = "seed",
          seed = 11L,
          subset_fraction = NA_real_,
          subset_seed = NA_integer_,
          store_path = "Data/targets/temporal/pipeline_paleo_temporal",
          target_suffix = "timeslice_6000",
          config_target_name = "config_model_fitting",
          selection_target_name =
            "data_sjsdm_regularization_selection_for_fit_timeslice_6000",
          model_target_name = "mod_jsdm_selected_timeslice_6000",
          regularization_variant = "ridge",
          lambda_cov_override = 0.1,
          alpha_cov_override = 1
        ),
        device = "cpu",
        read_target_fn = function(
          name,
          store
        ) {
          purrr::chuck(list_store, name)
        },
        fit_fn = function(...) {
          testthat::fail("The model must not be fitted.")
        }
      ),
      regexp = "infeasible"
    )
  }
)
