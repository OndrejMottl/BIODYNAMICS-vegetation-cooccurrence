testthat::test_that(
  "build_association_replicate_record() describes one fitted replicate",
  {
    list_store <-
      build_association_replicate_store_fixture()

    data_design_row <-
      tibble::tibble(
        replicate_id = "temporal_europe_6000__seed_11",
        source_model_id = "temporal_europe_6000",
        replicate_type = "seed",
        seed = 11L,
        subset_fraction = NA_real_,
        subset_seed = NA_integer_,
        continent_id = "europe",
        age = 6000
      )

    res <-
      build_association_replicate_record(
        mod_sjsdm = list_store[["mod_jsdm_selected_timeslice_6000"]],
        data_design_row = data_design_row,
        data_selection = list_store[[
          "data_sjsdm_regularization_selection_for_fit_timeslice_6000"
        ]],
        data_sample_ids = list_store[["data_sample_ids_timeslice_6000"]],
        fit_seconds = 2.5
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)

    # The design columns are carried over unchanged
    testthat::expect_equal(
      dplyr::select(res, dplyr::all_of(base::names(data_design_row))),
      data_design_row
    )

    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      "temporal_europe_6000__seed_11"
    )
    testthat::expect_equal(
      res[["mat_residual_correlation"]][[1L]],
      compute_sjsdm_residual_correlation(
        mod_sjsdm = list_store[["mod_jsdm_selected_timeslice_6000"]]
      )
    )
    testthat::expect_equal(
      res[["vec_taxon_names"]][[1L]],
      list_store[["mod_jsdm_selected_timeslice_6000"]][["species"]]
    )
    testthat::expect_equal(dplyr::pull(res, "n_taxa"), 12L)
    testthat::expect_equal(dplyr::pull(res, "n_samples"), 12L)
    testthat::expect_equal(dplyr::pull(res, "n_sites"), 4L)
    testthat::expect_equal(dplyr::pull(res, "lambda_cov"), 0)
    testthat::expect_equal(dplyr::pull(res, "candidate_id"), "candidate_004")
    testthat::expect_equal(dplyr::pull(res, "fit_seconds"), 2.5)
    testthat::expect_true(dplyr::pull(res, "flag_converged"))
    testthat::expect_false(dplyr::pull(res, "flag_early_stopping"))
    testthat::expect_equal(dplyr::pull(res, "separation_replicate"), 0)
    testthat::expect_equal(
      dplyr::pull(res, "model_source"),
      "association_ceiling"
    )
    testthat::expect_true(base::is.na(dplyr::pull(res, "coverage_category")))
  }
)

testthat::test_that(
  "build_association_replicate_record() flags a model that still learns",
  {
    list_store <-
      build_association_replicate_store_fixture()

    mod_unconverged <-
      list_store[["mod_jsdm_selected_timeslice_6000"]]

    mod_unconverged[["history"]] <-
      base::seq(1000, 10, length.out = 100L)

    res <-
      build_association_replicate_record(
        mod_sjsdm = mod_unconverged,
        data_design_row = tibble::tibble(
          replicate_id = "temporal_europe_6000__seed_12",
          source_model_id = "temporal_europe_6000",
          replicate_type = "seed",
          seed = 12L
        ),
        data_selection = list_store[[
          "data_sjsdm_regularization_selection_for_fit_timeslice_6000"
        ]],
        data_sample_ids = list_store[["data_sample_ids_timeslice_6000"]]
      )

    testthat::expect_false(dplyr::pull(res, "flag_converged"))
    testthat::expect_true(base::is.na(dplyr::pull(res, "fit_seconds")))
  }
)

testthat::test_that(
  "build_association_replicate_record() rejects a design of several rows",
  {
    list_store <-
      build_association_replicate_store_fixture()

    testthat::expect_error(
      build_association_replicate_record(
        mod_sjsdm = list_store[["mod_jsdm_selected_timeslice_6000"]],
        data_design_row = tibble::tibble(
          replicate_id = base::c("a", "b"),
          source_model_id = "temporal_europe_6000",
          replicate_type = "seed",
          seed = base::c(11L, 12L)
        ),
        data_selection = list_store[[
          "data_sjsdm_regularization_selection_for_fit_timeslice_6000"
        ]],
        data_sample_ids = list_store[["data_sample_ids_timeslice_6000"]]
      ),
      regexp = "one row"
    )
  }
)
