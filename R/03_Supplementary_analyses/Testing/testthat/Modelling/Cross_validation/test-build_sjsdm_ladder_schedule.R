testthat::test_that("the schedule records the settings per round", {
  data_items <-
    tibble::tibble(
      repeat_id = 1L,
      fold_id = rep(1:2, times = 3),
      candidate_id = rep(c("a", "b", "c"), each = 2)
    )

  data_schedule <-
    build_sjsdm_ladder_schedule(
      list_work_items = list(
        data_items,
        dplyr::mutate(data_items, repeat_id = 2L),
        dplyr::filter(
          dplyr::mutate(data_items, repeat_id = 3L),
          .data$candidate_id != "c"
        ),
        dplyr::slice(data_items, 0L)
      )
    )

  testthat::expect_equal(data_schedule$round_id, 1:3)
  testthat::expect_equal(data_schedule$repeat_id, 1:3)
  testthat::expect_equal(
    data_schedule$n_candidates_entering,
    c(3L, 3L, 2L)
  )
  testthat::expect_equal(
    data_schedule$n_candidates_surviving,
    c(1L, 2L, 1L)
  )
  testthat::expect_type(data_schedule$n_candidates_entering, "integer")
})

testthat::test_that("a unit without fits gets one row", {
  data_items <-
    tibble::tibble(
      repeat_id = integer(),
      fold_id = integer(),
      candidate_id = character()
    )

  data_schedule <-
    build_sjsdm_ladder_schedule(
      list_work_items = list(data_items, data_items, data_items, data_items)
    )

  testthat::expect_equal(nrow(data_schedule), 1L)
  testthat::expect_equal(data_schedule$n_candidates_entering, 0L)
})
