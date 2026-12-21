testthat::test_that(
  "compute_association_subset_similarity() compares on the retained taxa",
  {
    vec_taxa_full <-
      stringr::str_c("taxon_", base::sprintf("%02d", base::seq_len(12L)))

    vec_taxa_subset <-
      vec_taxa_full[base::c(1L, 2L, 4L, 5L, 7L, 8L, 10L, 12L)]

    data_records <-
      tibble::tibble(
        record_id = base::c(
          "m1__seed_11",
          "m1__seed_12",
          "m1__seed_13",
          "m1__production",
          "m1__subset_075_21"
        ),
        source_model_id = "m1",
        replicate_type = base::c(
          "seed",
          "seed",
          "seed",
          "production",
          "taxon_subset"
        ),
        subset_fraction = base::c(NA, NA, NA, NA, 0.75),
        vec_taxon_names = base::list(
          vec_taxa_full,
          vec_taxa_full,
          vec_taxa_full,
          vec_taxa_full,
          vec_taxa_subset
        ),
        mat_residual_correlation = base::list(
          build_association_matrix_fixture(vec_taxa_full, seed = 900723L),
          build_association_matrix_fixture(vec_taxa_full, seed = 900724L),
          build_association_matrix_fixture(vec_taxa_full, seed = 900725L),
          build_association_matrix_fixture(vec_taxa_full, seed = 900726L),
          build_association_matrix_fixture(vec_taxa_subset, seed = 900727L)
        )
      )

    res <-
      compute_association_subset_similarity(
        data_records = data_records,
        vec_methods = base::c("union_zero", "shared"),
        min_shared_taxa = 5L
      )

    testthat::expect_s3_class(res, "tbl_df")

    # Per method: 3 subset-versus-seed comparisons and 3 seed pairs
    testthat::expect_equal(base::nrow(res), 12L)
    testthat::expect_equal(
      base::sort(base::unique(dplyr::pull(res, "comparison_type"))),
      base::c("seed_vs_seed_retained", "subset_vs_seed")
    )
    testthat::expect_false(
      base::any(
        dplyr::pull(res, "record_id_2") == "m1__production"
      )
    )
    testthat::expect_true(
      base::all(dplyr::pull(res, "n_retained_taxa") == 8L)
    )
    testthat::expect_true(
      base::all(dplyr::pull(res, "subset_fraction") == 0.75)
    )

    value_expected <-
      compute_association_similarity(
        mat_correlation_1 = data_records[["mat_residual_correlation"]][[5L]],
        mat_correlation_2 = data_records[["mat_residual_correlation"]][[1L]][
          vec_taxa_subset,
          vec_taxa_subset
        ],
        method = "union_zero",
        min_shared_taxa = 5L
      )

    value_observed <-
      res |>
      dplyr::filter(
        .data[["comparison_type"]] == "subset_vs_seed",
        .data[["method"]] == "union_zero",
        .data[["record_id_2"]] == "m1__seed_11"
      ) |>
      dplyr::pull("similarity")

    testthat::expect_equal(value_observed, value_expected)

    value_expected_retained <-
      compute_association_similarity(
        mat_correlation_1 = data_records[["mat_residual_correlation"]][[1L]][
          vec_taxa_subset,
          vec_taxa_subset
        ],
        mat_correlation_2 = data_records[["mat_residual_correlation"]][[2L]][
          vec_taxa_subset,
          vec_taxa_subset
        ],
        method = "shared",
        min_shared_taxa = 5L
      )

    value_observed_retained <-
      res |>
      dplyr::filter(
        .data[["comparison_type"]] == "seed_vs_seed_retained",
        .data[["method"]] == "shared",
        .data[["record_id_1"]] == "m1__seed_11",
        .data[["record_id_2"]] == "m1__seed_12"
      ) |>
      dplyr::pull("similarity")

    testthat::expect_equal(value_observed_retained, value_expected_retained)
  }
)

testthat::test_that(
  "compute_association_subset_similarity() keeps each model's seeds apart",
  {
    vec_taxa_m1 <-
      stringr::str_c("taxon_", base::sprintf("%02d", base::seq_len(12L)))

    vec_taxa_m2 <-
      stringr::str_c("other_", base::sprintf("%02d", base::seq_len(10L)))

    vec_taxa_subset <-
      vec_taxa_m1[base::seq_len(8L)]

    data_records <-
      tibble::tibble(
        record_id = base::c(
          "m1__seed_11",
          "m1__seed_12",
          "m2__seed_11",
          "m2__seed_12",
          "m1__subset_075_21"
        ),
        source_model_id = base::c("m1", "m1", "m2", "m2", "m1"),
        replicate_type = base::c(
          "seed",
          "seed",
          "seed",
          "seed",
          "taxon_subset"
        ),
        subset_fraction = base::c(NA, NA, NA, NA, 0.75),
        vec_taxon_names = base::list(
          vec_taxa_m1,
          vec_taxa_m1,
          vec_taxa_m2,
          vec_taxa_m2,
          vec_taxa_subset
        ),
        mat_residual_correlation = base::list(
          build_association_matrix_fixture(vec_taxa_m1, seed = 900723L),
          build_association_matrix_fixture(vec_taxa_m1, seed = 900724L),
          build_association_matrix_fixture(vec_taxa_m2, seed = 900725L),
          build_association_matrix_fixture(vec_taxa_m2, seed = 900726L),
          build_association_matrix_fixture(vec_taxa_subset, seed = 900727L)
        )
      )

    res <-
      compute_association_subset_similarity(
        data_records = data_records,
        vec_methods = "union_zero",
        min_shared_taxa = 5L
      )

    # 2 subset-versus-seed comparisons and 1 seed pair, all of model m1
    testthat::expect_equal(base::nrow(res), 3L)
    testthat::expect_true(
      base::all(
        stringr::str_starts(
          base::c(
            dplyr::pull(res, "record_id_1"),
            dplyr::pull(res, "record_id_2")
          ),
          "m1__"
        )
      )
    )
  }
)

testthat::test_that(
  "compute_association_subset_similarity() returns no rows without subsets",
  {
    vec_taxa <-
      stringr::str_c("taxon_", base::seq_len(6L))

    res <-
      compute_association_subset_similarity(
        data_records = tibble::tibble(
          record_id = base::c("m1__seed_11", "m1__seed_12"),
          source_model_id = "m1",
          replicate_type = "seed",
          subset_fraction = NA_real_,
          vec_taxon_names = base::list(vec_taxa, vec_taxa),
          mat_residual_correlation = base::list(
            build_association_matrix_fixture(vec_taxa, seed = 1L),
            build_association_matrix_fixture(vec_taxa, seed = 2L)
          )
        ),
        vec_methods = "union_zero",
        min_shared_taxa = 5L
      )

    testthat::expect_equal(base::nrow(res), 0L)
    testthat::expect_true(
      base::all(
        base::c(
          "source_model_id",
          "subset_record_id",
          "comparison_type",
          "method",
          "similarity"
        ) %in%
          base::names(res)
      )
    )
  }
)

testthat::test_that(
  "compute_association_subset_similarity() validates its inputs",
  {
    testthat::expect_error(
      compute_association_subset_similarity(
        data_records = tibble::tibble(record_id = "a__seed_1")
      ),
      regexp = "data_records"
    )

    testthat::expect_error(
      compute_association_subset_similarity(
        data_records = tibble::tibble(
          record_id = "a__seed_1",
          source_model_id = "a",
          replicate_type = "seed",
          subset_fraction = NA_real_,
          vec_taxon_names = base::list("taxon_a"),
          mat_residual_correlation = base::list(base::diag(1))
        ),
        vec_methods = "rarefied"
      ),
      regexp = "vec_methods"
    )
  }
)
