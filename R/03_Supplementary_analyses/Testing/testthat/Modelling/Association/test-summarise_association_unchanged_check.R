testthat::test_that(
  "summarise_association_unchanged_check() applies the limits",
  {
    # The two divisions of the fixture stand for two data sets. America
    #   does not change; Europe changes by 0.3 per kyr.
    data_records <-
      build_association_change_records_fixture(
        vec_rates = base::c(europe = 0.3, america = 0),
        noise = 0.02
      ) |>
      dplyr::filter(base::is.na(.data[["region_left_out"]])) |>
      dplyr::rename(data_set = "division")

    res <-
      summarise_association_unchanged_check(
        data_records = data_records,
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000,
        max_false_speed = 0.005,
        min_false_retained = 0.97
      )

    testthat::expect_named(res, base::c("data_sets", "summary"))

    # 2 continents x 2 data sets x 7 measures.
    testthat::expect_identical(base::nrow(res[["data_sets"]]), 28L)

    data_judged <-
      res[["summary"]] |>
      dplyr::filter(
        .data[["measure"]] %in% base::c("speed", "similarity_retained")
      )

    testthat::expect_true(
      base::all(
        dplyr::pull(data_judged, "flag_passed") ==
          (dplyr::pull(data_judged, "continent_id") == "america")
      )
    )
    testthat::expect_true(
      base::all(
        base::is.na(
          res[["summary"]] |>
            dplyr::filter(.data[["measure"]] == "speed_older") |>
            dplyr::pull("flag_passed")
        )
      )
    )
    testthat::expect_true(
      base::all(
        dplyr::pull(data_judged, "lwr_95") <=
          dplyr::pull(data_judged, "estimate")
      )
    )
  }
)

testthat::test_that(
  "summarise_association_unchanged_check() validates its inputs",
  {
    testthat::expect_error(
      summarise_association_unchanged_check(
        data_records = tibble::tibble(age = 1),
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000,
        max_false_speed = 0.005,
        min_false_retained = 0.97
      ),
      "data_set"
    )
  }
)
