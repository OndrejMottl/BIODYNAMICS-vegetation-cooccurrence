testthat::test_that(
  "compute_association_similarity_null() returns one summary row",
  {
    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12]),
        seed = 900723L
      )

    mat_model_2 <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:14]),
        seed = 900724L
      )

    res <-
      compute_association_similarity_null(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "union_zero",
        n_permutations = 19L
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_named(
      res,
      base::c("null_mean", "null_upr_95", "n_permutations")
    )
    testthat::expect_equal(dplyr::pull(res, n_permutations), 19L)
    testthat::expect_true(
      dplyr::pull(res, null_upr_95) >= dplyr::pull(res, null_mean)
    )
  }
)

testthat::test_that(
  "compute_association_similarity_null() is centred near 0 for noise",
  {
    vec_taxa <-
      stringr::str_c("taxon_", base::sprintf("%02d", base::seq_len(25L)))

    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900725L
      )

    mat_model_2 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900726L
      )

    vec_null_means <-
      base::c("union_zero", "shared", "rarefied") |>
      rlang::set_names() |>
      purrr::map_dbl(
        .f = ~ compute_association_similarity_null(
          mat_correlation_1 = mat_model_1,
          mat_correlation_2 = mat_model_2,
          method = .x,
          n_rarefied_taxa = 15L,
          n_rarefied_subsets = 5L,
          n_permutations = 199L
        ) |>
          dplyr::pull(null_mean)
      )

    testthat::expect_true(base::all(base::abs(vec_null_means) < 0.05))
  }
)

testthat::test_that(
  "compute_association_similarity_null() is exceeded by an identical pair",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:15])
      )

    res <-
      compute_association_similarity_null(
        mat_correlation_1 = mat_model,
        mat_correlation_2 = mat_model,
        method = "shared",
        n_permutations = 99L
      )

    testthat::expect_true(dplyr::pull(res, null_upr_95) < 1)
  }
)

testthat::test_that(
  "compute_association_similarity_null() is reproducible from its seed",
  {
    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12]),
        seed = 900723L
      )

    mat_model_2 <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12]),
        seed = 900724L
      )

    base::set.seed(900723)

    vec_expected <-
      stats::runif(n = 2L)

    base::set.seed(900723)

    res_first <-
      compute_association_similarity_null(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "union_zero",
        n_permutations = 29L,
        seed = 900723L
      )

    vec_after <-
      stats::runif(n = 2L)

    res_second <-
      compute_association_similarity_null(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "union_zero",
        n_permutations = 29L,
        seed = 900723L
      )

    res_other_seed <-
      compute_association_similarity_null(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "union_zero",
        n_permutations = 29L,
        seed = 900724L
      )

    testthat::expect_identical(res_first, res_second)
    testthat::expect_false(base::identical(res_first, res_other_seed))
    testthat::expect_equal(vec_after, vec_expected)
  }
)

testthat::test_that(
  "compute_association_similarity_null() validates its arguments",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12])
      )

    testthat::expect_error(
      compute_association_similarity_null(
        mat_correlation_1 = mat_model,
        mat_correlation_2 = mat_model,
        method = "union_zero",
        n_permutations = 0L
      ),
      "n_permutations"
    )

    testthat::expect_error(
      compute_association_similarity_null(
        mat_correlation_1 = mat_model,
        mat_correlation_2 = mat_model,
        method = "union_zero",
        min_shared_taxa = 13L
      ),
      "share 12 taxa"
    )
  }
)
