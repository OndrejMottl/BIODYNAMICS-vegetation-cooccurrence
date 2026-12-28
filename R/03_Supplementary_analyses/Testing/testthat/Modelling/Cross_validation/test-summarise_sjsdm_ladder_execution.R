testthat::test_that("fits are counted against a full comparison", {
  data_items <-
    tidyr::expand_grid(
      repeat_id = 1:2,
      fold_id = 1:5,
      candidate_id = c("a", "b")
    )

  data_execution <-
    summarise_sjsdm_ladder_execution(
      data_tuning = dplyr::mutate(data_items, fit_status = "ok"),
      data_schedule = tibble::tibble(
        tuning_strategy = "ladder",
        strategy_version = "sjsdm_ladder_tuning_v1",
        round_id = 1:2
      ),
      data_work_items = data_items,
      n_candidates = 10L
    )

  testthat::expect_equal(data_execution$n_fits_executed, 20L)
  testthat::expect_equal(data_execution$n_fits_exhaustive, 100L)
  testthat::expect_equal(data_execution$n_fits_historical, 110L)
  testthat::expect_equal(
    data_execution$fit_reduction_fraction,
    90 / 110
  )
})

testthat::test_that("a missing fit is reported", {
  data_items <-
    tibble::tibble(repeat_id = 1L, fold_id = 1:2, candidate_id = "a")

  testthat::expect_error(
    summarise_sjsdm_ladder_execution(
      data_tuning = data_items |>
        dplyr::slice(1L) |>
        dplyr::mutate(fit_status = "ok"),
      data_schedule = tibble::tibble(
        tuning_strategy = "ladder",
        strategy_version = "v1",
        round_id = 1L
      ),
      data_work_items = data_items,
      n_candidates = 3L
    ),
    "do not match"
  )
})
