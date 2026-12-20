testthat::test_that(
  "plot_association_ceiling_replicates() draws thresholds, pairs and checks",
  {
    data_replicate_pairs <-
      tibble::tibble(
        model_label = base::factor(
          base::c("Europe 6 ka", "Europe 6 ka", "Europe 6 ka", "Europe 14 ka"),
          levels = base::c("Europe 14 ka", "Europe 6 ka")
        ),
        method = "union_zero",
        pair_type = base::c(
          "seed_pair",
          "seed_pair",
          "production_check",
          "seed_pair"
        ),
        similarity = base::c(0.98, 0.99, 1, 0.2),
        covariance_penalty = base::c(
          "unpenalised",
          "unpenalised",
          "unpenalised",
          "penalised"
        )
      )

    res <-
      plot_association_ceiling_replicates(
        data_replicate_pairs = data_replicate_pairs,
        vec_band_thresholds = base::c(0.65, 0.85),
        vec_penalty_colours = base::c(
          unpenalised = "#332288",
          penalised = "#DDCC77"
        ),
        vec_method_labels = base::c(union_zero = "All taxa, absent = 0"),
        jitter_seed = 900723L
      )

    testthat::expect_s3_class(res, "ggplot")
    testthat::expect_s3_class(res[["facet"]], "FacetWrap")
    testthat::expect_equal(
      ggplot2::get_labs(res)[["x"]],
      "Similarity of residual association matrices"
    )

    data_thresholds <-
      ggplot2::layer_data(res, i = 1L)

    testthat::expect_equal(
      base::sort(data_thresholds[["xintercept"]]),
      base::c(0.65, 0.85)
    )

    data_seed_pairs <-
      ggplot2::layer_data(res, i = 2L)

    testthat::expect_equal(base::nrow(data_seed_pairs), 3L)
    testthat::expect_equal(
      base::sort(data_seed_pairs[["x"]]),
      base::c(0.2, 0.98, 0.99)
    )

    # One median per model, then one production check
    data_markers <-
      ggplot2::layer_data(res, i = 3L)

    testthat::expect_equal(base::nrow(data_markers), 3L)
    testthat::expect_equal(
      base::sort(data_markers[["x"]]),
      base::c(0.2, 0.985, 1)
    )
  }
)

testthat::test_that(
  "plot_association_ceiling_replicates() validates its inputs",
  {
    testthat::expect_error(
      plot_association_ceiling_replicates(
        data_replicate_pairs = tibble::tibble(similarity = 0.9),
        vec_band_thresholds = base::c(0.65, 0.85),
        vec_penalty_colours = base::c(unpenalised = "#332288"),
        jitter_seed = 1L
      ),
      "pair_type"
    )

    testthat::expect_error(
      plot_association_ceiling_replicates(
        data_replicate_pairs = tibble::tibble(
          model_label = "Europe 6 ka",
          method = "shared",
          pair_type = "seed_pair",
          similarity = 0.9,
          covariance_penalty = "unpenalised"
        ),
        vec_band_thresholds = base::c(0.65, 0.85),
        vec_penalty_colours = base::c(penalised = "#DDCC77"),
        jitter_seed = 1L
      ),
      "vec_penalty_colours"
    )
  }
)
