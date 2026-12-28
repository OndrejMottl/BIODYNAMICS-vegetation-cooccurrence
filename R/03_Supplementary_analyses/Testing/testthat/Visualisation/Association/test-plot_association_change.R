testthat::test_that(
  "plot_association_change() combines both panels",
  {
    data_retained <-
      tidyr::expand_grid(
        continent_id = base::c("europe", "america"),
        lag_years = base::c(1000, 2000)
      ) |>
      dplyr::mutate(estimate = 0.9, lwr_95 = 0.8, upr_95 = 1)

    data_change <-
      tidyr::expand_grid(
        continent_id = base::c("europe", "america", "difference"),
        measure = base::c("speed", "speed_older", "similarity_retained")
      ) |>
      dplyr::mutate(estimate = 0.05, lwr_95 = 0.01, upr_95 = 0.09)

    vec_continent_labels <-
      base::c(europe = "Europe", america = "North America")

    res <-
      plot_association_change(
        data_retained = data_retained,
        data_change = data_change,
        vec_measure_labels = base::c(
          speed = "1-11",
          speed_older = "6-11"
        ),
        vec_continent_labels = vec_continent_labels,
        lag_marked = 2000,
        caption = "A caption"
      )

    testthat::expect_s3_class(res, "ggplot")

    # The figure can be drawn.
    path_figure <-
      withr::local_tempfile(fileext = ".png")

    testthat::expect_no_error(
      ggplot2::ggsave(
        filename = path_figure,
        plot = res,
        width = 6,
        height = 4,
        dpi = 50
      )
    )
    testthat::expect_true(base::file.exists(path_figure))
  }
)

testthat::test_that(
  "plot_association_change() validates its inputs",
  {
    data_retained <-
      tibble::tibble(
        continent_id = "europe",
        lag_years = 1000,
        estimate = 0.9,
        lwr_95 = 0.8,
        upr_95 = 1
      )

    data_change <-
      tibble::tibble(
        continent_id = "europe",
        measure = "speed",
        estimate = 0.05,
        lwr_95 = 0.01,
        upr_95 = 0.09
      )

    testthat::expect_error(
      plot_association_change(
        data_retained = dplyr::select(data_retained, -"lag_years"),
        data_change = data_change,
        vec_measure_labels = base::c(speed = "1-11"),
        vec_continent_labels = base::c(europe = "Europe")
      ),
      "lag_years"
    )
    testthat::expect_error(
      plot_association_change(
        data_retained = data_retained,
        data_change = data_change,
        vec_measure_labels = base::c(speed_older = "6-11"),
        vec_continent_labels = base::c(europe = "Europe")
      ),
      "vec_measure_labels"
    )
    testthat::expect_error(
      plot_association_change(
        data_retained = data_retained,
        data_change = data_change,
        vec_measure_labels = base::c(speed = "1-11"),
        vec_continent_labels = base::c(america = "North America")
      ),
      "vec_continent_labels"
    )
  }
)
