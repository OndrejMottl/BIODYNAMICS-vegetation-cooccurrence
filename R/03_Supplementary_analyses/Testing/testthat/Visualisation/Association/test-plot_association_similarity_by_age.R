testthat::test_that(
  "plot_association_similarity_by_age() draws similarity and sites",
  {
    data_pairs <-
      tidyr::expand_grid(
        continent_id = base::c("europe", "america"),
        age_mean = base::c(1000, 2000, 3000),
        model_variant = base::c("published", "no_penalty")
      ) |>
      dplyr::mutate(similarity = 0.5, n_sites_min = 100)

    res <-
      plot_association_similarity_by_age(
        data_pairs = data_pairs,
        vec_variant_labels = base::c(
          published = "As published",
          no_penalty = "No penalty"
        ),
        vec_facet_labels = base::c(
          europe = "Europe",
          america = "North America"
        ),
        caption = "A caption"
      )

    testthat::expect_s3_class(res, "ggplot")
    testthat::expect_s3_class(res[["facet"]], "FacetGrid")
    testthat::expect_identical(
      ggplot2::get_labs(res)[["caption"]],
      "A caption"
    )

    # Similarity once per variant, sites once per pair.
    data_points <-
      ggplot2::layer_data(res, i = 2L)

    testthat::expect_identical(base::nrow(data_points), 18L)
    testthat::expect_identical(
      base::as.integer(base::table(dplyr::pull(data_points, "PANEL"))),
      base::c(6L, 6L, 3L, 3L)
    )
  }
)

testthat::test_that(
  "plot_association_similarity_by_age() validates its inputs",
  {
    data_pairs <-
      tibble::tibble(
        continent_id = "europe",
        age_mean = 1000,
        model_variant = "published",
        similarity = 0.5,
        n_sites_min = 100
      )

    testthat::expect_error(
      plot_association_similarity_by_age(
        data_pairs = dplyr::select(data_pairs, -"age_mean"),
        vec_variant_labels = base::c(published = "As published"),
        vec_facet_labels = base::c(europe = "Europe")
      ),
      regexp = "age_mean"
    )
    testthat::expect_error(
      plot_association_similarity_by_age(
        data_pairs = data_pairs,
        vec_variant_labels = base::c(no_penalty = "No penalty"),
        vec_facet_labels = base::c(europe = "Europe")
      ),
      regexp = "vec_variant_labels"
    )
    testthat::expect_error(
      plot_association_similarity_by_age(
        data_pairs = data_pairs,
        vec_variant_labels = base::c(published = "As published"),
        vec_facet_labels = base::c(america = "North America")
      ),
      regexp = "vec_facet_labels"
    )
    testthat::expect_error(
      plot_association_similarity_by_age(
        data_pairs = data_pairs,
        vec_variant_labels = base::c(published = "As published"),
        vec_facet_labels = base::c(europe = "Europe"),
        caption = 1
      ),
      regexp = "caption"
    )
  }
)
