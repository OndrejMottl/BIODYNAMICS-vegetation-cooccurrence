testthat::test_that(
  "prepare_association_replicate_input() keeps the input without a fraction",
  {
    data_model_input <-
      build_association_replicate_store_fixture()[[
        "data_model_input_timeslice_6000"
      ]]

    res <-
      prepare_association_replicate_input(
        data_model_input = data_model_input,
        subset_fraction = NA_real_,
        subset_seed = NA_integer_
      )

    testthat::expect_identical(res, data_model_input)
  }
)

testthat::test_that(
  "prepare_association_replicate_input() draws a reproducible taxon subset",
  {
    data_model_input <-
      build_association_replicate_store_fixture()[[
        "data_model_input_timeslice_6000"
      ]]

    res <-
      prepare_association_replicate_input(
        data_model_input = data_model_input,
        subset_fraction = 0.75,
        subset_seed = 900723L,
        min_n_taxa = 5L
      )

    res_again <-
      prepare_association_replicate_input(
        data_model_input = data_model_input,
        subset_fraction = 0.75,
        subset_seed = 900723L,
        min_n_taxa = 5L
      )

    mat_community <-
      purrr::chuck(res, "data_community_to_fit")

    vec_taxa_all <-
      base::colnames(data_model_input[["data_community_to_fit"]])

    # 0.75 x 12 taxa = 9 taxa, kept in their original column order
    testthat::expect_equal(base::ncol(mat_community), 9L)
    testthat::expect_true(
      base::all(base::colnames(mat_community) %in% vec_taxa_all)
    )
    testthat::expect_equal(
      base::colnames(mat_community),
      vec_taxa_all[vec_taxa_all %in% base::colnames(mat_community)]
    )
    testthat::expect_identical(res, res_again)
    testthat::expect_identical(
      mat_community,
      data_model_input[["data_community_to_fit"]][
        ,
        base::colnames(mat_community),
        drop = FALSE
      ]
    )

    # Everything but the community is unchanged
    testthat::expect_identical(
      res[["data_abiotic_to_fit"]],
      data_model_input[["data_abiotic_to_fit"]]
    )
    testthat::expect_identical(
      res[["data_spatial_to_fit"]],
      data_model_input[["data_spatial_to_fit"]]
    )
  }
)

testthat::test_that(
  "prepare_association_replicate_input() leaves the random state unchanged",
  {
    data_model_input <-
      build_association_replicate_store_fixture()[[
        "data_model_input_timeslice_6000"
      ]]

    base::set.seed(900723)
    value_expected <-
      stats::runif(1L)

    base::set.seed(900723)
    res <-
      prepare_association_replicate_input(
        data_model_input = data_model_input,
        subset_fraction = 0.5,
        subset_seed = 11L,
        min_n_taxa = 5L
      )
    value_after <-
      stats::runif(1L)

    testthat::expect_equal(value_after, value_expected)
  }
)

testthat::test_that(
  "prepare_association_replicate_input() rejects too small subsets",
  {
    data_model_input <-
      build_association_replicate_store_fixture()[[
        "data_model_input_timeslice_6000"
      ]]

    # 0.5 x 12 taxa = 6 taxa, below the minimum of 10
    testthat::expect_error(
      prepare_association_replicate_input(
        data_model_input = data_model_input,
        subset_fraction = 0.5,
        subset_seed = 11L,
        min_n_taxa = 10L
      ),
      regexp = "taxa"
    )

    testthat::expect_error(
      prepare_association_replicate_input(
        data_model_input = data_model_input,
        subset_fraction = 0.5,
        subset_seed = NA_integer_,
        min_n_taxa = 5L
      ),
      regexp = "subset_seed"
    )
  }
)
