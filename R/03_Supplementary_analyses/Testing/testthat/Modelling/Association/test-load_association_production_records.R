testthat::test_that(
  "load_association_production_records() reads one record per model",
  {
    list_store <-
      build_association_replicate_store_fixture()

    vec_names_read <-
      base::character()

    data_design <-
      tibble::tibble(
        replicate_id = base::c(
          "temporal_europe_6000__production_seed_900723",
          "temporal_europe_6000__seed_11",
          "temporal_europe_6000__subset_050_21"
        ),
        source_model_id = "temporal_europe_6000",
        replicate_type = base::c("production_seed", "seed", "taxon_subset"),
        seed = base::c(900723L, 11L, 21L),
        subset_fraction = base::c(NA, NA, 0.5),
        subset_seed = base::c(NA, NA, 21L),
        continent_id = "europe",
        age = 6000,
        store_path = "Data/targets/temporal/pipeline_paleo_temporal",
        target_suffix = "timeslice_6000",
        config_target_name = "config_model_fitting",
        selection_target_name =
          "data_sjsdm_regularization_selection_for_fit_timeslice_6000",
        model_target_name = "mod_jsdm_selected_timeslice_6000"
      )

    res <-
      load_association_production_records(
        data_design = data_design,
        read_target_fn = function(name, store) {
          vec_names_read <<- base::c(vec_names_read, name)
          purrr::chuck(list_store, name)
        }
      )

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      "temporal_europe_6000__production"
    )
    testthat::expect_equal(dplyr::pull(res, "replicate_type"), "production")
    testthat::expect_equal(dplyr::pull(res, "seed"), 900723L)
    testthat::expect_true(base::is.na(dplyr::pull(res, "subset_fraction")))
    testthat::expect_equal(dplyr::pull(res, "continent_id"), "europe")
    testthat::expect_equal(
      res[["mat_residual_correlation"]][[1L]],
      compute_sjsdm_residual_correlation(
        mod_sjsdm = list_store[["mod_jsdm_selected_timeslice_6000"]]
      )
    )
    testthat::expect_true(
      "mod_jsdm_selected_timeslice_6000" %in% vec_names_read
    )
  }
)

testthat::test_that(
  "load_association_production_records() rejects a missing model",
  {
    list_store <-
      build_association_replicate_store_fixture()

    list_store[["mod_jsdm_selected_timeslice_6000"]] <- NULL

    testthat::expect_error(
      load_association_production_records(
        data_design = tibble::tibble(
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
        read_target_fn = function(name, store) purrr::chuck(list_store, name)
      )
    )
  }
)
