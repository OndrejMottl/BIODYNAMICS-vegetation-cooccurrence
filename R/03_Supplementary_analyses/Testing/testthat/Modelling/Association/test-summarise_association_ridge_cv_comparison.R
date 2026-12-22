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
