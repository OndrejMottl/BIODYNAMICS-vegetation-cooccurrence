testthat::test_that(
  "every ladder round skips units without cross-validation",
  {
    list_calls <-
      here::here(
        "R/Pipelines/_pipes/pipe_segment_model_cross_validation_ladder.R"
      ) |>
      readr::read_file() |>
      stringr::str_extract_all(
        "build_sjsdm_ladder_work_items\\(\\s*data_assignments = [a-z_]+"
      ) |>
      purrr::chuck(1L)

    testthat::expect_length(list_calls, 4L)
    testthat::expect_true(
      all(
        stringr::str_ends(
          list_calls,
          "= data_sjsdm_ladder_assignments"
        )
      )
    )
  }
)
