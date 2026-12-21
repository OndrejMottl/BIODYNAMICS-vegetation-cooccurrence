testthat::test_that(
  "fit_association_replicate_model() refits with the production settings",
  {
    list_store <-
      build_association_replicate_store_fixture()

    list_fit_arguments <- NULL

    data_design_row <-
      tibble::tibble(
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
      )

    res <-
      fit_association_replicate_model(
        data_design_row = data_design_row,
        device = "cpu",
        read_target_fn = function(name, store) {
          testthat::expect_equal(
            store,
            "Data/targets/temporal/pipeline_paleo_temporal"
          )
          purrr::chuck(list_store, name)
        },
        fit_fn = function(...) {
          list_fit_arguments <<- base::list(...)
          list_store[["mod_jsdm_selected_timeslice_6000"]]
        }
      )

    # Only the seed differs from the production call
    testthat::expect_equal(list_fit_arguments[["seed"]], 11L)
    testthat::expect_equal(list_fit_arguments[["iter"]], 50L)
    testthat::expect_equal(list_fit_arguments[["sampling"]], 10L)
    testthat::expect_equal(list_fit_arguments[["parallel"]], 2L)
    testthat::expect_equal(list_fit_arguments[["error_family"]], "binomial")
    testthat::expect_equal(list_fit_arguments[["spatial_method"]], "linear")
    testthat::expect_equal(list_fit_arguments[["abiotic_method"]], "linear")
    testthat::expect_equal(list_fit_arguments[["device"]], "cpu")
    testthat::expect_false(list_fit_arguments[["compute_se"]])
    testthat::expect_equal(list_fit_arguments[["lambda_cov"]], 0)
    testthat::expect_equal(list_fit_arguments[["lambda_coef"]], 0.1)
    testthat::expect_equal(list_fit_arguments[["lambda_spatial"]], 0.1)
    testthat::expect_equal(list_fit_arguments[["alpha_cov"]], 0.5)
    testthat::expect_equal(
      list_fit_arguments[["sel_abiotic_formula"]],
      stats::as.formula(~bio1)
    )
    testthat::expect_equal(
      list_fit_arguments[["sel_spatial_formula"]],
      stats::as.formula(~ 0 + .)
    )
    testthat::expect_identical(
      list_fit_arguments[["data_to_fit"]],
      list_store[["data_model_input_timeslice_6000"]]
    )
    testthat::expect_true(
      "n_early_stopping" %in% base::names(list_fit_arguments)
    )
    testthat::expect_true(
      "step_size" %in% base::names(list_fit_arguments)
    )

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      "temporal_europe_6000__seed_11"
    )
    testthat::expect_true(dplyr::pull(res, "fit_seconds") >= 0)
  }
)

testthat::test_that(
  "fit_association_replicate_model() fits a taxon subset",
  {
    list_store <-
      build_association_replicate_store_fixture()

    list_fit_arguments <- NULL

    res <-
      fit_association_replicate_model(
        data_design_row = tibble::tibble(
          replicate_id = "temporal_europe_6000__subset_075_21",
          source_model_id = "temporal_europe_6000",
          replicate_type = "taxon_subset",
          seed = 21L,
          subset_fraction = 0.75,
          subset_seed = 21L,
          store_path = "Data/targets/temporal/pipeline_paleo_temporal",
          target_suffix = "timeslice_6000",
          config_target_name = "config_model_fitting",
          selection_target_name =
            "data_sjsdm_regularization_selection_for_fit_timeslice_6000",
          model_target_name = "mod_jsdm_selected_timeslice_6000"
        ),
        min_n_taxa = 5L,
        device = "cpu",
        read_target_fn = function(name, store) purrr::chuck(list_store, name),
        fit_fn = function(...) {
          list_fit_arguments <<- base::list(...)
          list_store[["mod_jsdm_selected_timeslice_6000"]]
        }
      )

    testthat::expect_equal(
      base::ncol(
        list_fit_arguments[["data_to_fit"]][["data_community_to_fit"]]
      ),
      9L
    )
    testthat::expect_equal(list_fit_arguments[["seed"]], 21L)
    testthat::expect_equal(dplyr::pull(res, "subset_fraction"), 0.75)
  }
)

testthat::test_that(
  "fit_association_replicate_model() refuses a model infeasible by design",
  {
    list_store <-
      build_association_replicate_store_fixture(
        selection_status = "full_model_infeasible"
      )

    testthat::expect_error(
      fit_association_replicate_model(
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
        read_target_fn = function(name, store) purrr::chuck(list_store, name),
        fit_fn = function(...) {
          testthat::fail("The model must not be fitted.")
        }
      ),
      regexp = "infeasible"
    )
  }
)
