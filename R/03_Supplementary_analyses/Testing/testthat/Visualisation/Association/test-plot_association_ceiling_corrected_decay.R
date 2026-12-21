testthat::test_that(
  "plot_association_ceiling_corrected_decay() draws both scales and a curve",
  {
    data_pairs <-
      tibble::tibble(
        continent_id = "europe",
        separation = base::c(1000, 1000, 5000, 5000),
        similarity_scale = base::c(
          "uncorrected",
          "ceiling_corrected",
          "uncorrected",
          "ceiling_corrected"
        ),
        similarity = base::c(0.80, 0.81, 0.40, 0.41)
      )

    data_decay_curve <-
      tibble::tibble(
        continent_id = "europe",
        separation = base::c(0, 2500, 5000),
        similarity_fitted = base::c(0.82, 0.6, 0.41),
        lwr_95 = base::c(0.7, 0.5, 0.3),
        upr_95 = base::c(0.9, 0.7, 0.5)
      )

    res <-
      plot_association_ceiling_corrected_decay(
        data_pairs = data_pairs,
        data_decay_curve = data_decay_curve,
        vec_facet_labels = base::c(europe = "Europe"),
        separation_divisor = 1000,
        separation_label = "Lag between time slices (kyr)",
        similarity_label = "Similarity, all taxa, absent = 0",
        caption = "Not identifiable: Europe."
      )

    testthat::expect_s3_class(res, "ggplot")
    testthat::expect_s3_class(res[["facet"]], "FacetWrap")
    testthat::expect_equal(
      ggplot2::get_labs(res)[["y"]],
      "Similarity, all taxa, absent = 0"
    )
    testthat::expect_equal(
      ggplot2::get_labs(res)[["caption"]],
      "Not identifiable: Europe."
    )

    data_band <-
      ggplot2::layer_data(res, i = 1L)

    testthat::expect_equal(data_band[["x"]], base::c(0, 2.5, 5))

    # Both scales are told apart by shape as well as colour
    data_points <-
      ggplot2::layer_data(res, i = 2L)

    testthat::expect_equal(base::nrow(data_points), 4L)
    testthat::expect_equal(
      base::length(base::unique(data_points[["shape"]])),
      2L
    )

    data_curve <-
      ggplot2::layer_data(res, i = 3L)

    testthat::expect_equal(data_curve[["y"]], base::c(0.82, 0.6, 0.41))
  }
)

testthat::test_that(
  "plot_association_ceiling_corrected_decay() validates its inputs",
  {
    testthat::expect_error(
      plot_association_ceiling_corrected_decay(
        data_pairs = tibble::tibble(separation = 1000),
        data_decay_curve = tibble::tibble(separation = 0)
      ),
      "similarity_scale"
    )

    testthat::expect_error(
      plot_association_ceiling_corrected_decay(
        data_pairs = tibble::tibble(
          continent_id = "europe",
          separation = 1000,
          similarity_scale = "corrected",
          similarity = 0.8
        ),
        data_decay_curve = tibble::tibble(
          continent_id = "europe",
          separation = 0,
          similarity_fitted = 0.8,
          lwr_95 = 0.7,
          upr_95 = 0.9
        )
      ),
      "similarity_scale"
    )
  }
)
