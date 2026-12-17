testthat::test_that(
  "build_sjsdm_tuning_branch_work_items_for_slice() keeps real work",
  {
    data_work_items <-
      tibble::tibble(
        work_item_id = base::c("item_1", "item_2"),
        fold_key = base::c("repeat_001__fold_001", "repeat_001__fold_002"),
        repeat_id = base::c(1L, 1L),
        fold_id = base::c(1L, 2L),
        candidate_id = base::c("candidate_001", "candidate_001"),
        alpha_cov = base::c(0.5, 0.5),
        alpha_coef = base::c(0.5, 0.5),
        alpha_spatial = base::c(0.5, 0.5),
        lambda_cov = base::c(0, 0),
        lambda_coef = base::c(0, 0),
        lambda_spatial = base::c(0, 0),
        tuning_seed = base::c(900723L, 900724L)
      )

    res <-
      build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = data_work_items
      )

    res_expected <-
      build_sjsdm_tuning_branch_work_items(
        data_work_items = data_work_items
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_identical(res, res_expected)
    testthat::expect_equal(base::nrow(res), 2L)
    testthat::expect_true(base::all(res[["tuning_applicable"]]))
  }
)

testthat::test_that(
  "build_sjsdm_tuning_branch_work_items_for_slice() maps NULL to sentinel",
  {
    data_work_items_empty <-
      build_sjsdm_tuning_work_items(
        data_assignments = tibble::tibble(
          repeat_id = base::integer(),
          fold_id = base::integer(),
          location_id = base::character(),
          n_samples = base::integer(),
          row_indices = base::list()
        ),
        data_candidates = build_sjsdm_regularization_candidates(
          alpha_cov = 0.5,
          alpha_coef = 0.5,
          alpha_spatial = 0.5,
          lambda_cov = 0,
          lambda_coef = 0,
          lambda_spatial = 0
        )
      )

    res <-
      build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = NULL
      )

    res_expected <-
      build_sjsdm_tuning_branch_work_items(
        data_work_items = data_work_items_empty
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_false(res[["tuning_applicable"]][[1L]])
    testthat::expect_equal(
      res[["work_item_id"]][[1L]],
      "sjsdm_cv_not_applicable"
    )
    testthat::expect_identical(res, res_expected)
  }
)

testthat::test_that(
  "build_sjsdm_tuning_branch_work_items_for_slice() rejects bad input",
  {
    testthat::expect_error(
      build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = "item_1"
      ),
      regexp = "data_work_items. must be NULL or a data frame"
    )

    testthat::expect_error(
      build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = tibble::tibble(work_item_id = "item_1")
      ),
      regexp = "schema is incomplete"
    )
  }
)
