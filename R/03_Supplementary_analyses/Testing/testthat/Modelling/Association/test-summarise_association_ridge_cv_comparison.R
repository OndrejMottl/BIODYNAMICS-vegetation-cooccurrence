testthat::test_that(
  "summarise_association_ridge_cv_comparison() compares paired repeats",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    res <-
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = purrr::chuck(list_fold_metrics, "data_run"),
        data_fold_metrics_production = purrr::chuck(
          list_fold_metrics,
          "data_production"
        )
      ) |>
      dplyr::arrange(.data[["source_model_id"]])

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(
      dplyr::pull(res, "source_model_id"),
      base::c("model_a", "model_b", "model_c")
    )
    testthat::expect_equal(
      dplyr::pull(res, "n_repeats_paired"),
      base::c(2L, 2L, 1L)
    )
    testthat::expect_equal(
      dplyr::pull(res, "candidate_id_no_penalty"),
      base::c("candidate_004", "candidate_004", NA_character_)
    )
    testthat::expect_equal(
      dplyr::pull(res, "n_repeats_no_penalty"),
      base::c(2L, 2L, 0L)
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res, "difference_ridge_vs_no_penalty")[3])
    )

    data_model_a <-
      dplyr::filter(res, .data[["source_model_id"]] == "model_a")

    testthat::expect_equal(dplyr::pull(data_model_a, "nll_selected"), 0.265)
    testthat::expect_equal(dplyr::pull(data_model_a, "nll_ridge"), 0.27)
    testthat::expect_equal(dplyr::pull(data_model_a, "nll_no_penalty"), 0.295)
    testthat::expect_equal(
      dplyr::pull(data_model_a, "difference_ridge"),
      0.005
    )
    testthat::expect_equal(
      dplyr::pull(data_model_a, "difference_no_penalty"),
      0.03
    )
    testthat::expect_equal(
      dplyr::pull(data_model_a, "sd_nll_selected"),
      stats::sd(base::c(0.26, 0.27))
    )
    testthat::expect_equal(
      dplyr::pull(data_model_a, "relative_difference_ridge"),
      0.005 / 0.265
    )
    testthat::expect_equal(
      dplyr::pull(data_model_a, "n_repeats_no_penalty"),
      2L
    )
    testthat::expect_equal(
      dplyr::pull(data_model_a, "difference_ridge_vs_no_penalty"),
      -0.025
    )
    testthat::expect_equal(
      dplyr::pull(data_model_a, "relative_difference_no_penalty"),
      0.03 / 0.265
    )
  }
)

testthat::test_that(
  "summarise_association_ridge_cv_comparison() applies the support rule",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    res <-
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = purrr::chuck(list_fold_metrics, "data_run"),
        data_fold_metrics_production = purrr::chuck(
          list_fold_metrics,
          "data_production"
        )
      ) |>
      dplyr::arrange(.data[["source_model_id"]])

    testthat::expect_equal(
      dplyr::pull(res, "flag_ridge_supported"),
      base::c(TRUE, FALSE, NA)
    )

    res_strict <-
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = purrr::chuck(list_fold_metrics, "data_run"),
        data_fold_metrics_production = purrr::chuck(
          list_fold_metrics,
          "data_production"
        ),
        max_difference_in_repeat_sd = 0.5
      ) |>
      dplyr::arrange(.data[["source_model_id"]])

    testthat::expect_equal(
      dplyr::pull(res_strict, "flag_ridge_supported"),
      base::c(FALSE, FALSE, NA)
    )
  }
)

testthat::test_that(
  "summarise_association_ridge_cv_comparison() drops incomplete repeats",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    data_run <-
      purrr::chuck(list_fold_metrics, "data_run") |>
      dplyr::mutate(
        converged = !(
          .data[["source_model_id"]] == "model_a" &
            .data[["candidate_role"]] == "ridge" &
            .data[["repeat_id"]] == 2L &
            .data[["fold_id"]] == 1L
        )
      )

    res <-
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = data_run,
        data_fold_metrics_production = purrr::chuck(
          list_fold_metrics,
          "data_production"
        )
      ) |>
      dplyr::filter(.data[["source_model_id"]] == "model_a")

    testthat::expect_equal(dplyr::pull(res, "n_repeats_paired"), 1L)
    testthat::expect_equal(dplyr::pull(res, "difference_ridge"), 0.005)
    testthat::expect_true(base::is.na(dplyr::pull(res, "flag_ridge_supported")))
  }
)

testthat::test_that(
  "summarise_association_ridge_cv_comparison() supports a tie at the limit",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    # Three repeats of model_d whose scores are exact in binary: selected
    #   0.25, 0.5 and 0.75 (standard deviation exactly 0.25), ridge 0.25
    #   above in every repeat, so the difference equals one standard
    #   deviation.
    data_repeat_folds <-
      tidyr::expand_grid(
        repeat_id = 1:3,
        fold_id = 1:2
      )

    data_production <-
      purrr::chuck(list_fold_metrics, "data_production") |>
      dplyr::filter(
        .data[["source_model_id"]] == "model_c",
        .data[["fold_id"]] == 1L
      ) |>
      dplyr::select(-"repeat_id", -"fold_id") |>
      tidyr::crossing(data_repeat_folds) |>
      dplyr::mutate(
        source_model_id = "model_d",
        negative_log_likelihood_test = 25 * .data[["repeat_id"]],
        negative_log_likelihood_per_response =
          .data[["negative_log_likelihood_test"]] / 100
      )

    data_run <-
      purrr::chuck(list_fold_metrics, "data_run") |>
      dplyr::filter(
        .data[["source_model_id"]] == "model_c",
        .data[["candidate_role"]] == "ridge",
        .data[["fold_id"]] == 1L
      ) |>
      dplyr::select(-"repeat_id", -"fold_id") |>
      tidyr::crossing(data_repeat_folds) |>
      dplyr::mutate(
        source_model_id = "model_d",
        negative_log_likelihood_test = 25 * .data[["repeat_id"]] + 25,
        negative_log_likelihood_per_response =
          .data[["negative_log_likelihood_test"]] / 100
      )

    res <-
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = data_run,
        data_fold_metrics_production = data_production
      )

    testthat::expect_identical(dplyr::pull(res, "difference_ridge"), 0.25)
    testthat::expect_identical(dplyr::pull(res, "sd_nll_selected"), 0.25)
    testthat::expect_true(dplyr::pull(res, "flag_ridge_supported"))
  }
)

testthat::test_that(
  "summarise_association_ridge_cv_comparison() pairs an incomplete no-penalty",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    # The no-penalty candidate of model_a scores 0.31 in repeat 1 and
    #   fails one fold of repeat 2, so only repeat 1 enters its difference.
    data_production <-
      purrr::chuck(list_fold_metrics, "data_production") |>
      dplyr::mutate(
        flag_no_penalty_model_a = .data[["source_model_id"]] == "model_a" &
          .data[["candidate_id"]] == "candidate_004",
        negative_log_likelihood_test = dplyr::if_else(
          condition = .data[["flag_no_penalty_model_a"]] &
            .data[["repeat_id"]] == 1L &
            .data[["fold_id"]] == 1L,
          true = 32,
          false = .data[["negative_log_likelihood_test"]]
        ),
        negative_log_likelihood_per_response =
          .data[["negative_log_likelihood_test"]] / 100,
        converged = !(
          .data[["flag_no_penalty_model_a"]] &
            .data[["repeat_id"]] == 2L &
            .data[["fold_id"]] == 1L
        )
      ) |>
      dplyr::select(-"flag_no_penalty_model_a")

    res <-
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = purrr::chuck(list_fold_metrics, "data_run"),
        data_fold_metrics_production = data_production
      ) |>
      dplyr::filter(.data[["source_model_id"]] == "model_a")

    testthat::expect_equal(dplyr::pull(res, "n_repeats_paired"), 2L)
    testthat::expect_equal(dplyr::pull(res, "nll_selected"), 0.265)
    testthat::expect_equal(dplyr::pull(res, "nll_no_penalty"), 0.31)
    testthat::expect_equal(
      dplyr::pull(res, "difference_no_penalty"),
      0.05
    )
    testthat::expect_equal(dplyr::pull(res, "n_repeats_no_penalty"), 1L)

    # Both no-penalty comparisons use repeat 1 only.
    testthat::expect_equal(
      dplyr::pull(res, "difference_ridge_vs_no_penalty"),
      -0.045
    )
    testthat::expect_equal(
      dplyr::pull(res, "relative_difference_no_penalty"),
      0.05 / 0.26
    )
  }
)

testthat::test_that(
  "summarise_association_ridge_cv_comparison() rejects invalid input",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    data_run <-
      purrr::chuck(list_fold_metrics, "data_run")

    data_production <-
      purrr::chuck(list_fold_metrics, "data_production")

    testthat::expect_error(
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = dplyr::select(data_run, -"candidate_role"),
        data_fold_metrics_production = data_production
      ),
      regexp = "data_fold_metrics_run"
    )

    testthat::expect_error(
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = data_run,
        data_fold_metrics_production = dplyr::select(
          data_production,
          -"converged"
        )
      ),
      regexp = "data_fold_metrics_production"
    )

    testthat::expect_error(
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = data_run,
        data_fold_metrics_production = data_production,
        max_difference_in_repeat_sd = -1
      ),
      regexp = "max_difference_in_repeat_sd"
    )

    testthat::expect_error(
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = dplyr::filter(
          data_run,
          .data[["candidate_role"]] == "control"
        ),
        data_fold_metrics_production = data_production
      ),
      regexp = "no ridge"
    )

    testthat::expect_error(
      summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = data_run,
        data_fold_metrics_production = dplyr::filter(
          data_production,
          .data[["source_model_id"]] != "model_c"
        )
      ),
      regexp = "stored fold scores"
    )
  }
)
