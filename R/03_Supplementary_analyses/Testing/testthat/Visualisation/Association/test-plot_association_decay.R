testthat::test_that(
  "plot_association_decay() returns a faceted ggplot",
  {
    data_pairs <-
      tibble::tibble(
        continent_id = base::c("europe", "europe", "america", "america"),
        separation = base::c(500, 4000, 500, 4000),
        similarity = base::c(0.6, 0.3, 0.7, NA),
        covariance_penalty_class = base::c(
          "both_unpenalised",
          "mixed",
          "both_unpenalised",
          "both_penalised"
        )
      )

    data_curve <-
      tibble::tibble(
        continent_id = "europe",
        separation = base::c(0, 2000, 4000),
        similarity_fitted = base::c(0.6, 0.35, 0.225),
        lwr_95 = base::c(0.5, 0.3, 0.2),
        upr_95 = base::c(0.7, 0.4, 0.25)
      )

    data_null_by_separation <-
      tibble::tibble(
        continent_id = base::c("europe", "america"),
        separation_mid = base::c(500, 500),
        null_mean = base::c(0, 0.01),
        null_upr_95 = base::c(0.1, 0.12)
      )

    res <-
      plot_association_decay(
        data_pairs = data_pairs,
        data_curve = data_curve,
        data_null_by_separation = data_null_by_separation,
        facet_column = "continent_id",
        vec_facet_labels = base::c(
          europe = "Europe",
          america = "North America"
        ),
        separation_divisor = 1000,
        separation_label = "Lag (kyr)"
      )

    testthat::expect_s3_class(res, "ggplot")
    testthat::expect_s3_class(res[["facet"]], "FacetWrap")
    testthat::expect_equal(ggplot2::get_labs(res)[["x"]], "Lag (kyr)")

    data_built <-
      ggplot2::ggplot_build(res)

    testthat::expect_equal(
      base::nrow(ggplot2::layer_data(res, i = 3L)),
      3L
    )
    testthat::expect_true(
      base::length(data_built[["data"]]) >= 4L
    )
  }
)

testthat::test_that(
  "plot_association_decay() accepts an empty curve",
  {
    data_pairs <-
      tibble::tibble(
        continent_id = "asia",
        separation = 500,
        similarity = 0.2,
        covariance_penalty_class = "both_penalised"
      )

    res <-
      plot_association_decay(
        data_pairs = data_pairs,
        data_curve = tibble::tibble(
          continent_id = base::character(),
          separation = base::numeric(),
          similarity_fitted = base::numeric(),
          lwr_95 = base::numeric(),
          upr_95 = base::numeric()
        ),
        data_null_by_separation = tibble::tibble(
          continent_id = "asia",
          separation_mid = 500,
          null_mean = 0,
          null_upr_95 = 0.1
        ),
        facet_column = "continent_id"
      )

    testthat::expect_s3_class(res, "ggplot")
    testthat::expect_no_error(ggplot2::ggplot_build(res))
  }
)

testthat::test_that(
  "plot_association_decay() validates its inputs",
  {
    testthat::expect_error(
      plot_association_decay(
        data_pairs = tibble::tibble(separation = 1, similarity = 0.2),
        data_curve = tibble::tibble(),
        data_null_by_separation = tibble::tibble(),
        facet_column = "continent_id"
      ),
      "covariance_penalty_class"
    )
  }
)

testthat::test_that(
  "plot_association_decay() names the ridge models and adds a second curve",
  {
    data_pairs <-
      tibble::tibble(
        continent_id = "europe",
        separation = base::c(500, 4000, 8000),
        similarity = base::c(0.6, 0.3, 0.2),
        covariance_penalty_class = base::c(
          "both_unpenalised",
          "mixed",
          "both_penalised"
        )
      )

    data_curve <-
      tibble::tibble(
        continent_id = "europe",
        separation = base::c(2000, 4000),
        similarity_fitted = base::c(0.5, 0.3),
        lwr_95 = base::c(0.4, 0.2),
        upr_95 = base::c(0.6, 0.4)
      )

    data_null_by_separation <-
      tibble::tibble(
        continent_id = "europe",
        separation_mid = 500,
        null_mean = 0,
        null_upr_95 = 0.1
      )

    plot_one_curve <-
      plot_association_decay(
        data_pairs = data_pairs,
        data_curve = data_curve,
        data_null_by_separation = data_null_by_separation,
        facet_column = "continent_id"
      )

    plot_two_curves <-
      plot_association_decay(
        data_pairs = data_pairs,
        data_curve = data_curve,
        data_null_by_separation = data_null_by_separation,
        facet_column = "continent_id",
        data_curve_secondary = dplyr::mutate(
          data_curve,
          similarity_fitted = .data[["similarity_fitted"]] - 0.1
        )
      )

    testthat::expect_identical(
      base::as.character(
        ggplot2::get_guide_data(plot_one_curve, "colour")[[".label"]]
      ),
      base::c("Neither model ridge", "One model ridge", "Both models ridge")
    )
    testthat::expect_identical(
      base::length(plot_two_curves[["layers"]]),
      base::length(plot_one_curve[["layers"]]) + 1L
    )
    testthat::expect_error(
      plot_association_decay(
        data_pairs = data_pairs,
        data_curve = data_curve,
        data_null_by_separation = data_null_by_separation,
        facet_column = "continent_id",
        data_curve_secondary = dplyr::select(
          data_curve,
          -"similarity_fitted"
        )
      ),
      regexp = "data_curve_secondary"
    )
  }
)
