testthat::test_that(
  "build_association_unchanged_check_design() uses the divisions in turn",
  {
    list_fixture <-
      build_association_site_group_fixture()

    data_design <-
      build_association_site_group_design(
        data_source_records = list_fixture[["data_source_records"]],
        list_config = list_fixture[["list_config"]]
      ) |>
      dplyr::filter(.data[["split_type"]] == "sites")

    res <-
      build_association_unchanged_check_design(
        data_design = data_design,
        n_data_sets = 3L,
        vec_seed_offsets = base::c(europe = 100L, america = 200L)
      )

    # 3 data sets x 6 slices x 2 groups.
    testthat::expect_identical(base::nrow(res), 36L)
    testthat::expect_identical(
      base::anyDuplicated(dplyr::pull(res, "replicate_id")),
      0L
    )
    testthat::expect_true(
      base::all(base::is.na(dplyr::pull(res, "region_left_out")))
    )

    data_sets <-
      res |>
      dplyr::distinct(
        .data[["continent_id"]],
        .data[["data_set"]],
        .data[["division"]],
        .data[["seed_data_set"]]
      ) |>
      dplyr::filter(.data[["continent_id"]] == "america") |>
      dplyr::arrange(.data[["data_set"]])

    testthat::expect_equal(
      dplyr::pull(data_sets, "division"),
      base::c(1, 2, 1)
    )
    testthat::expect_identical(
      dplyr::pull(data_sets, "seed_data_set"),
      201:203
    )
  }
)

testthat::test_that(
  "build_association_unchanged_check_design() validates its inputs",
  {
    list_fixture <-
      build_association_site_group_fixture()

    data_design <-
      build_association_site_group_design(
        data_source_records = list_fixture[["data_source_records"]],
        list_config = list_fixture[["list_config"]]
      )

    testthat::expect_error(
      build_association_unchanged_check_design(
        data_design = data_design,
        n_data_sets = 3L,
        vec_seed_offsets = base::c(europe = 1L, america = 2L)
      ),
      "one split type"
    )
    testthat::expect_error(
      build_association_unchanged_check_design(
        data_design = dplyr::filter(
          data_design,
          .data[["split_type"]] == "sites"
        ),
        n_data_sets = 3L,
        vec_seed_offsets = base::c(europe = 1L)
      ),
      "every continent"
    )
  }
)
