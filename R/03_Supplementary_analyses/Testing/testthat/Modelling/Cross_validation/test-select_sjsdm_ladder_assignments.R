testthat::test_that("a unit with cross-validation keeps its divisions", {
  data_assignments <-
    tibble::tibble(repeat_id = c(1L, 1L), fold_id = c(1L, 2L))

  testthat::expect_identical(
    select_sjsdm_ladder_assignments(
      data_assignments = data_assignments,
      data_feasibility = tibble::tibble(
        cv_strategy = "spatially_stratified_group_kfold"
      )
    ),
    data_assignments
  )
})

testthat::test_that("a unit without cross-validation gets no divisions", {
  data_selected <-
    select_sjsdm_ladder_assignments(
      data_assignments = tibble::tibble(
        repeat_id = c(1L, 1L),
        fold_id = c(1L, 2L)
      ),
      data_feasibility = tibble::tibble(cv_strategy = "none")
    )

  testthat::expect_equal(nrow(data_selected), 0L)
  testthat::expect_named(data_selected, c("repeat_id", "fold_id"))
})

testthat::test_that("missing feasibility is rejected", {
  testthat::expect_error(
    select_sjsdm_ladder_assignments(
      data_assignments = tibble::tibble(repeat_id = 1L, fold_id = 1L),
      data_feasibility = NULL
    ),
    "data_feasibility"
  )
})
