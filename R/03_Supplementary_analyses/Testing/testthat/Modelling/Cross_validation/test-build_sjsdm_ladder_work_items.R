testthat::test_that("the rounds list the expected settings and folds", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  # Three divisions of ten locations into five folds
  data_assignments <-
    tidyr::expand_grid(repeat_id = 1:3, location_index = 1:10) |>
    dplyr::mutate(
      fold_id = ((.data$location_index - 1L) %% 5L) + 1L,
      location_id = paste0("location_", .data$location_index),
      n_samples = 1L,
      row_indices = as.list(.data$location_index)
    )

  # The summary grows round by round, as it does in the pipeline
  data_all <-
    build_sjsdm_ladder_summary_fixture(
      data_candidates = data_candidates,
      vec_best_lambda = c(0.01, 0.01, 0.1)
    )

  data_round_1 <-
    build_sjsdm_ladder_work_items(
      data_assignments = data_assignments,
      data_candidates = data_candidates,
      data_tuning_summary = NULL,
      round_id = 1L,
      common_lambda_max = 0.1
    )

  data_round_2 <-
    build_sjsdm_ladder_work_items(
      data_assignments = data_assignments,
      data_candidates = data_candidates,
      data_tuning_summary = dplyr::semi_join(
        data_all,
        data_round_1,
        by = dplyr::join_by("repeat_id", "candidate_id")
      ),
      round_id = 2L,
      common_lambda_max = 0.1
    )

  data_round_3 <-
    build_sjsdm_ladder_work_items(
      data_assignments = data_assignments,
      data_candidates = data_candidates,
      data_tuning_summary = dplyr::semi_join(
        data_all,
        dplyr::bind_rows(data_round_1, data_round_2),
        by = dplyr::join_by("repeat_id", "candidate_id")
      ),
      round_id = 3L,
      common_lambda_max = 0.1
    )

  data_rounds_compared <-
    dplyr::bind_rows(data_round_1, data_round_2, data_round_3)

  data_round_4 <-
    build_sjsdm_ladder_work_items(
      data_assignments = data_assignments,
      data_candidates = data_candidates,
      data_tuning_summary = dplyr::semi_join(
        data_all,
        data_rounds_compared,
        by = dplyr::join_by("repeat_id", "candidate_id")
      ),
      round_id = 4L,
      common_lambda_max = 0.1
    )

  testthat::expect_equal(nrow(data_round_1), 3L * 5L)
  testthat::expect_true(all(data_round_1$repeat_id == 1L))
  testthat::expect_equal(nrow(data_round_2), 7L * 5L)
  testthat::expect_true(all(data_round_2$repeat_id == 2L))
  testthat::expect_equal(nrow(data_round_3), 2L * 5L)
  testthat::expect_true(all(data_round_3$repeat_id == 3L))

  # The uneven winner was not fitted on the first division
  testthat::expect_equal(nrow(data_round_4), 5L)
  testthat::expect_true(all(data_round_4$repeat_id == 1L))
  testthat::expect_equal(
    unique(data_round_4$candidate_id),
    "ladder_cov_0.01_coef_0.01_spatial_0.1"
  )

  testthat::expect_false(
    any(
      duplicated(
        c(data_rounds_compared$work_item_id, data_round_4$work_item_id)
      )
    )
  )
})

testthat::test_that("scored settings are not fitted twice", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  data_round_2 <-
    build_sjsdm_ladder_work_items(
      data_assignments = tibble::tibble(
        repeat_id = 1L,
        fold_id = 1:4,
        location_id = paste0("location_", 1:4),
        n_samples = 1L,
        row_indices = as.list(1:4)
      ),
      data_candidates = data_candidates,
      data_tuning_summary = data_candidates |>
        build_sjsdm_ladder_summary_fixture(
          vec_best_lambda = c(0.01, 0.01, 0.01),
          vec_repeat_ids = 1L
        ) |>
        select_sjsdm_ladder_common_candidates(common_lambda_max = 0.1),
      round_id = 2L,
      common_lambda_max = 0.1
    )

  # Seven settings, of which the centre is known
  testthat::expect_equal(nrow(data_round_2), 6L * 4L)
})

testthat::test_that("a unit without folds gets an empty table", {
  data_round_1 <-
    build_sjsdm_ladder_work_items(
      data_assignments = tibble::tibble(
        repeat_id = integer(),
        fold_id = integer(),
        location_id = character(),
        n_samples = integer(),
        row_indices = list()
      ),
      data_candidates = build_sjsdm_ladder_candidates(
        lambda_values = c(0, 0.01, 0.1, 1),
        common_lambda_max = 0.1
      ),
      data_tuning_summary = NULL,
      round_id = 1L,
      common_lambda_max = 0.1
    )

  testthat::expect_equal(nrow(data_round_1), 0L)
  testthat::expect_true("work_item_id" %in% names(data_round_1))
})
