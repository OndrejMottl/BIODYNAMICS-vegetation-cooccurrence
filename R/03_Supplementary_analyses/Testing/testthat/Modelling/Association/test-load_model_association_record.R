testthat::test_that(
  "load_model_association_record() loads a fitted model record",
  {
    list_fixture <-
      build_association_store_fixture()

    res <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_genus",
        input_target_name = "data_model_input_genus",
        sample_ids_target_name = "data_sample_ids_genus",
        regularization_target_name =
          "data_sjsdm_regularization_selection_for_fit_genus",
        related_target_suffix = "genus",
        read_target_fn = function(name, store) {
          list_targets <-
            purrr::chuck(list_fixture, "list_targets")
          if (
            !name %in% base::names(list_targets)
          ) {
            cli::cli_abort("Unexpected target read: {name}.")
          }
          list_targets[[name]]
        }
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(dplyr::pull(res, record_status), "fitted")
    testthat::expect_true(base::is.na(dplyr::pull(res, status_detail)))

    mat_correlation <-
      dplyr::pull(res, mat_residual_correlation) |>
      purrr::chuck(1L)

    mat_community <-
      dplyr::pull(res, mat_community) |>
      purrr::chuck(1L)

    testthat::expect_true(base::isSymmetric(mat_correlation, tol = 0))
    testthat::expect_equal(
      base::unname(base::diag(mat_correlation)),
      base::rep(1, 3L)
    )
    testthat::expect_equal(
      base::colnames(mat_correlation),
      base::colnames(mat_community)
    )
    testthat::expect_equal(
      dplyr::pull(res, vec_taxon_names) |>
        purrr::chuck(1L),
      base::c("Alnus", "Betula", "Corylus")
    )
    testthat::expect_equal(dplyr::pull(res, n_samples), 4L)
    testthat::expect_equal(dplyr::pull(res, n_sites), 3L)
    testthat::expect_equal(dplyr::pull(res, n_taxa), 3L)
    testthat::expect_equal(dplyr::pull(res, n_latent), 2L)
    testthat::expect_equal(dplyr::pull(res, model_seed), 900723)
    testthat::expect_equal(dplyr::pull(res, candidate_id), "candidate_008")
    testthat::expect_equal(dplyr::pull(res, lambda_cov), 0.1)
    testthat::expect_equal(dplyr::pull(res, alpha_cov), 0.5)
    testthat::expect_equal(
      dplyr::pull(res, regularization_source),
      "unit_cv"
    )
    testthat::expect_equal(
      dplyr::pull(res, model_target_hash),
      "hash_genus_model"
    )
    testthat::expect_s3_class(dplyr::pull(res, model_built_at), "POSIXct")
    testthat::expect_equal(
      dplyr::pull(res, other_error_targets),
      "list_jsdm_evaluation_fitted_genus"
    )

    data_site_coords <-
      dplyr::pull(res, data_site_coords) |>
      purrr::chuck(1L)

    testthat::expect_equal(
      dplyr::pull(data_site_coords, dataset_name),
      base::c("site_a", "site_b", "site_c")
    )
    testthat::expect_equal(
      dplyr::pull(data_site_coords, coord_long),
      base::c(14.1, 14.5, 15.2)
    )
  }
)

testthat::test_that(
  "load_model_association_record() flags a NULL model by design",
  {
    list_fixture <-
      build_association_store_fixture()

    res <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_family",
        input_target_name = "data_model_input_family",
        sample_ids_target_name = "data_sample_ids_family",
        regularization_target_name =
          "data_sjsdm_regularization_selection_for_fit_family",
        related_target_suffix = "family",
        read_target_fn = function(name, store) {
          list_targets <-
            purrr::chuck(list_fixture, "list_targets")
          if (
            !name %in% base::names(list_targets)
          ) {
            cli::cli_abort("Unexpected target read: {name}.")
          }
          list_targets[[name]]
        }
      )

    testthat::expect_equal(
      dplyr::pull(res, record_status),
      "infeasible_by_design"
    )
    testthat::expect_null(
      dplyr::pull(res, mat_residual_correlation) |>
        purrr::chuck(1L)
    )
    testthat::expect_true(base::is.na(dplyr::pull(res, n_taxa)))
    testthat::expect_equal(
      dplyr::pull(res, selection_status),
      "full_model_infeasible"
    )
  }
)

testthat::test_that(
  "load_model_association_record() reports a NULL model without selection",
  {
    list_fixture <-
      build_association_store_fixture()

    res <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_family",
        input_target_name = "data_model_input_family",
        sample_ids_target_name = "data_sample_ids_family",
        regularization_target_name = NA_character_,
        read_target_fn = function(name, store) {
          NULL
        }
      )

    testthat::expect_equal(dplyr::pull(res, record_status), "model_null")
    testthat::expect_equal(
      dplyr::pull(res, regularization_source),
      "not_recorded"
    )
  }
)

testthat::test_that(
  "load_model_association_record() reports an errored model target",
  {
    list_fixture <-
      build_association_store_fixture()

    res <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_functional_type",
        input_target_name = "data_model_input_functional_type",
        sample_ids_target_name = "data_sample_ids_functional_type",
        regularization_target_name =
          "data_sjsdm_regularization_selection_for_fit_functional_type",
        read_target_fn = function(name, store) {
          cli::cli_abort("No target should be read.")
        }
      )

    testthat::expect_equal(
      dplyr::pull(res, record_status),
      "model_target_error"
    )
    testthat::expect_equal(
      dplyr::pull(res, status_detail),
      "data_to_fit must be a list"
    )
  }
)

testthat::test_that(
  "load_model_association_record() gives explicit missing statuses",
  {
    list_fixture <-
      build_association_store_fixture()

    res_missing_target <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_timeslice_500",
        input_target_name = "data_model_input_timeslice_500",
        sample_ids_target_name = "data_sample_ids_timeslice_500",
        read_target_fn = function(name, store) {
          cli::cli_abort("No target should be read.")
        }
      )

    res_missing_store <-
      load_model_association_record(
        store_path = "missing_store",
        data_meta = NULL,
        model_target_name = "mod_jsdm_selected_genus",
        input_target_name = "data_model_input_genus",
        sample_ids_target_name = "data_sample_ids_genus",
        read_target_fn = function(name, store) {
          cli::cli_abort("No target should be read.")
        }
      )

    testthat::expect_equal(
      dplyr::pull(res_missing_target, record_status),
      "model_target_missing"
    )
    testthat::expect_equal(
      dplyr::pull(res_missing_store, record_status),
      "store_missing"
    )
    testthat::expect_equal(
      base::colnames(res_missing_store),
      base::colnames(res_missing_target)
    )
  }
)

testthat::test_that(
  "load_model_association_record() lists, not uses, other error records",
  {
    list_fixture <-
      build_association_store_fixture()

    # A retired model target of the same suffix that still records an
    #   error, as in stores kept across pipeline versions.
    data_meta_with_retired <-
      purrr::chuck(list_fixture, "data_meta") |>
      dplyr::bind_rows(
        tibble::tibble(
          name = "model_jsdm_selected_genus",
          error = "retired model failed"
        )
      )

    res <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = data_meta_with_retired,
        model_target_name = "mod_jsdm_selected_genus",
        input_target_name = "data_model_input_genus",
        sample_ids_target_name = "data_sample_ids_genus",
        related_target_suffix = "genus",
        read_target_fn = function(name, store) {
          purrr::chuck(list_fixture, "list_targets", name)
        }
      )

    testthat::expect_equal(dplyr::pull(res, record_status), "fitted")
    testthat::expect_equal(
      dplyr::pull(res, other_error_targets),
      "list_jsdm_evaluation_fitted_genus, model_jsdm_selected_genus"
    )
    testthat::expect_false(
      stringr::str_detect(
        dplyr::pull(res, other_error_targets),
        "data_community_taxa_classification_"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, regularization_source),
      "not_recorded"
    )
    testthat::expect_true(base::is.na(dplyr::pull(res, lambda_cov)))
  }
)

testthat::test_that(
  "load_model_association_record() labels an unavailable selection",
  {
    list_fixture <-
      build_association_store_fixture()

    data_meta_selection_errored <-
      purrr::chuck(list_fixture, "data_meta") |>
      dplyr::mutate(
        error = dplyr::if_else(
          condition = name ==
            "data_sjsdm_regularization_selection_for_fit_genus",
          true = "selection failed",
          false = error
        )
      )

    res <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = data_meta_selection_errored,
        model_target_name = "mod_jsdm_selected_genus",
        input_target_name = "data_model_input_genus",
        sample_ids_target_name = "data_sample_ids_genus",
        regularization_target_name =
          "data_sjsdm_regularization_selection_for_fit_genus",
        read_target_fn = function(name, store) {
          purrr::chuck(list_fixture, "list_targets", name)
        }
      )

    res_model_error <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_functional_type",
        input_target_name = "data_model_input_functional_type",
        sample_ids_target_name = "data_sample_ids_functional_type",
        read_target_fn = function(name, store) {
          cli::cli_abort("No target should be read.")
        }
      )

    testthat::expect_equal(dplyr::pull(res, record_status), "fitted")
    testthat::expect_equal(
      dplyr::pull(res, regularization_source),
      "selection_unavailable"
    )
    testthat::expect_true(base::is.na(dplyr::pull(res, lambda_cov)))
    testthat::expect_true(
      base::is.na(dplyr::pull(res_model_error, regularization_source))
    )
  }
)

testthat::test_that(
  "load_model_association_record() aborts on missing model inputs",
  {
    list_fixture <-
      build_association_store_fixture()

    data_meta_without_input <-
      purrr::chuck(list_fixture, "data_meta") |>
      dplyr::filter(name != "data_model_input_genus")

    testthat::expect_error(
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = data_meta_without_input,
        model_target_name = "mod_jsdm_selected_genus",
        input_target_name = "data_model_input_genus",
        sample_ids_target_name = "data_sample_ids_genus",
        read_target_fn = function(name, store) {
          purrr::chuck(list_fixture, "list_targets", name)
        }
      ),
      regexp = "unavailable inputs"
    )
  }
)

testthat::test_that(
  "load_model_association_record() validates its arguments",
  {
    testthat::expect_error(
      load_model_association_record(
        store_path = 1,
        data_meta = NULL,
        model_target_name = "mod",
        input_target_name = "input",
        sample_ids_target_name = "ids"
      ),
      regexp = "`store_path`"
    )

    testthat::expect_error(
      load_model_association_record(
        store_path = "store",
        data_meta = tibble::tibble(name = "mod"),
        model_target_name = "mod",
        input_target_name = "input",
        sample_ids_target_name = "ids"
      ),
      regexp = "`data_meta`"
    )

    testthat::expect_error(
      load_model_association_record(
        store_path = "store",
        data_meta = NULL,
        model_target_name = NA_character_,
        input_target_name = "input",
        sample_ids_target_name = "ids"
      ),
      regexp = "`model_target_name`"
    )

    testthat::expect_error(
      load_model_association_record(
        store_path = "store",
        data_meta = NULL,
        model_target_name = "mod",
        input_target_name = "input",
        sample_ids_target_name = "ids",
        read_target_fn = "tar_read"
      ),
      regexp = "`read_target_fn`"
    )
  }
)
