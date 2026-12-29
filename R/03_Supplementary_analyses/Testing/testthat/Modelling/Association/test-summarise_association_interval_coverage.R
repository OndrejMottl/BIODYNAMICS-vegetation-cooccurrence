testthat::test_that(
  "summarise_association_interval_coverage() applies the rule",
  {
    # Ten runs. Europe: 9 intervals hold the truth of 0.1, median error 0.
    #   America: all hold it, but the median error is 0.01.
    data_runs <-
      tidyr::expand_grid(
        scenario_id = "slow",
        continent_id = base::c("europe", "america"),
        run_index = 1:10
      ) |>
      dplyr::mutate(
        measure = "speed",
        truth = dplyr::if_else(
          .data[["continent_id"]] == "europe",
          0.1,
          0.05
        ),
        estimate = dplyr::case_when(
          .data[["continent_id"]] == "america" ~ 0.06,
          .data[["run_index"]] == 1L ~ 0.5,
          .default = 0.1
        ),
        standard_error = 0.01,
        df = 9,
        lwr_95 = .data[["estimate"]] - 0.02,
        upr_95 = .data[["estimate"]] + 0.02
      )

    res <-
      summarise_association_interval_coverage(
        data_runs = data_runs,
        min_coverage = 0.9,
        max_relative_error = 0.1,
        vec_max_absolute_error = base::c(speed = 0.005)
      )

    data_europe <-
      dplyr::filter(res, .data[["continent_id"]] == "europe")
    data_america <-
      dplyr::filter(res, .data[["continent_id"]] == "america")
    data_difference <-
      dplyr::filter(res, .data[["continent_id"]] == "difference")

    testthat::expect_equal(dplyr::pull(data_europe, "coverage"), 0.9)
    testthat::expect_equal(dplyr::pull(data_europe, "max_error"), 0.01)
    testthat::expect_true(dplyr::pull(data_europe, "flag_passed"))

    testthat::expect_equal(dplyr::pull(data_america, "coverage"), 1)
    testthat::expect_equal(dplyr::pull(data_america, "error_median"), 0.01)
    testthat::expect_equal(dplyr::pull(data_america, "max_error"), 0.005)
    testthat::expect_false(dplyr::pull(data_america, "flag_passed"))

    testthat::expect_equal(
      dplyr::pull(data_difference, "truth_median"),
      0.05
    )
    testthat::expect_equal(
      dplyr::pull(data_difference, "half_width_median"),
      stats::qt(0.975, df = 18) * base::sqrt(2) * 0.01
    )
  }
)

testthat::test_that(
  "summarise_association_interval_coverage() counts missing intervals",
  {
    data_runs <-
      tidyr::expand_grid(
        scenario_id = "slow",
        continent_id = base::c("europe", "america"),
        run_index = 1:4,
        measure = base::c("similarity_retained", "agreement")
      ) |>
      dplyr::mutate(
        truth = 0.9,
        estimate = 0.9,
        standard_error = 0.01,
        df = 9,
        lwr_95 = dplyr::if_else(.data[["run_index"]] == 1L, NA, 0.8),
        upr_95 = dplyr::if_else(.data[["run_index"]] == 1L, NA, 1)
      )

    res <-
      summarise_association_interval_coverage(
        data_runs = data_runs,
        min_coverage = 0.9,
        max_relative_error = 0.1,
        vec_max_absolute_error = base::c(similarity_retained = 0.03)
      ) |>
      dplyr::filter(.data[["continent_id"]] == "europe")

    testthat::expect_equal(
      dplyr::pull(res, "coverage"),
      base::c(0.75, 0.75)
    )
    # The relative limit does not apply to the retained similarity, and a
    #   measure without a limit is not judged.
    testthat::expect_equal(dplyr::pull(res, "max_error")[[1L]], 0.03)
    testthat::expect_identical(
      dplyr::pull(res, "flag_passed"),
      base::c(FALSE, NA)
    )
  }
)

testthat::test_that(
  "summarise_association_interval_coverage() validates its inputs",
  {
    testthat::expect_error(
      summarise_association_interval_coverage(
        data_runs = tibble::tibble(measure = "speed"),
        min_coverage = 0.9,
        max_relative_error = 0.1,
        vec_max_absolute_error = base::c(speed = 0.005)
      ),
      "scenario_id"
    )
  }
)
