testthat::test_that(
  "build_association_ridge_cv_work_items() pairs the run with the selection",
  {
    data_work_items <-
      build_association_ridge_cv_work_items_fixture()

    res <-
      build_association_ridge_cv_work_items(
        data_work_items = data_work_items,
        candidate_id_production = "candidate_008",
        candidate_id_run = "candidate_ridge",
        alpha_cov_override = 1
      )

    data_selected <-
      dplyr::filter(data_work_items, .data[["candidate_id"]] == "candidate_008")

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 4L)
    testthat::expect_equal(
      dplyr::pull(res, "fold_key"),
      dplyr::pull(data_selected, "fold_key")
    )
    testthat::expect_equal(
      dplyr::pull(res, "tuning_seed"),
      dplyr::pull(data_selected, "tuning_seed")
    )
    testthat::expect_true(
      base::all(dplyr::pull(res, "candidate_id") == "candidate_ridge")
    )
    testthat::expect_true(base::all(dplyr::pull(res, "alpha_cov") == 1))

    vec_unchanged_columns <-
      base::c(
        "alpha_coef",
        "alpha_spatial",
        "lambda_cov",
        "lambda_coef",
        "lambda_spatial",
        "repeat_id",
        "fold_id"
      )

    testthat::expect_equal(
      dplyr::select(res, dplyr::all_of(vec_unchanged_columns)),
      dplyr::select(data_selected, dplyr::all_of(vec_unchanged_columns))
    )
    testthat::expect_equal(
      base::anyDuplicated(dplyr::pull(res, "work_item_id")),
      0L
    )
    testthat::expect_false(
      base::any(
        dplyr::pull(res, "work_item_id") %in%
          dplyr::pull(data_work_items, "work_item_id")
      )
    )
  }
)

testthat::test_that(
  "build_association_ridge_cv_work_items() keeps alpha for a control",
  {
    res <-
      build_association_ridge_cv_work_items(
        data_work_items = build_association_ridge_cv_work_items_fixture(),
        candidate_id_production = "candidate_008",
        candidate_id_run = "candidate_008",
        alpha_cov_override = NA_real_
      )

    testthat::expect_true(base::all(dplyr::pull(res, "alpha_cov") == 0.5))
    testthat::expect_true(
      base::all(dplyr::pull(res, "candidate_id") == "candidate_008")
    )
  }
)

testthat::test_that(
  "build_association_ridge_cv_work_items() rejects invalid input",
  {
    data_work_items <-
      build_association_ridge_cv_work_items_fixture()

    testthat::expect_error(
      build_association_ridge_cv_work_items(
        data_work_items = dplyr::select(data_work_items, -"tuning_seed"),
        candidate_id_production = "candidate_008",
        candidate_id_run = "candidate_ridge",
        alpha_cov_override = 1
      ),
      regexp = "data_work_items"
    )

    testthat::expect_error(
      build_association_ridge_cv_work_items(
        data_work_items = data_work_items,
        candidate_id_production = "candidate_008",
        candidate_id_run = "candidate_ridge",
        alpha_cov_override = 1.5
      ),
      regexp = "alpha_cov_override"
    )

    testthat::expect_error(
      build_association_ridge_cv_work_items(
        data_work_items = data_work_items,
        candidate_id_production = "candidate_999",
        candidate_id_run = "candidate_ridge",
        alpha_cov_override = 1
      ),
      regexp = "No work item"
    )

    testthat::expect_error(
      build_association_ridge_cv_work_items(
        data_work_items = dplyr::bind_rows(
          data_work_items,
          dplyr::slice_tail(data_work_items, n = 1L)
        ),
        candidate_id_production = "candidate_008",
        candidate_id_run = "candidate_ridge",
        alpha_cov_override = 1
      ),
      regexp = "fold twice"
    )
  }
)
