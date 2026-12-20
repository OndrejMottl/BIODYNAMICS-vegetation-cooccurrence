testthat::test_that(
  "compute_association_similarity() gives 1 for identical matrices",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12])
      )

    vec_res <-
      base::c("union_zero", "shared", "rarefied") |>
      rlang::set_names() |>
      purrr::map_dbl(
        .f = ~ compute_association_similarity(
          mat_correlation_1 = mat_model,
          mat_correlation_2 = mat_model,
          method = .x,
          min_shared_taxa = 10L,
          n_rarefied_taxa = 6L,
          n_rarefied_subsets = 5L,
          seed = 900723L
        )
      )

    testthat::expect_equal(
      base::unname(vec_res),
      base::rep(1, 3L),
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "compute_association_similarity() gives -1 for a negated matrix",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12])
      )

    mat_negated <-
      -mat_model + 2 * base::diag(12L)

    vec_res <-
      base::c("union_zero", "shared", "rarefied") |>
      rlang::set_names() |>
      purrr::map_dbl(
        .f = ~ compute_association_similarity(
          mat_correlation_1 = mat_model,
          mat_correlation_2 = mat_negated,
          method = .x,
          min_shared_taxa = 10L,
          n_rarefied_taxa = 6L,
          n_rarefied_subsets = 5L,
          seed = 900723L
        )
      )

    testthat::expect_equal(
      base::unname(vec_res),
      base::rep(-1, 3L),
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "compute_association_similarity() union_zero is Pearson on equal sets",
  {
    vec_taxa <-
      stringr::str_c("taxon_", base::letters[1:12])

    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900723L
      )

    mat_model_2 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900724L
      )

    value_expected <-
      stats::cor(
        x = mat_model_1[base::upper.tri(mat_model_1)],
        y = mat_model_2[base::upper.tri(mat_model_2)],
        method = "pearson"
      )

    res <-
      compute_association_similarity(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "union_zero",
        min_shared_taxa = 10L
      )

    testthat::expect_equal(res, value_expected, tolerance = 1e-8)
  }
)

testthat::test_that(
  "compute_association_similarity() zeros pairs absent from a model",
  {
    mat_model_1 <-
      base::matrix(
        data = base::c(
          1, 0.5, -0.2,
          0.5, 1, 0.3,
          -0.2, 0.3, 1
        ),
        nrow = 3L,
        dimnames = base::list(
          base::c("Alnus", "Betula", "Corylus"),
          base::c("Alnus", "Betula", "Corylus")
        )
      )

    mat_model_2 <-
      base::matrix(
        data = base::c(
          1, 0.4, 0.1,
          0.4, 1, -0.6,
          0.1, -0.6, 1
        ),
        nrow = 3L,
        dimnames = base::list(
          base::c("Alnus", "Betula", "Pinus"),
          base::c("Alnus", "Betula", "Pinus")
        )
      )

    # Union pairs in the order (Al, Be), (Al, Co), (Be, Co), (Al, Pi),
    #   (Be, Pi), (Co, Pi)
    value_expected <-
      stats::cor(
        x = base::c(0.5, -0.2, 0.3, 0, 0, 0),
        y = base::c(0.4, 0, 0, 0.1, -0.6, 0)
      )

    res <-
      compute_association_similarity(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "union_zero",
        min_shared_taxa = 2L
      )

    testthat::expect_equal(res, value_expected, tolerance = 1e-8)
  }
)

testthat::test_that(
  "compute_association_similarity() shared uses ranks on shared taxa",
  {
    vec_taxa <-
      stringr::str_c("taxon_", base::letters[1:12])

    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900723L
      )

    # A monotone transformation keeps the ranks, so Spearman gives 1
    mat_model_2_core <-
      mat_model_1^3

    mat_model_2_extra <-
      build_association_matrix_fixture(
        vec_taxon_names = base::c(vec_taxa, "taxon_z"),
        seed = 900725L
      )

    mat_model_2 <-
      mat_model_2_extra

    mat_model_2[vec_taxa, vec_taxa] <- mat_model_2_core

    res <-
      compute_association_similarity(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "shared",
        min_shared_taxa = 10L
      )

    testthat::expect_equal(res, 1, tolerance = 1e-8)
  }
)

testthat::test_that(
  "compute_association_similarity() does not depend on taxon order",
  {
    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12]),
        seed = 900723L
      )

    mat_model_2 <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[3:15]),
        seed = 900724L
      )

    vec_order <-
      base::rev(base::seq_len(base::nrow(mat_model_2)))

    mat_model_2_reordered <-
      mat_model_2[vec_order, vec_order]

    vec_methods <-
      base::c("union_zero", "shared", "rarefied")

    vec_res_original <-
      vec_methods |>
      purrr::map_dbl(
        .f = ~ compute_association_similarity(
          mat_correlation_1 = mat_model_1,
          mat_correlation_2 = mat_model_2,
          method = .x,
          n_rarefied_taxa = 6L,
          n_rarefied_subsets = 5L
        )
      )

    vec_res_reordered <-
      vec_methods |>
      purrr::map_dbl(
        .f = ~ compute_association_similarity(
          mat_correlation_1 = mat_model_1,
          mat_correlation_2 = mat_model_2_reordered,
          method = .x,
          n_rarefied_taxa = 6L,
          n_rarefied_subsets = 5L
        )
      )

    testthat::expect_equal(vec_res_reordered, vec_res_original)
  }
)

testthat::test_that(
  "compute_association_similarity() rarefied is the median over subsets",
  {
    vec_taxa <-
      stringr::str_c("taxon_", base::letters[1:12])

    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900723L
      )

    mat_model_2 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900724L
      )

    list_subsets <-
      build_association_rarefied_subsets(
        vec_taxon_names_shared = vec_taxa,
        n_rarefied_taxa = 6L,
        n_rarefied_subsets = 9L,
        seed = 900723L
      )

    value_expected <-
      list_subsets |>
      purrr::map_dbl(
        .f = ~ compute_association_similarity(
          mat_correlation_1 = mat_model_1[.x, .x],
          mat_correlation_2 = mat_model_2[.x, .x],
          method = "shared",
          min_shared_taxa = 6L
        )
      ) |>
      stats::median()

    res <-
      compute_association_similarity(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "rarefied",
        min_shared_taxa = 10L,
        n_rarefied_taxa = 6L,
        n_rarefied_subsets = 9L,
        seed = 900723L
      )

    testthat::expect_equal(res, value_expected, tolerance = 1e-8)
  }
)

testthat::test_that(
  "compute_association_similarity() accepts precomputed subsets",
  {
    vec_taxa <-
      stringr::str_c("taxon_", base::letters[1:12])

    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900723L
      )

    mat_model_2 <-
      build_association_matrix_fixture(
        vec_taxon_names = vec_taxa,
        seed = 900724L
      )

    list_subsets <-
      build_association_rarefied_subsets(
        vec_taxon_names_shared = vec_taxa,
        n_rarefied_taxa = 6L,
        n_rarefied_subsets = 9L,
        seed = 900723L
      )

    res_drawn <-
      compute_association_similarity(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "rarefied",
        n_rarefied_taxa = 6L,
        n_rarefied_subsets = 9L,
        seed = 900723L
      )

    res_given <-
      compute_association_similarity(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "rarefied",
        n_rarefied_taxa = 6L,
        seed = 900723L,
        list_rarefied_subsets = list_subsets
      )

    testthat::expect_identical(res_given, res_drawn)

    testthat::expect_error(
      compute_association_similarity(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "rarefied",
        n_rarefied_taxa = 6L,
        list_rarefied_subsets = base::list(base::c("taxon_a", "taxon_z"))
      ),
      "list_rarefied_subsets"
    )
  }
)

testthat::test_that(
  "compute_association_similarity() aborts below the minimum shared taxa",
  {
    mat_model_1 <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12])
      )

    mat_model_2 <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[5:16])
      )

    testthat::expect_error(
      compute_association_similarity(
        mat_correlation_1 = mat_model_1,
        mat_correlation_2 = mat_model_2,
        method = "union_zero",
        min_shared_taxa = 10L
      ),
      "share 8 taxa"
    )
  }
)

testthat::test_that(
  "compute_association_similarity() returns NA without variance",
  {
    mat_identity <-
      base::diag(12L)

    base::dimnames(mat_identity) <-
      base::list(
        stringr::str_c("taxon_", base::letters[1:12]),
        stringr::str_c("taxon_", base::letters[1:12])
      )

    testthat::expect_no_warning(
      res <-
        compute_association_similarity(
          mat_correlation_1 = mat_identity,
          mat_correlation_2 = mat_identity,
          method = "union_zero",
          min_shared_taxa = 10L
        )
    )

    testthat::expect_identical(res, NA_real_)
  }
)

testthat::test_that(
  "compute_association_similarity() validates its arguments",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = stringr::str_c("taxon_", base::letters[1:12])
      )

    testthat::expect_error(
      compute_association_similarity(
        mat_correlation_1 = mat_model,
        mat_correlation_2 = mat_model,
        method = "kendall"
      ),
      "arg"
    )

    testthat::expect_error(
      compute_association_similarity(
        mat_correlation_1 = mat_model,
        mat_correlation_2 = mat_model,
        method = "rarefied",
        n_rarefied_taxa = NULL
      ),
      "n_rarefied_taxa"
    )

    testthat::expect_error(
      compute_association_similarity(
        mat_correlation_1 = mat_model,
        mat_correlation_2 = base::unname(mat_model),
        method = "shared"
      ),
      "mat_correlation_2"
    )

    testthat::expect_error(
      compute_association_similarity(
        mat_correlation_1 = mat_model,
        mat_correlation_2 = mat_model,
        method = "shared",
        min_shared_taxa = 0L
      ),
      "min_shared_taxa"
    )
  }
)
