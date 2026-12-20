testthat::test_that(
  "compute_association_pair_similarity() adds the similarity columns",
  {
    data_records <-
      build_association_records_fixture()

    data_pairs <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age",
        min_shared_taxa = 11L
      )

    res <-
      compute_association_pair_similarity(
        data_pairs = data_pairs,
        data_records = data_records,
        method = "union_zero",
        min_shared_taxa = 11L,
        n_permutations = 19L,
        verbose = FALSE
      )

    testthat::expect_equal(base::nrow(res), base::nrow(data_pairs))
    testthat::expect_equal(
      base::colnames(res),
      base::c(
        base::colnames(data_pairs),
        "method",
        "similarity",
        "null_mean",
        "null_upr_95",
        "n_permutations",
        "flag_exceeds_null"
      )
    )
    testthat::expect_true(
      base::all(dplyr::pull(res, method) == "union_zero")
    )
  }
)

testthat::test_that(
  "compute_association_pair_similarity() matches the pair functions",
  {
    data_records <-
      build_association_records_fixture()

    data_pairs <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age",
        min_shared_taxa = 10L
      )

    res <-
      compute_association_pair_similarity(
        data_pairs = data_pairs,
        data_records = data_records,
        method = "shared",
        min_shared_taxa = 10L,
        n_permutations = 19L,
        seed = 900723L,
        verbose = FALSE
      )

    list_matrices <-
      data_records |>
      dplyr::select("record_id", "mat_residual_correlation") |>
      tibble::deframe()

    value_expected <-
      compute_association_similarity(
        mat_correlation_1 = purrr::chuck(list_matrices, "eu_0"),
        mat_correlation_2 = purrr::chuck(list_matrices, "eu_1000"),
        method = "shared",
        min_shared_taxa = 10L
      )

    data_null_expected <-
      compute_association_similarity_null(
        mat_correlation_1 = purrr::chuck(list_matrices, "eu_0"),
        mat_correlation_2 = purrr::chuck(list_matrices, "eu_1000"),
        method = "shared",
        min_shared_taxa = 10L,
        n_permutations = 19L,
        seed = 900724L
      )

    data_res_pair <-
      res |>
      dplyr::filter(.data[["pair_id"]] == "eu_0__eu_1000")

    testthat::expect_equal(
      dplyr::pull(data_res_pair, similarity),
      value_expected
    )
    testthat::expect_equal(
      dplyr::pull(data_res_pair, null_upr_95),
      dplyr::pull(data_null_expected, null_upr_95)
    )
    testthat::expect_equal(
      dplyr::pull(res, flag_exceeds_null),
      dplyr::pull(res, similarity) > dplyr::pull(res, null_upr_95)
    )
  }
)

testthat::test_that(
  "compute_association_pair_similarity() gives NA to non-comparable pairs",
  {
    data_records <-
      build_association_records_fixture()

    data_pairs <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age",
        min_shared_taxa = 11L
      )

    res <-
      compute_association_pair_similarity(
        data_pairs = data_pairs,
        data_records = data_records,
        method = "union_zero",
        min_shared_taxa = 11L,
        n_permutations = 9L,
        verbose = FALSE
      )

    data_not_comparable <-
      res |>
      dplyr::filter(!.data[["flag_comparable"]])

    testthat::expect_equal(base::nrow(data_not_comparable), 1L)
    testthat::expect_true(
      base::is.na(dplyr::pull(data_not_comparable, similarity))
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(data_not_comparable, flag_exceeds_null))
    )
    testthat::expect_false(
      base::anyNA(
        res |>
          dplyr::filter(.data[["flag_comparable"]]) |>
          dplyr::pull(similarity)
      )
    )
  }
)

testthat::test_that(
  "compute_association_pair_similarity() results do not depend on subset",
  {
    data_records <-
      build_association_records_fixture()

    data_pairs <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age",
        min_shared_taxa = 10L
      )

    res_all <-
      compute_association_pair_similarity(
        data_pairs = data_pairs,
        data_records = data_records,
        method = "rarefied",
        min_shared_taxa = 10L,
        n_rarefied_taxa = 8L,
        n_rarefied_subsets = 5L,
        n_permutations = 9L,
        verbose = FALSE
      )

    res_last <-
      compute_association_pair_similarity(
        data_pairs = dplyr::slice_tail(data_pairs, n = 1L),
        data_records = data_records,
        method = "rarefied",
        min_shared_taxa = 10L,
        n_rarefied_taxa = 8L,
        n_rarefied_subsets = 5L,
        n_permutations = 9L,
        verbose = FALSE
      )

    testthat::expect_equal(
      dplyr::slice_tail(res_all, n = 1L),
      res_last
    )
  }
)

testthat::test_that(
  "compute_association_pair_similarity() validates its inputs",
  {
    data_records <-
      build_association_records_fixture()

    data_pairs <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age"
      )

    testthat::expect_error(
      compute_association_pair_similarity(
        data_pairs = data_pairs,
        data_records = dplyr::filter(
          data_records,
          .data[["record_id"]] != "eu_0"
        ),
        method = "union_zero",
        n_permutations = 9L,
        verbose = FALSE
      ),
      "eu_0"
    )

    testthat::expect_error(
      compute_association_pair_similarity(
        data_pairs = dplyr::select(data_pairs, -"pair_index"),
        data_records = data_records,
        method = "union_zero",
        n_permutations = 9L,
        verbose = FALSE
      ),
      "pair_index"
    )
  }
)
