testthat::test_that(
  "fit_association_penalised_ridge_model() validates its inputs",
  {
    testthat::expect_error(
      fit_association_penalised_ridge_model(
        data_design_row = tibble::tibble(replicate_id = "a"),
        device = "cpu"
      ),
      regexp = "flag_variance_partition"
    )

    testthat::expect_error(
      fit_association_penalised_ridge_model(
        data_design_row = tibble::tibble(
          replicate_id = base::c("a", "b"),
          flag_variance_partition = TRUE
        ),
        device = "cpu"
      ),
      regexp = "one row"
    )

    testthat::expect_error(
      fit_association_penalised_ridge_model(
        data_design_row = tibble::tibble(
          replicate_id = "a",
          flag_variance_partition = TRUE
        ),
        device = "cpu",
        partition_fn = "compute"
      ),
      regexp = "partition_fn"
    )

    testthat::expect_error(
      fit_association_penalised_ridge_model(
        data_design_row = tibble::tibble(
          replicate_id = "a",
          flag_variance_partition = TRUE
        ),
        device = "cpu",
        fit_fn = "function"
      ),
      regexp = "fit_fn"
    )

    testthat::expect_error(
      fit_association_penalised_ridge_model(
        data_design_row = tibble::tibble(
          replicate_id = "a",
          flag_variance_partition = TRUE
        ),
        device = "cpu",
        read_target_fn = "function"
      ),
      regexp = "read_target_fn"
    )
  }
)

testthat::test_that(
  "fit_association_penalised_ridge_model() partitions the ridge refit",
  {
    list_store <-
      build_association_replicate_store_fixture()

    list_store[["config_model_fitting"]][["n_samples_anova"]] <- 250L

    list_fit_arguments <- NULL

    list_partition_arguments <- NULL

    res <-
      fit_association_penalised_ridge_model(
        data_design_row = tibble::tibble(
          replicate_id =
            "temporal_europe_6000__ridge__production_seed_900723",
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
          regularization_variant = "ridge",
          lambda_cov_override = 0.1,
          alpha_cov_override = 1,
          flag_variance_partition = TRUE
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
        },
        partition_fn = function(
          mod,
          n_samples,
          verbose
        ) {
          list_partition_arguments <<-
            base::list(mod = mod, n_samples = n_samples)
          base::structure(
            base::list(results = base::data.frame(models = "Full")),
            class = "sjSDManova"
          )
        }
      )

    testthat::expect_equal(list_fit_arguments[["lambda_cov"]], 0.1)
    testthat::expect_equal(list_fit_arguments[["alpha_cov"]], 1)
    testthat::expect_equal(list_fit_arguments[["seed"]], 900723L)

    testthat::expect_identical(
      list_partition_arguments[["mod"]],
      list_store[["mod_jsdm_selected_timeslice_6000"]]
    )
    testthat::expect_equal(list_partition_arguments[["n_samples"]], 250L)

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(dplyr::pull(res, "regularization_variant"), "ridge")
    testthat::expect_equal(dplyr::pull(res, "alpha_cov"), 1)

    list_partition <-
      dplyr::pull(res, "list_variance_partition")

    testthat::expect_s3_class(list_partition[[1L]], "sjSDManova")
    testthat::expect_false(base::is.na(dplyr::pull(res, "partition_seconds")))
  }
)

testthat::test_that(
  "fit_association_penalised_ridge_model() skips the partition of a seed",
  {
    list_store <-
      build_association_replicate_store_fixture()

    flag_partition_called <- FALSE

    res <-
      fit_association_penalised_ridge_model(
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
          alpha_cov_override = 1,
          flag_variance_partition = FALSE
        ),
        device = "cpu",
        read_target_fn = function(
          name,
          store
        ) {
          purrr::chuck(list_store, name)
        },
        fit_fn = function(...) {
          list_store[["mod_jsdm_selected_timeslice_6000"]]
        },
        partition_fn = function(
          mod,
          n_samples,
          verbose
        ) {
          flag_partition_called <<- TRUE
          NULL
        }
      )

    testthat::expect_false(flag_partition_called)
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_null(dplyr::pull(res, "list_variance_partition")[[1L]])
    testthat::expect_true(base::is.na(dplyr::pull(res, "partition_seconds")))
    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      "temporal_europe_6000__ridge__seed_11"
    )
  }
)
