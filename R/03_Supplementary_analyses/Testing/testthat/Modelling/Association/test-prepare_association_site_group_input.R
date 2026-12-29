testthat::test_that(
  "prepare_association_site_group_input() keeps samples in step",
  {
    data_model_input <-
      build_association_replicate_store_fixture() |>
      purrr::chuck("data_model_input_timeslice_6000")

    data_model_input[["data_community_to_fit"]][, "taxon_01"] <- 1L
    data_model_input[["data_community_to_fit"]][1:6, "taxon_02"] <- 0L

    vec_sample_index <-
      base::c(1L, 2L, 4L, 5L, 6L)

    res <-
      prepare_association_site_group_input(
        data_model_input = data_model_input,
        vec_sample_index = vec_sample_index
      )

    testthat::expect_named(res, base::names(data_model_input))
    testthat::expect_identical(
      base::rownames(res[["data_community_to_fit"]]),
      base::rownames(data_model_input[["data_community_to_fit"]])[
        vec_sample_index
      ]
    )
    testthat::expect_identical(
      res[["data_abiotic_to_fit"]],
      data_model_input[["data_abiotic_to_fit"]][
        vec_sample_index, ,
        drop = FALSE
      ]
    )
    testthat::expect_identical(
      res[["data_spatial_to_fit"]],
      data_model_input[["data_spatial_to_fit"]][
        vec_sample_index, ,
        drop = FALSE
      ]
    )

    # One taxon is present in all kept samples, one in none.
    testthat::expect_false(
      base::any(
        base::c("taxon_01", "taxon_02") %in%
          base::colnames(res[["data_community_to_fit"]])
      )
    )
    vec_prevalence <-
      base::colMeans(res[["data_community_to_fit"]])

    testthat::expect_true(
      base::all(vec_prevalence > 0 & vec_prevalence < 1)
    )
  }
)

testthat::test_that(
  "prepare_association_site_group_input() replaces the community",
  {
    data_model_input <-
      build_association_replicate_store_fixture() |>
      purrr::chuck("data_model_input_timeslice_6000")

    mat_invented <-
      1L - purrr::chuck(data_model_input, "data_community_to_fit")

    res <-
      prepare_association_site_group_input(
        data_model_input = data_model_input,
        vec_sample_index = 1:12,
        mat_community = mat_invented
      )

    vec_taxa <-
      base::colnames(res[["data_community_to_fit"]])

    testthat::expect_identical(
      res[["data_community_to_fit"]],
      mat_invented[, vec_taxa]
    )
  }
)

testthat::test_that(
  "prepare_association_site_group_input() validates its inputs",
  {
    data_model_input <-
      build_association_replicate_store_fixture() |>
      purrr::chuck("data_model_input_timeslice_6000")

    testthat::expect_error(
      prepare_association_site_group_input(
        data_model_input = data_model_input[-1L],
        vec_sample_index = 1:3
      ),
      "data_community_to_fit"
    )
    testthat::expect_error(
      prepare_association_site_group_input(
        data_model_input = data_model_input,
        vec_sample_index = base::c(1, 1)
      ),
      "unique rows"
    )
    testthat::expect_error(
      prepare_association_site_group_input(
        data_model_input = data_model_input,
        vec_sample_index = 1:13
      ),
      "unique rows"
    )
    testthat::expect_error(
      prepare_association_site_group_input(
        data_model_input = data_model_input,
        vec_sample_index = 1:3,
        mat_community = base::matrix(0, nrow = 2L, ncol = 2L)
      ),
      "presence/absence matrix"
    )
    testthat::expect_error(
      prepare_association_site_group_input(
        data_model_input = data_model_input,
        vec_sample_index = 1L
      ),
      "Fewer than two taxa"
    )
  }
)
