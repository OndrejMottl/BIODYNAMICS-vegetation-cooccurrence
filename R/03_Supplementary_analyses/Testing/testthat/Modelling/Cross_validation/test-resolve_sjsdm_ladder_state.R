testthat::test_that("the search starts with the common strengths", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  list_state <-
    resolve_sjsdm_ladder_state(
      data_candidates = data_candidates,
      data_tuning_summary = NULL,
      vec_repeat_ids = 1:3,
      common_lambda_max = 0.1
    )

  testthat::expect_length(list_state$vec_common, 3L)
  testthat::expect_length(list_state$candidate_id_common, 0L)
  testthat::expect_length(list_state$candidate_id_selected, 0L)
  testthat::expect_equal(list_state$vec_round_repeat_ids, 1:3)
})

testthat::test_that("the search finds an uneven best setting", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  data_summary <-
    build_sjsdm_ladder_summary_fixture(
      data_candidates = data_candidates,
      vec_best_lambda = c(0.1, 0.1, 1)
    )

  list_state <-
    resolve_sjsdm_ladder_state(
      data_candidates = data_candidates,
      data_tuning_summary = data_summary,
      vec_repeat_ids = 1:3,
      common_lambda_max = 0.1
    )

  testthat::expect_equal(
    list_state$candidate_id_common,
    "ladder_cov_0.1_coef_0.1_spatial_0.1"
  )
  testthat::expect_length(list_state$vec_finalists, 2L)
  testthat::expect_equal(
    list_state$candidate_id_selected,
    "ladder_cov_0.1_coef_0.1_spatial_1"
  )
})

testthat::test_that("a round is resolved only when all its fits were run", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  data_summary <-
    build_sjsdm_ladder_summary_fixture(
      data_candidates = data_candidates,
      vec_best_lambda = c(0.01, 0.01, 0.01)
    ) |>
    dplyr::filter(
      .data$repeat_id != 1L |
        .data$candidate_id != "ladder_cov_0_coef_0_spatial_0"
    )

  list_state <-
    resolve_sjsdm_ladder_state(
      data_candidates = data_candidates,
      data_tuning_summary = data_summary,
      vec_repeat_ids = 1:3,
      common_lambda_max = 0.1
    )

  testthat::expect_length(list_state$candidate_id_common, 0L)
})

testthat::test_that("failed settings are passed over", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  data_summary <-
    build_sjsdm_ladder_summary_fixture(
      data_candidates = data_candidates,
      vec_best_lambda = c(0.01, 0.01, 0.01),
      vec_failed_ids = "ladder_cov_0.01_coef_0.01_spatial_0.01"
    )

  list_state <-
    resolve_sjsdm_ladder_state(
      data_candidates = data_candidates,
      data_tuning_summary = data_summary,
      vec_repeat_ids = 1:3,
      common_lambda_max = 0.1
    )

  testthat::expect_false(
    "ladder_cov_0.01_coef_0.01_spatial_0.01" %in%
      list_state$vec_finalists
  )
  testthat::expect_length(list_state$candidate_id_selected, 1L)
})

testthat::test_that("nothing is selected when every setting failed", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  list_state <-
    resolve_sjsdm_ladder_state(
      data_candidates = data_candidates,
      data_tuning_summary = build_sjsdm_ladder_summary_fixture(
        data_candidates = data_candidates,
        vec_best_lambda = c(0.01, 0.01, 0.01),
        vec_failed_ids = data_candidates$candidate_id
      ),
      vec_repeat_ids = 1:3,
      common_lambda_max = 0.1
    )

  testthat::expect_length(list_state$candidate_id_common, 0L)
  testthat::expect_length(list_state$candidate_id_selected, 0L)
})

testthat::test_that("one division serves all rounds", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  list_state <-
    resolve_sjsdm_ladder_state(
      data_candidates = data_candidates,
      data_tuning_summary = build_sjsdm_ladder_summary_fixture(
        data_candidates = data_candidates,
        vec_best_lambda = c(0, 0, 0),
        vec_repeat_ids = 1L
      ),
      vec_repeat_ids = 1L,
      common_lambda_max = 0.1
    )

  testthat::expect_equal(list_state$vec_round_repeat_ids, c(1L, 1L, 1L))
  testthat::expect_equal(
    list_state$candidate_id_selected,
    "ladder_cov_0_coef_0_spatial_0"
  )
})
