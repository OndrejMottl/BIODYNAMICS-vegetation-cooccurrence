testthat::test_that(
  "plot_association_exceedance() returns bars with a chance line",
  {
    data_null_by_separation <-
      tibble::tibble(
        continent_id = base::c("europe", "europe", "america"),
        separation_lower = base::c(0, 1000, 0),
        separation_upper = base::c(1000, 2000, 1000),
        separation_mid = base::c(500, 1500, 500),
        n_pairs = base::c(10L, 8L, 12L),
        fraction_exceeding = base::c(1, 0.5, 0.75)
      )

    res <-
      plot_association_exceedance(
        data_null_by_separation = data_null_by_separation,
        facet_column = "continent_id",
        vec_facet_labels = base::c(
          europe = "Europe",
          america = "North America"
        ),
        separation_divisor = 1000,
        separation_label = "Lag (kyr)",
        chance_fraction = 0.025
      )

    testthat::expect_s3_class(res, "ggplot")
    testthat::expect_s3_class(res[["facet"]], "FacetWrap")
    testthat::expect_equal(ggplot2::get_labs(res)[["x"]], "Lag (kyr)")

    data_line <-
      ggplot2::layer_data(res, i = 1L)

    testthat::expect_equal(base::unique(data_line[["yintercept"]]), 0.025)

    data_bars <-
      ggplot2::layer_data(res, i = 2L)

    testthat::expect_equal(base::nrow(data_bars), 3L)
    testthat::expect_equal(
      base::sort(data_bars[["xmin"]]),
      base::c(0, 0, 1)
    )
  }
)

testthat::test_that(
  "plot_association_exceedance() validates its inputs",
  {
    testthat::expect_error(
      plot_association_exceedance(
        data_null_by_separation = tibble::tibble(separation_mid = 500),
        facet_column = "continent_id"
      ),
      "fraction_exceeding"
    )

    testthat::expect_error(
      plot_association_exceedance(
        data_null_by_separation = tibble::tibble(
          continent_id = "europe",
          separation_lower = 0,
          separation_upper = 1000,
          separation_mid = 500,
          n_pairs = 1L,
          fraction_exceeding = 0.5
        ),
        facet_column = "continent_id",
        chance_fraction = 2
      ),
      "chance_fraction"
    )
  }
)
