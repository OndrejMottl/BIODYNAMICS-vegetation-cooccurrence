testthat::test_that(
  "build_association_site_group_table() divides every continent",
  {
    list_fixture <-
      build_association_site_group_fixture()

    res <-
      build_association_site_group_table(
        data_source_records = list_fixture[["data_source_records"]],
        list_config = list_fixture[["list_config"]]
      )

    # 2 continents x (2 + 1) divisions x 40 sites.
    testthat::expect_identical(base::nrow(res), 240L)
    testthat::expect_named(
      res,
      base::c(
        "continent_id",
        "split_type",
        "division",
        "dataset_name",
        "coord_long",
        "coord_lat",
        "site_group",
        "site_region"
      )
    )
    testthat::expect_false(base::anyNA(res))

    # A site has one region in all divisions.
    testthat::expect_identical(
      base::nrow(
        dplyr::distinct(
          res,
          .data[["dataset_name"]],
          .data[["site_region"]]
        )
      ),
      80L
    )

    # The two divisions of single sites differ.
    data_wide <-
      res |>
      dplyr::filter(.data[["split_type"]] == "sites") |>
      tidyr::pivot_wider(
        id_cols = "dataset_name",
        names_from = "division",
        values_from = "site_group"
      )

    testthat::expect_false(
      base::identical(
        dplyr::pull(data_wide, "1"),
        dplyr::pull(data_wide, "2")
      )
    )
  }
)

testthat::test_that(
  "build_association_site_group_table() takes sites from the youngest slice",
  {
    list_fixture <-
      build_association_site_group_fixture()

    res <-
      build_association_site_group_table(
        data_source_records = list_fixture[["data_source_records"]],
        list_config = list_fixture[["list_config"]]
      ) |>
      dplyr::filter(
        .data[["continent_id"]] == "europe",
        .data[["split_type"]] == "sites",
        .data[["division"]] == 1L
      )

    data_coords_youngest <-
      list_fixture[["data_source_records"]] |>
      dplyr::filter(
        .data[["continent_id"]] == "europe",
        .data[["age"]] == 1000
      ) |>
      dplyr::pull("data_site_coords") |>
      purrr::chuck(1L)

    testthat::expect_identical(
      dplyr::select(res, "dataset_name", "site_group"),
      build_association_site_groups(
        data_coords = data_coords_youngest,
        seed = 1L
      )
    )
  }
)

testthat::test_that(
  "build_association_site_group_table() stops on missing slices",
  {
    list_fixture <-
      build_association_site_group_fixture()

    testthat::expect_error(
      build_association_site_group_table(
        data_source_records = dplyr::slice(
          list_fixture[["data_source_records"]],
          -1L
        ),
        list_config = list_fixture[["list_config"]]
      ),
      "one model per slice"
    )
    testthat::expect_error(
      build_association_site_group_table(
        data_source_records = list_fixture[["data_source_records"]],
        list_config = base::list(ages = 1000)
      ),
      "list_config"
    )
  }
)
