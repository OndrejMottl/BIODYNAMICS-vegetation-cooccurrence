testthat::test_that(
  "resolve_association_penalty_form() applies each rule",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    res <-
      resolve_association_penalty_form(
        data_records = purrr::chuck(list_fixture, "data_records"),
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(
      res,
      tibble::tribble(
        ~record_id, ~penalty_form, ~penalty_form_reason,
        "unit_a", "none", "no_covariance_penalty",
        "unit_b", "ridge", "supported_by_cross_validation",
        "unit_c", "production_kept", "not_supported_by_cross_validation",
        "unit_d", "ridge", "supported_on_single_repeat",
        "unit_e", "production_kept", "not_supported_on_single_repeat",
        "unit_f", "ridge", "penalty_without_own_cross_validation",
        "unit_g", "production_kept", "no_converged_ridge_refit"
      )
    )
  }
)

testthat::test_that(
  "resolve_association_penalty_form() needs a converged ridge refit",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_ridge_refits <-
      purrr::chuck(list_fixture, "data_ridge_refits") |>
      dplyr::mutate(
        flag_converged = !(
          .data[["source_model_id"]] == "unit_b" &
            .data[["regularization_variant"]] == "ridge"
        )
      )

    res <-
      resolve_association_penalty_form(
        data_records = purrr::chuck(list_fixture, "data_records"),
        data_ridge_refits = data_ridge_refits,
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      )

    data_unit_b <-
      dplyr::filter(res, .data[["record_id"]] == "unit_b")

    testthat::expect_equal(
      dplyr::pull(data_unit_b, "penalty_form"),
      "production_kept"
    )
    testthat::expect_equal(
      dplyr::pull(data_unit_b, "penalty_form_reason"),
      "no_converged_ridge_refit"
    )
  }
)

testthat::test_that(
  "resolve_association_penalty_form() treats a borrowed penalty as pooled",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_records <-
      purrr::chuck(list_fixture, "data_records") |>
      dplyr::mutate(
        regularization_source = dplyr::if_else(
          condition = .data[["record_id"]] == "unit_f",
          true = "borrowed_tier",
          false = .data[["regularization_source"]]
        )
      )

    res <-
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      )

    testthat::expect_equal(
      res |>
        dplyr::filter(.data[["record_id"]] == "unit_f") |>
        dplyr::pull("penalty_form"),
      "ridge"
    )
  }
)

testthat::test_that(
  "resolve_association_penalty_form() stops without a usable ridge score",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_comparison <-
      purrr::chuck(list_fixture, "data_rescore_comparison")

    # Absent from the comparison, no paired repeat, no difference on the
    #   single repeat, and several repeats without a verdict.
    list_comparisons_unusable <-
      base::list(
        dplyr::filter(
          data_comparison,
          .data[["source_model_id"]] != "unit_d"
        ),
        dplyr::mutate(
          data_comparison,
          n_repeats_paired = dplyr::if_else(
            condition = .data[["source_model_id"]] == "unit_d",
            true = 0L,
            false = .data[["n_repeats_paired"]]
          )
        ),
        dplyr::mutate(
          data_comparison,
          difference_ridge = dplyr::if_else(
            condition = .data[["source_model_id"]] == "unit_d",
            true = NA_real_,
            false = .data[["difference_ridge"]]
          )
        ),
        dplyr::mutate(
          data_comparison,
          n_repeats_paired = dplyr::if_else(
            condition = .data[["source_model_id"]] == "unit_d",
            true = 2L,
            false = .data[["n_repeats_paired"]]
          )
        )
      )

    list_comparisons_unusable |>
      purrr::walk(
        .f = ~ testthat::expect_error(
          resolve_association_penalty_form(
            data_records = purrr::chuck(list_fixture, "data_records"),
            data_ridge_refits = purrr::chuck(
              list_fixture,
              "data_ridge_refits"
            ),
            data_rescore_comparison = .x
          ),
          regexp = "unit_d"
        )
      )
  }
)

testthat::test_that(
  "resolve_association_penalty_form() stops on undecidable records",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_records <-
      purrr::chuck(list_fixture, "data_records")

    testthat::expect_error(
      resolve_association_penalty_form(
        data_records = dplyr::mutate(
          data_records,
          lambda_cov = dplyr::if_else(
            condition = .data[["record_id"]] == "unit_a",
            true = NA_real_,
            false = .data[["lambda_cov"]]
          )
        ),
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      ),
      regexp = "unit_a"
    )

    testthat::expect_error(
      resolve_association_penalty_form(
        data_records = dplyr::mutate(
          data_records,
          regularization_source = dplyr::if_else(
            condition = .data[["record_id"]] == "unit_f",
            true = "other_source",
            false = .data[["regularization_source"]]
          )
        ),
        data_ridge_refits = purrr::chuck(list_fixture, "data_ridge_refits"),
        data_rescore_comparison = purrr::chuck(
          list_fixture,
          "data_rescore_comparison"
        )
      ),
      regexp = "unit_f"
    )
  }
)

testthat::test_that(
  "resolve_association_penalty_form() validates its inputs",
  {
    list_fixture <-
      build_association_ridge_substitution_fixture()

    data_records <-
      purrr::chuck(list_fixture, "data_records")

    data_ridge_refits <-
      purrr::chuck(list_fixture, "data_ridge_refits")

    data_comparison <-
      purrr::chuck(list_fixture, "data_rescore_comparison")

    testthat::expect_error(
      resolve_association_penalty_form(
        data_records = dplyr::select(data_records, -"lambda_cov"),
        data_ridge_refits = data_ridge_refits,
        data_rescore_comparison = data_comparison
      ),
      regexp = "data_records"
    )

    testthat::expect_error(
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = dplyr::select(
          data_ridge_refits,
          -"flag_converged"
        ),
        data_rescore_comparison = data_comparison
      ),
      regexp = "data_ridge_refits"
    )

    testthat::expect_error(
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = data_ridge_refits,
        data_rescore_comparison = "comparison"
      ),
      regexp = "data_rescore_comparison"
    )

    testthat::expect_error(
      resolve_association_penalty_form(
        data_records = data_records,
        data_ridge_refits = data_ridge_refits,
        data_rescore_comparison = dplyr::bind_rows(
          data_comparison,
          data_comparison
        )
      ),
      regexp = "one row per model"
    )
  }
)
