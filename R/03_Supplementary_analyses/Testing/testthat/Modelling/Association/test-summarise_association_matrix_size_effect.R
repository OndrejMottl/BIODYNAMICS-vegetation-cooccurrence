testthat::test_that(
  "summarise_association_matrix_size_effect() applies the 0.05 rule",
  {
    data_subset_similarity <-
      tibble::tibble(
        source_model_id = "m1",
        subset_record_id = base::rep(
          base::c("m1__subset_050_21", "m1__subset_075_31"),
          each = 4L
        ),
        subset_fraction = base::rep(base::c(0.5, 0.75), each = 4L),
        n_retained_taxa = base::rep(base::c(6L, 9L), each = 4L),
        comparison_type = base::rep(
          base::c(
            "subset_vs_seed",
            "subset_vs_seed",
            "seed_vs_seed_retained",
            "seed_vs_seed_retained"
          ),
          times = 2L
        ),
        method = "union_zero",
        similarity = base::c(
          0.70, 0.72, 0.80, 0.82,
          0.78, 0.80, 0.80, 0.84
        )
      )

    res <-
      summarise_association_matrix_size_effect(
        data_subset_similarity = data_subset_similarity,
        tolerance = 0.05
      )

    testthat::expect_equal(base::nrow(res), 2L)
    testthat::expect_equal(
      dplyr::pull(res, "subset_fraction"),
      base::c(0.5, 0.75)
    )
    testthat::expect_equal(
      dplyr::pull(res, "subset_similarity_median"),
      base::c(0.71, 0.79)
    )
    testthat::expect_equal(
      dplyr::pull(res, "ceiling_retained_median"),
      base::c(0.81, 0.82)
    )
    testthat::expect_equal(
      dplyr::pull(res, "difference_from_ceiling"),
      base::c(-0.10, -0.03)
    )
    testthat::expect_equal(
      dplyr::pull(res, "flag_within_tolerance"),
      base::c(FALSE, TRUE)
    )
    testthat::expect_equal(dplyr::pull(res, "n_subset_fits"), base::c(1L, 1L))
  }
)

testthat::test_that(
  "summarise_association_matrix_size_effect() validates its inputs",
  {
    testthat::expect_error(
      summarise_association_matrix_size_effect(
        data_subset_similarity = tibble::tibble(source_model_id = "a")
      ),
      regexp = "data_subset_similarity"
    )

    testthat::expect_error(
      summarise_association_matrix_size_effect(
        data_subset_similarity = tibble::tibble(
          source_model_id = "a",
          subset_record_id = "a__subset_50_1",
          subset_fraction = 0.5,
          n_retained_taxa = 12L,
          comparison_type = "subset_vs_seed",
          method = "shared",
          similarity = 0.9
        ),
        tolerance = -0.05
      ),
      regexp = "tolerance"
    )
  }
)
