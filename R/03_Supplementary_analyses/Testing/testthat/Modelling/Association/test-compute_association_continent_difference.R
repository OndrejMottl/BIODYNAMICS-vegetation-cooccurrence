testthat::test_that(
  "compute_association_continent_difference() gives a Welch interval",
  {
    res <-
      compute_association_continent_difference(
        data_first = tibble::tibble(
          measure = base::c("speed", "other"),
          estimate = base::c(5, 1),
          standard_error = base::c(3, 1),
          df = 9
        ),
        data_second = tibble::tibble(
          measure = "speed",
          estimate = 2,
          standard_error = 4,
          df = 9
        )
      )

    # Variance 9 + 16 = 25; df = 625 / (81 / 9 + 256 / 9).
    value_df <-
      625 / (337 / 9)

    testthat::expect_identical(base::nrow(res), 1L)
    testthat::expect_equal(dplyr::pull(res, "estimate"), 3)
    testthat::expect_equal(dplyr::pull(res, "standard_error"), 5)
    testthat::expect_equal(dplyr::pull(res, "df"), value_df)
    testthat::expect_equal(
      dplyr::pull(res, "upr_95"),
      3 + 5 * stats::qt(0.975, df = value_df)
    )
  }
)

testthat::test_that(
  "compute_association_continent_difference() validates its inputs",
  {
    data_valid <-
      tibble::tibble(
        measure = "speed",
        estimate = 1,
        standard_error = 1,
        df = 9
      )

    testthat::expect_error(
      compute_association_continent_difference(
        data_first = data_valid,
        data_second = dplyr::select(data_valid, -"df")
      ),
      "df"
    )
    testthat::expect_error(
      compute_association_continent_difference(
        data_first = data_valid,
        data_second = data_valid,
        level = 95
      ),
      "level"
    )
  }
)
