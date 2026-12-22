testthat::test_that(
  "summarise_association_nested_coverage() returns one row per transition",
  {
    list_fixture <-
      build_association_nested_coverage_fixture()

    res <-
      summarise_association_nested_coverage(
        data_records = list_fixture[["data_records"]],
        data_grid = list_fixture[["data_grid"]]
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(
        "continent_id",
        "transition",
        "n_units",
        "n_units_parent_available",
        "n_units_parent_comparable",
        "n_units_testable",
        "n_pairs_comparable",
        "n_units_parent_comparable_ratio",
        "n_units_testable_ratio",
        "n_pairs_comparable_ratio"
      )
    )
    testthat::expect_equal(base::nrow(res), 4L)
  }
)

testthat::test_that(
  "summarise_association_nested_coverage() counts local units",
  {
    list_fixture <-
      build_association_nested_coverage_fixture()

    res <-
      summarise_association_nested_coverage(
        data_records = list_fixture[["data_records"]],
        data_grid = list_fixture[["data_grid"]]
      )

    data_europe_local <-
      dplyr::filter(
        res,
        .data[["continent_id"]] == "europe",
        .data[["transition"]] == "local_to_regional"
      )

    testthat::expect_equal(
      base::unlist(
        dplyr::select(data_europe_local, -"continent_id", -"transition"),
        use.names = FALSE
      ),
      base::c(4L, 3L, 3L, 2L, 7L, 2L, 0L, 5L)
    )

    data_america_local <-
      dplyr::filter(
        res,
        .data[["continent_id"]] == "america",
        .data[["transition"]] == "local_to_regional"
      )

    testthat::expect_equal(
      base::unlist(
        dplyr::select(data_america_local, -"continent_id", -"transition"),
        use.names = FALSE
      ),
      base::c(1L, 1L, 1L, 0L, 1L, 1L, 0L, 1L)
    )
  }
)

testthat::test_that(
  "summarise_association_nested_coverage() counts regional units",
  {
    list_fixture <-
      build_association_nested_coverage_fixture()

    res <-
      summarise_association_nested_coverage(
        data_records = list_fixture[["data_records"]],
        data_grid = list_fixture[["data_grid"]]
      )

    data_europe_regional <-
      dplyr::filter(
        res,
        .data[["continent_id"]] == "europe",
        .data[["transition"]] == "regional_to_continental"
      )

    testthat::expect_equal(
      base::unlist(
        dplyr::select(data_europe_regional, -"continent_id", -"transition"),
        use.names = FALSE
      ),
      base::c(2L, 2L, 2L, 1L, 3L, 2L, 1L, 3L)
    )

    data_america_regional <-
      dplyr::filter(
        res,
        .data[["continent_id"]] == "america",
        .data[["transition"]] == "regional_to_continental"
      )

    testthat::expect_equal(
      base::unlist(
        dplyr::select(data_america_regional, -"continent_id", -"transition"),
        use.names = FALSE
      ),
      base::c(1L, 1L, 1L, 1L, 2L, 1L, 1L, 2L)
    )
  }
)

testthat::test_that(
  "summarise_association_nested_coverage() applies the thresholds",
  {
    list_fixture <-
      build_association_nested_coverage_fixture()

    res <-
      summarise_association_nested_coverage(
        data_records = list_fixture[["data_records"]],
        data_grid = list_fixture[["data_grid"]],
        min_shared_taxa = 13L,
        max_taxa_ratio = 3
      )

    data_europe_local <-
      dplyr::filter(
        res,
        .data[["continent_id"]] == "europe",
        .data[["transition"]] == "local_to_regional"
      )

    # Comparable at 13 shared taxa: eu_r001_l002 with eu_r001 (14) and
    #   eu_r003_l001 with eu_r001 (15); every ratio is within 3
    testthat::expect_equal(
      dplyr::pull(data_europe_local, "n_units_parent_comparable"),
      1L
    )
    testthat::expect_equal(
      dplyr::pull(data_europe_local, "n_units_testable"),
      0L
    )
    testthat::expect_equal(
      dplyr::pull(data_europe_local, "n_pairs_comparable"),
      2L
    )
    testthat::expect_equal(
      dplyr::pull(data_europe_local, "n_pairs_comparable_ratio"),
      2L
    )
  }
)

testthat::test_that(
  "summarise_association_nested_coverage() validates its inputs",
  {
    list_fixture <-
      build_association_nested_coverage_fixture()

    testthat::expect_error(
      summarise_association_nested_coverage(
        data_records = dplyr::select(list_fixture[["data_records"]], -"tier"),
        data_grid = list_fixture[["data_grid"]]
      ),
      regexp = "data_records"
    )

    testthat::expect_error(
      summarise_association_nested_coverage(
        data_records = list_fixture[["data_records"]],
        data_grid = dplyr::select(list_fixture[["data_grid"]], -"parent_id")
      ),
      regexp = "data_grid"
    )

    testthat::expect_error(
      summarise_association_nested_coverage(
        data_records = list_fixture[["data_records"]],
        data_grid = list_fixture[["data_grid"]],
        min_shared_taxa = 0L
      ),
      regexp = "min_shared_taxa"
    )

    testthat::expect_error(
      summarise_association_nested_coverage(
        data_records = list_fixture[["data_records"]],
        data_grid = list_fixture[["data_grid"]],
        max_taxa_ratio = 0.5
      ),
      regexp = "max_taxa_ratio"
    )

    testthat::expect_error(
      summarise_association_nested_coverage(
        data_records = dplyr::bind_rows(
          list_fixture[["data_records"]],
          dplyr::slice(list_fixture[["data_records"]], 1L)
        ),
        data_grid = list_fixture[["data_grid"]]
      ),
      regexp = "once"
    )
  }
)
