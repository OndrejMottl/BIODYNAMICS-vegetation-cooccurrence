testthat::test_that(
  "diagnose_association_matrix_record() finds no problem in a valid record",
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
        read_target_fn = function(name, store) {
          purrr::chuck(list_fixture, "list_targets", name)
        }
      ) |>
      dplyr::mutate(
        record_id = "genus",
        regularization_target_name =
          "data_sjsdm_regularization_selection_for_fit_genus"
      ) |>
      dplyr::select(
        "record_id",
        "record_status",
        "vec_taxon_names",
        "mat_residual_correlation",
        "mat_community",
        "data_sample_ids",
        "data_site_coords",
        "n_sites",
        "n_samples",
        "n_taxa",
        "regularization_target_name",
        "lambda_cov"
      ) |>
      purrr::pmap(.f = diagnose_association_matrix_record) |>
      purrr::list_rbind()

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::colnames(res), base::c("record_id", "problem"))
    testthat::expect_equal(base::nrow(res), 0L)
  }
)

testthat::test_that(
  "diagnose_association_matrix_record() flags missing coordinates",
  {
    list_fixture <-
      build_association_store_fixture()

    data_record <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_genus",
        input_target_name = "data_model_input_genus",
        sample_ids_target_name = "data_sample_ids_genus",
        read_target_fn = function(name, store) {
          purrr::chuck(list_fixture, "list_targets", name)
        }
      )

    data_site_coords <-
      dplyr::pull(data_record, data_site_coords) |>
      purrr::chuck(1L)

    res <-
      diagnose_association_matrix_record(
        record_id = "genus",
        record_status = "fitted",
        vec_taxon_names = dplyr::pull(data_record, vec_taxon_names) |>
          purrr::chuck(1L),
        mat_residual_correlation = dplyr::pull(
          data_record,
          mat_residual_correlation
        ) |>
          purrr::chuck(1L),
        mat_community = dplyr::pull(data_record, mat_community) |>
          purrr::chuck(1L),
        data_sample_ids = dplyr::pull(data_record, data_sample_ids) |>
          purrr::chuck(1L),
        data_site_coords = dplyr::mutate(
          data_site_coords,
          coord_lat = NA_real_
        ),
        n_sites = 3L,
        n_samples = 4L,
        n_taxa = 3L,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      )

    testthat::expect_equal(
      dplyr::pull(res, problem),
      "site coordinates are missing"
    )
  }
)

testthat::test_that(
  "diagnose_association_matrix_record() flags a missing regularisation",
  {
    list_fixture <-
      build_association_store_fixture()

    data_record <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_genus",
        input_target_name = "data_model_input_genus",
        sample_ids_target_name = "data_sample_ids_genus",
        read_target_fn = function(name, store) {
          purrr::chuck(list_fixture, "list_targets", name)
        }
      )

    res_named <-
      diagnose_association_matrix_record(
        record_id = "genus",
        record_status = "fitted",
        vec_taxon_names = dplyr::pull(data_record, vec_taxon_names) |>
          purrr::chuck(1L),
        mat_residual_correlation = dplyr::pull(
          data_record,
          mat_residual_correlation
        ) |>
          purrr::chuck(1L),
        mat_community = dplyr::pull(data_record, mat_community) |>
          purrr::chuck(1L),
        data_sample_ids = dplyr::pull(data_record, data_sample_ids) |>
          purrr::chuck(1L),
        data_site_coords = dplyr::pull(data_record, data_site_coords) |>
          purrr::chuck(1L),
        n_sites = 3L,
        n_samples = 4L,
        n_taxa = 3L,
        regularization_target_name =
          "data_sjsdm_regularization_selection_for_fit_genus",
        lambda_cov = NA_real_
      )

    testthat::expect_equal(
      dplyr::pull(res_named, problem),
      "regularisation is missing although a selection target is named"
    )
  }
)

testthat::test_that(
  "diagnose_association_matrix_record() reports structure problems only",
  {
    list_fixture <-
      build_association_store_fixture()

    data_record <-
      load_model_association_record(
        store_path = "store_fixture",
        data_meta = purrr::chuck(list_fixture, "data_meta"),
        model_target_name = "mod_jsdm_selected_genus",
        input_target_name = "data_model_input_genus",
        sample_ids_target_name = "data_sample_ids_genus",
        read_target_fn = function(name, store) {
          purrr::chuck(list_fixture, "list_targets", name)
        }
      )

    mat_community <-
      dplyr::pull(data_record, mat_community) |>
      purrr::chuck(1L)

    res <-
      diagnose_association_matrix_record(
        record_id = "genus",
        record_status = "fitted",
        vec_taxon_names = dplyr::pull(data_record, vec_taxon_names) |>
          purrr::chuck(1L),
        mat_residual_correlation = dplyr::pull(
          data_record,
          mat_residual_correlation
        ) |>
          purrr::chuck(1L),
        mat_community = mat_community * 2L,
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = 99L,
        n_samples = 99L,
        n_taxa = 99L,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      )

    testthat::expect_equal(
      dplyr::pull(res, problem),
      base::c(
        "community matrix is not a binary matrix without NA",
        "sample IDs lack dataset_name or age"
      )
    )
  }
)

testthat::test_that(
  "diagnose_association_matrix_record() checks records that are not fitted",
  {
    res_empty <-
      diagnose_association_matrix_record(
        record_id = "a",
        record_status = "not_possible",
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      )

    res_with_matrix <-
      diagnose_association_matrix_record(
        record_id = "b",
        record_status = "model_null",
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = base::diag(2L),
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      )

    testthat::expect_equal(base::nrow(res_empty), 0L)
    testthat::expect_equal(
      dplyr::pull(res_with_matrix, problem),
      "a record that is not fitted holds matrices"
    )
    testthat::expect_equal(dplyr::pull(res_with_matrix, record_id), "b")
  }
)

testthat::test_that(
  "diagnose_association_matrix_record() validates its arguments",
  {
    testthat::expect_error(
      diagnose_association_matrix_record(
        record_id = 1,
        record_status = "fitted",
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      ),
      regexp = "`record_id`"
    )

    testthat::expect_error(
      diagnose_association_matrix_record(
        record_id = "a",
        record_status = NA,
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      ),
      regexp = "`record_status`"
    )

    testthat::expect_error(
      diagnose_association_matrix_record(
        record_id = "a",
        record_status = "fitted",
        vec_taxon_names = 1,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      ),
      regexp = "`vec_taxon_names`"
    )

    testthat::expect_error(
      diagnose_association_matrix_record(
        record_id = "a",
        record_status = "fitted",
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = "samples",
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      ),
      regexp = "`data_sample_ids`"
    )

    testthat::expect_error(
      diagnose_association_matrix_record(
        record_id = "a",
        record_status = "fitted",
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = NULL,
        data_site_coords = base::list(),
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      ),
      regexp = "`data_site_coords`"
    )

    testthat::expect_error(
      diagnose_association_matrix_record(
        record_id = "a",
        record_status = "fitted",
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = "5",
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      ),
      regexp = "`n_taxa`"
    )

    testthat::expect_error(
      diagnose_association_matrix_record(
        record_id = "a",
        record_status = "fitted",
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA,
        lambda_cov = NA_real_
      ),
      regexp = "`regularization_target_name`"
    )

    testthat::expect_error(
      diagnose_association_matrix_record(
        record_id = "a",
        record_status = "fitted",
        vec_taxon_names = NULL,
        mat_residual_correlation = NULL,
        mat_community = NULL,
        data_sample_ids = NULL,
        data_site_coords = NULL,
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = base::c(0, 0.1)
      ),
      regexp = "`lambda_cov`"
    )
  }
)
