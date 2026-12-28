testthat::test_that(
  "prepare_association_presence_slices() aligns sites and taxa",
  {
    list_fixture <-
      build_association_site_group_fixture()

    data_source_records <-
      list_fixture[["data_source_records"]] |>
      dplyr::mutate(
        mat_community = purrr::map2(
          .x = .data[["mat_community"]],
          .y = .data[["age"]],
          .f = ~ if (.y == 3000) .x[, -1L] else .x
        )
      )

    data_site_groups <-
      build_association_site_group_table(
        data_source_records = data_source_records,
        list_config = list_fixture[["list_config"]]
      )

    res <-
      prepare_association_presence_slices(
        data_source_records = data_source_records,
        data_site_groups = data_site_groups,
        continent_id = "europe"
      )

    testthat::expect_identical(
      res[["vec_ages"]],
      base::c(1000, 2000, 3000)
    )
    testthat::expect_identical(
      base::dim(res[["mat_site_group"]]),
      base::c(40L, 2L)
    )
    testthat::expect_length(res[["vec_site_region"]], 40L)

    # The oldest slice has 30 sites and lacks the first taxon.
    list_oldest <-
      res[["list_slices"]][[3L]]

    testthat::expect_identical(
      base::dim(list_oldest[["mat_presence"]]),
      base::c(30L, 8L)
    )
    testthat::expect_equal(
      base::sum(list_oldest[["mat_presence"]][, "taxon_a"]),
      0
    )

    # The rows still belong to the same sites.
    data_europe_oldest <-
      dplyr::filter(
        data_source_records,
        .data[["continent_id"]] == "europe",
        .data[["age"]] == 3000
      )

    data_coords_oldest <-
      dplyr::pull(data_europe_oldest, "data_site_coords")[[1L]]

    testthat::expect_equal(
      base::unname(
        res[["mat_position"]][
          list_oldest[["vec_site_index"]],
          "coord_long"
        ]
      ),
      dplyr::pull(data_coords_oldest, "coord_long")
    )
    testthat::expect_equal(
      list_oldest[["mat_presence"]][, "taxon_b"],
      base::unname(
        dplyr::pull(data_europe_oldest, "mat_community")[[1L]][, "taxon_b"]
      )
    )
  }
)

testthat::test_that(
  "prepare_association_presence_slices() stops on unknown continents",
  {
    list_fixture <-
      build_association_site_group_fixture()

    testthat::expect_error(
      prepare_association_presence_slices(
        data_source_records = list_fixture[["data_source_records"]],
        data_site_groups = build_association_site_group_table(
          data_source_records = list_fixture[["data_source_records"]],
          list_config = list_fixture[["list_config"]]
        ),
        continent_id = "asia"
      ),
      "No slices"
    )
    testthat::expect_error(
      prepare_association_presence_slices(
        data_source_records = tibble::tibble(age = 1),
        data_site_groups = tibble::tibble(),
        continent_id = "europe"
      ),
      "mat_community"
    )
  }
)
