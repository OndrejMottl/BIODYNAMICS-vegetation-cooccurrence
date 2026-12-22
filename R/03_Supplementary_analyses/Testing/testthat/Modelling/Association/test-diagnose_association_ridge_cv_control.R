testthat::test_that(
  "diagnose_association_ridge_cv_control() compares control folds",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    res <-
      diagnose_association_ridge_cv_control(
        data_fold_metrics_run = purrr::chuck(list_fold_metrics, "data_run"),
        data_fold_metrics_production = purrr::chuck(
          list_fold_metrics,
          "data_production"
        )
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(dplyr::pull(res, "source_model_id"), "model_a")
    testthat::expect_equal(dplyr::pull(res, "n_folds"), 4L)
    testthat::expect_equal(dplyr::pull(res, "n_folds_matched"), 4L)
    testthat::expect_equal(
      dplyr::pull(res, "max_abs_difference"),
      0.001,
      tolerance = 1e-12
    )
    testthat::expect_false(dplyr::pull(res, "flag_reproduced"))

    res_loose <-
      diagnose_association_ridge_cv_control(
        data_fold_metrics_run = purrr::chuck(list_fold_metrics, "data_run"),
        data_fold_metrics_production = purrr::chuck(
          list_fold_metrics,
          "data_production"
        ),
        tolerance = 0.01
      )

    testthat::expect_true(dplyr::pull(res_loose, "flag_reproduced"))
  }
)

testthat::test_that(
  "diagnose_association_ridge_cv_control() flags folds without a score",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    res <-
      diagnose_association_ridge_cv_control(
        data_fold_metrics_run = purrr::chuck(list_fold_metrics, "data_run"),
        data_fold_metrics_production = purrr::chuck(
          list_fold_metrics,
          "data_production"
        ) |>
          dplyr::filter(
            !(.data[["candidate_id"]] == "candidate_008" &
              .data[["repeat_id"]] == 1L &
              .data[["fold_id"]] == 1L)
          ),
        tolerance = 0.01
      )

    testthat::expect_equal(dplyr::pull(res, "n_folds_matched"), 3L)
    testthat::expect_false(dplyr::pull(res, "flag_reproduced"))
  }
)

testthat::test_that(
  "diagnose_association_ridge_cv_control() rejects invalid input",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    data_run <-
      purrr::chuck(list_fold_metrics, "data_run")

    data_production <-
      purrr::chuck(list_fold_metrics, "data_production")

    testthat::expect_error(
      diagnose_association_ridge_cv_control(
        data_fold_metrics_run = dplyr::select(data_run, -"candidate_role"),
        data_fold_metrics_production = data_production
      ),
      regexp = "candidate_role"
    )

    testthat::expect_error(
      diagnose_association_ridge_cv_control(
        data_fold_metrics_run = data_run,
        data_fold_metrics_production = data_production,
        tolerance = -1
      ),
      regexp = "tolerance"
    )

    testthat::expect_error(
      diagnose_association_ridge_cv_control(
        data_fold_metrics_run = dplyr::filter(
          data_run,
          .data[["candidate_role"]] == "ridge"
        ),
        data_fold_metrics_production = data_production
      ),
      regexp = "no control"
    )
  }
)
