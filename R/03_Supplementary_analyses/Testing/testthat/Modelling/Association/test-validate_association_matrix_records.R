testthat::test_that(
  "validate_association_matrix_records() accepts valid records",
  {
    list_fixture <-
      build_association_store_fixture()

    data_records <-
      base::c("genus", "family") |>
      purrr::map(
        .f = ~ load_model_association_record(
          store_path = "store_fixture",
          data_meta = purrr::chuck(list_fixture, "data_meta"),
          model_target_name = stringr::str_c("mod_jsdm_selected_", .x),
          input_target_name = stringr::str_c("data_model_input_", .x),
          sample_ids_target_name = stringr::str_c("data_sample_ids_", .x),
          regularization_target_name = stringr::str_c(
            "data_sjsdm_regularization_selection_for_fit_",
            .x
          ),
          read_target_fn = function(name, store) {
            purrr::pluck(list_fixture, "list_targets", name)
          }
        ) |>
          dplyr::mutate(
            record_id = .x,
            regularization_target_name = stringr::str_c(
              "data_sjsdm_regularization_selection_for_fit_",
              .x
            ),
            .before = 1L
          )
      ) |>
      purrr::list_rbind()

    res <-
      validate_association_matrix_records(data_records = data_records)

    testthat::expect_identical(res, data_records)
    testthat::expect_invisible(
      validate_association_matrix_records(data_records = data_records)
    )
  }
)

testthat::test_that(
  "validate_association_matrix_records() rejects broken fitted records",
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
          purrr::pluck(list_fixture, "list_targets", name)
        }
      ) |>
      dplyr::mutate(
        record_id = "genus",
        regularization_target_name = NA_character_,
        .before = 1L
      )

    mat_correlation <-
      dplyr::pull(data_record, mat_residual_correlation) |>
      purrr::chuck(1L)

    mat_asymmetric <-
      base::replace(
        x = mat_correlation,
        list = base::cbind(1L, 2L),
        values = 0.3
      )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(
          data_record,
          mat_residual_correlation = base::list(mat_asymmetric)
        )
      ),
      regexp = "not exactly symmetric"
    )

    mat_off_diagonal <-
      base::replace(
        x = mat_correlation,
        list = base::cbind(1:3, 1:3),
        values = 0.9
      )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(
          data_record,
          mat_residual_correlation = base::list(mat_off_diagonal)
        )
      ),
      regexp = "diagonal is not 1"
    )

    mat_community_reordered <-
      dplyr::pull(data_record, mat_community) |>
      purrr::chuck(1L)

    mat_community_misaligned <-
      mat_community_reordered[, base::c(2L, 1L, 3L)]

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(
          data_record,
          mat_community = base::list(mat_community_misaligned)
        )
      ),
      regexp = "community taxa differ"
    )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(
          data_record,
          mat_community = base::list(mat_community_reordered[4:1, ])
        )
      ),
      regexp = "community rows differ"
    )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(data_record, n_sites = 4L)
      ),
      regexp = "n_sites differs"
    )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(
          data_record,
          mat_community = base::list(mat_community_reordered * 2L)
        )
      ),
      regexp = "binary matrix"
    )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(
          data_record,
          regularization_target_name =
            "data_sjsdm_regularization_selection_for_fit_genus"
        )
      ),
      regexp = "regularisation is missing"
    )
  }
)

testthat::test_that(
  "validate_association_matrix_records() checks statuses and keys",
  {
    data_unfitted <-
      tibble::tibble(
        record_id = base::c("a", "b"),
        record_status = base::c("not_possible", "outdated_awaiting_rebuild"),
        vec_taxon_names = base::list(NULL, NULL),
        mat_residual_correlation = base::list(NULL, NULL),
        mat_community = base::list(NULL, NULL),
        data_sample_ids = base::list(NULL, NULL),
        data_site_coords = base::list(NULL, NULL),
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        regularization_target_name = NA_character_,
        lambda_cov = NA_real_
      )

    testthat::expect_invisible(
      validate_association_matrix_records(data_records = data_unfitted)
    )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(
          data_unfitted,
          record_status = base::c("not_possible", "skipped")
        )
      ),
      regexp = "unknown statuses"
    )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(data_unfitted, record_id = "a")
      ),
      regexp = "duplicated record IDs"
    )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::mutate(
          data_unfitted,
          mat_community = base::list(base::diag(2L), NULL)
        )
      ),
      regexp = "not fitted holds matrices"
    )

    testthat::expect_error(
      validate_association_matrix_records(
        data_records = dplyr::select(data_unfitted, -"n_taxa")
      ),
      regexp = "`data_records`"
    )
  }
)
