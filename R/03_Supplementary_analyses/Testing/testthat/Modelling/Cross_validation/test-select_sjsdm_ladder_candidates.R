testthat::test_that("settings are ranked by the mean over the divisions", {
  data_summary <-
    tibble::tibble(
      repeat_id = c(1L, 1L, 2L, 2L, 1L),
      candidate_id = c("a", "b", "a", "b", "c"),
      summary_status = "ok",
      negative_log_likelihood_per_response = c(0.1, 0.2, 0.5, 0.2, 0.01)
    )

  data_ranking <-
    select_sjsdm_ladder_candidates(
      data_tuning_summary = data_summary,
      vec_candidate_ids = c("a", "b", "c"),
      vec_repeat_ids = 1:2
    )

  # c lacks the second division and cannot be ranked
  testthat::expect_equal(data_ranking$candidate_id, c("b", "a"))
  testthat::expect_equal(data_ranking$loss_mean, c(0.2, 0.3))
})

testthat::test_that("ties follow the given order and failures drop out", {
  data_summary <-
    tibble::tibble(
      repeat_id = 1L,
      candidate_id = c("a", "b", "c"),
      summary_status = c("ok", "ok", "incomplete"),
      negative_log_likelihood_per_response = c(0.2, 0.2, NA)
    )

  data_ranking <-
    select_sjsdm_ladder_candidates(
      data_tuning_summary = data_summary,
      vec_candidate_ids = c("c", "b", "a"),
      vec_repeat_ids = 1L
    )

  testthat::expect_equal(data_ranking$candidate_id, c("b", "a"))
})
