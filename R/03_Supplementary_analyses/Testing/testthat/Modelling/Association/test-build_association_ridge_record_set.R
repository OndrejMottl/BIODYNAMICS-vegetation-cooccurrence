testthat::test_that(
  "build_association_ridge_record_set() substitutes the ridge refits",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_records <-
      purrr::chuck(list_fixture, "data_records")

    data_penalty_form <-
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      )

    res <-
      build_association_ridge_record_set(
        data_records = data_records,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        path_ridge_store = "Data/targets/ridge"
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(
        base::names(data_records),
        "penalty_form",
        "penalty_form_reason",
        "model_store_path"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, "record_id"),
      dplyr::pull(data_records, "record_id")
    )

    vec_ridge_ids <-
      base::c("unit_b", "unit_d", "unit_f")

    data_ridge <-
      dplyr::filter(res, .data[["record_id"]] %in% vec_ridge_ids)

    testthat::expect_equal(
      dplyr::pull(data_ridge, "penalty_form"),
      base::rep("ridge", 3L)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "alpha_cov"),
      base::rep(1, 3L)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "lambda_cov"),
      base::rep(0.1, 3L)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "candidate_id"),
      base::rep("recovery_ridge", 3L)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "mat_residual_correlation") |>
        purrr::map_dbl(.f = ~ .x[1L, 2L]),
      base::rep(0.2, 3L)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "model_target_name"),
      stringr::str_c("refit_", vec_ridge_ids, "_ridge")
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "model_target_hash"),
      stringr::str_c("hash_refit_", vec_ridge_ids, "_ridge")
    )
    testthat::expect_true(
      base::all(
        dplyr::pull(data_ridge, "model_built_at") ==
          base::as.POSIXct("2026-12-24 08:00:00", tz = "UTC")
      )
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "model_store_path"),
      base::rep("Data/targets/ridge", 3L)
    )
    # The production store still names the inputs, and the source of the
    #   penalty strength stays.
    testthat::expect_equal(
      dplyr::pull(data_ridge, "store_path"),
      stringr::str_c("Data/targets/", vec_ridge_ids)
    )
    testthat::expect_equal(
      dplyr::pull(data_ridge, "regularization_source"),
      base::c("unit_cv", "unit_cv", "tier_pooled")
    )
  }
)

testthat::test_that(
  "build_association_ridge_record_set() leaves the other records unchanged",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_records <-
      purrr::chuck(list_fixture, "data_records")

    data_penalty_form <-
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      )

    res <-
      build_association_ridge_record_set(
        data_records = data_records,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        path_ridge_store = "Data/targets/ridge"
      )

    vec_other_ids <-
      base::c("unit_a", "unit_c", "unit_e", "unit_g", "unit_h")

    data_other <-
      dplyr::filter(res, .data[["record_id"]] %in% vec_other_ids)

    testthat::expect_identical(
      dplyr::select(
        data_other,
        dplyr::all_of(base::names(data_records))
      ),
      dplyr::filter(data_records, .data[["record_id"]] %in% vec_other_ids)
    )
    testthat::expect_equal(
      dplyr::pull(data_other, "penalty_form"),
      base::c("none", base::rep("production_kept", 3L), NA)
    )
    testthat::expect_equal(
      dplyr::pull(data_other, "model_store_path"),
      base::c(
        stringr::str_c("Data/targets/", utils::head(vec_other_ids, 4L)),
        NA
      )
    )
  }
)

testthat::test_that(
  "build_association_ridge_record_set() stops on a refit that differs",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_records <-
      purrr::chuck(list_fixture, "data_records")

    data_ridge_refits <-
      purrr::chuck(list_fixture, "data_ridge_refits")

    data_penalty_form <-
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = data_ridge_refits,
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      )

    # Reversed taxa, then one changed value in each compared column.
    list_refits_different <-
      base::list(
        dplyr::mutate(
          data_ridge_refits,
          vec_taxon_names = base::list(base::c("taxon_2", "taxon_1"))
        ),
        dplyr::mutate(data_ridge_refits, n_sites = 13L),
        dplyr::mutate(data_ridge_refits, n_samples = 21L),
        dplyr::mutate(data_ridge_refits, n_taxa = 3L),
        dplyr::mutate(data_ridge_refits, seed = 1L),
        dplyr::mutate(data_ridge_refits, lambda_cov = 0.2),
        dplyr::mutate(data_ridge_refits, lambda_coef = 0),
        dplyr::mutate(data_ridge_refits, lambda_spatial = 0)
      )

    list_refits_different |>
      purrr::walk(
        .f = ~ testthat::expect_error(
          build_association_ridge_record_set(
            data_records = data_records,
            data_penalty_form = data_penalty_form,
            data_ridge_refits = .x,
            path_ridge_store = "Data/targets/ridge"
          ),
          regexp = "unit_b"
        )
      )
  }
)

testthat::test_that(
  "build_association_ridge_record_set() needs one refit per ridge record",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_records <-
      purrr::chuck(list_fixture, "data_records")

    data_ridge_refits <-
      purrr::chuck(list_fixture, "data_ridge_refits")

    data_penalty_form <-
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = data_ridge_refits,
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      )

    testthat::expect_error(
      build_association_ridge_record_set(
        data_records = data_records,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = dplyr::filter(
          data_ridge_refits,
          .data[["source_model_id"]] != "unit_d"
        ),
        path_ridge_store = "Data/targets/ridge"
      ),
      regexp = "unit_d"
    )

    testthat::expect_error(
      build_association_ridge_record_set(
        data_records = data_records,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = dplyr::bind_rows(
          data_ridge_refits,
          data_ridge_refits
        ),
        path_ridge_store = "Data/targets/ridge"
      ),
      regexp = "one ridge refit"
    )
  }
)

testthat::test_that(
  "build_association_ridge_record_set() validates its inputs",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_records <-
      purrr::chuck(list_fixture, "data_records")

    data_ridge_refits <-
      purrr::chuck(list_fixture, "data_ridge_refits")

    data_penalty_form <-
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = data_ridge_refits,
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      )

    testthat::expect_error(
      build_association_ridge_record_set(
        data_records = dplyr::select(data_records, -"store_path"),
        data_penalty_form = data_penalty_form,
        data_ridge_refits = data_ridge_refits,
        path_ridge_store = "Data/targets/ridge"
      ),
      regexp = "data_records"
    )

    testthat::expect_error(
      build_association_ridge_record_set(
        data_records = data_records,
        data_penalty_form = dplyr::select(
          data_penalty_form,
          -"penalty_form_reason"
        ),
        data_ridge_refits = data_ridge_refits,
        path_ridge_store = "Data/targets/ridge"
      ),
      regexp = "data_penalty_form"
    )

    # Every fitted record needs a penalty form.
    testthat::expect_error(
      build_association_ridge_record_set(
        data_records = data_records,
        data_penalty_form = dplyr::filter(
          data_penalty_form,
          .data[["record_id"]] != "unit_a"
        ),
        data_ridge_refits = data_ridge_refits,
        path_ridge_store = "Data/targets/ridge"
      ),
      regexp = "unit_a"
    )

    testthat::expect_error(
      build_association_ridge_record_set(
        data_records = data_records,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = dplyr::select(
          data_ridge_refits,
          -"refit_target_name"
        ),
        path_ridge_store = "Data/targets/ridge"
      ),
      regexp = "data_ridge_refits"
    )

    testthat::expect_error(
      build_association_ridge_record_set(
        data_records = data_records,
        data_penalty_form = data_penalty_form,
        data_ridge_refits = data_ridge_refits,
        path_ridge_store = NA_character_
      ),
      regexp = "path_ridge_store"
    )
  }
)
