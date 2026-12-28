testthat::test_that(
  "build_association_interval_check_world() changes at the given rate",
  {
    list_fixture <-
      build_association_site_group_fixture()

    list_presence_slices <-
      prepare_association_presence_slices(
        data_source_records = list_fixture[["data_source_records"]],
        data_site_groups = build_association_site_group_table(
          data_source_records = list_fixture[["data_source_records"]],
          list_config = list_fixture[["list_config"]]
        ),
        continent_id = "europe"
      )

    list_worlds <-
      base::c(unchanged = 0, changed = 3) |>
      purrr::map(
        .f = ~ build_association_interval_check_world(
          list_presence_slices = list_presence_slices,
          seed = 900723L,
          change_rate = .x,
          spatial_share = 0.3,
          spatial_range = 500,
          persistence = 15000,
          loading_strength = 1,
          n_factors = 3L,
          n_sites_truth = 3000L
        )
      )

    testthat::expect_named(
      list_worlds[["unchanged"]],
      base::c("list_slices", "mat_truth_1", "mat_truth_2")
    )

    # The invented slices have the sites and taxa of the real ones.
    testthat::expect_identical(
      base::dim(
        list_worlds[["unchanged"]][["list_slices"]][[3L]][["mat_presence"]]
      ),
      base::c(30L, 8L)
    )

    # Associations of slices 1 and 3 in two independent sets of sites.
    vec_similarity <-
      list_worlds |>
      purrr::map_dbl(
        .f = ~ stats::cor(
          .x[["mat_truth_1"]][, 1L],
          .x[["mat_truth_2"]][, 3L]
        )
      )

    testthat::expect_gt(vec_similarity[["unchanged"]], 0.95)
    testthat::expect_lt(vec_similarity[["changed"]], 0.6)
  }
)

testthat::test_that(
  "build_association_interval_check_world() validates its inputs",
  {
    testthat::expect_error(
      build_association_interval_check_world(
        list_presence_slices = base::list(),
        seed = 1L,
        change_rate = 0,
        spatial_share = 0,
        spatial_range = 500,
        persistence = 1000,
        loading_strength = 1,
        n_factors = 1L,
        n_sites_truth = 10L
      ),
      "list_presence_slices"
    )
    testthat::expect_error(
      build_association_interval_check_world(
        list_presence_slices = base::list(
          vec_ages = 1,
          list_slices = 1,
          mat_position = 1,
          mat_position_flat = 1
        ),
        seed = 1L,
        change_rate = -1,
        spatial_share = 0,
        spatial_range = 500,
        persistence = 1000,
        loading_strength = 1,
        n_factors = 1L,
        n_sites_truth = 10L
      ),
      "change_rate"
    )
  }
)
