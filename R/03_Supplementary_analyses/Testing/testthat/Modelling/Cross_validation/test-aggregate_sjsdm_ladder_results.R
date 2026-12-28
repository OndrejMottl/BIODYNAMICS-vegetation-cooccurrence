testthat::test_that("placeholder branches are dropped beside real fits", {
  list_placeholder <-
    list(
      work_item_id = "sjsdm_cv_not_applicable",
      data_tuning = purrr::chuck(
        build_sjsdm_empty_tuning_result(),
        "data_tuning"
      ),
      list_prediction_cache = NULL
    )

  list_fit <-
    list(
      work_item_id = "fit_1",
      data_tuning = tibble::tibble(
        repeat_id = 1L,
        fold_id = 1L,
        candidate_id = "a"
      ),
      list_prediction_cache = list(
        list_fold_context = list(repeat_id = 1L, fold_id = 1L),
        list_prepared_fold = list(),
        preparation_seconds = 0,
        list_candidate_predictions = list(list(candidate_id = "a"))
      )
    )

  list_merged <-
    aggregate_sjsdm_ladder_results(
      list_round_results = list(
        list(branch_1 = list_fit),
        list(branch_2 = list_placeholder),
        list(branch_3 = list_placeholder)
      )
    )

  testthat::expect_equal(nrow(list_merged$data_tuning), 1L)
  testthat::expect_length(list_merged$list_prediction_cache, 1L)
})

testthat::test_that("a unit with placeholders only gives the empty result", {
  list_placeholder <-
    list(
      work_item_id = "sjsdm_cv_not_applicable",
      data_tuning = purrr::chuck(
        build_sjsdm_empty_tuning_result(),
        "data_tuning"
      ),
      list_prediction_cache = NULL
    )

  testthat::expect_identical(
    aggregate_sjsdm_ladder_results(
      list_round_results = list(
        list(list_placeholder),
        list(list_placeholder)
      )
    ),
    build_sjsdm_empty_tuning_result()
  )
})
