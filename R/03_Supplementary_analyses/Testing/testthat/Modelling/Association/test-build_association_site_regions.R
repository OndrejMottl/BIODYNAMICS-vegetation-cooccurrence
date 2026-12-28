testthat::test_that(
  "build_association_site_regions() gives contiguous regions",
  {
    # A grid of 4 x 4 sites, cut into 2 strips with 2 parts each.
    data_coords <-
      tidyr::expand_grid(coord_long = 1:4, coord_lat = 41:44) |>
      dplyr::mutate(dataset_name = base::letters[1:16])

    res <-
      build_association_site_regions(
        data_coords = data_coords,
        n_strips = 2L,
        n_regions_per_strip = 2L
      )

    vec_expected <-
      (dplyr::pull(data_coords, "coord_long") > 2) *
      2 +
      (dplyr::pull(data_coords, "coord_lat") > 42) +
      1

    testthat::expect_equal(dplyr::pull(res, "site_region"), vec_expected)
    testthat::expect_named(res, base::c("dataset_name", "site_region"))
  }
)

testthat::test_that(
  "build_association_site_regions() ignores the row order",
  {
    data_coords <-
      withr::with_seed(
        seed = 900723L,
        code = tibble::tibble(
          dataset_name = stringr::str_c("site_", 101:153),
          coord_long = base::round(stats::runif(53L, 0, 10)),
          coord_lat = base::round(stats::runif(53L, 40, 50))
        )
      )

    res <-
      build_association_site_regions(data_coords = data_coords)

    data_reversed <-
      dplyr::arrange(
        data_coords,
        dplyr::desc(.data[["dataset_name"]])
      )

    testthat::expect_identical(
      build_association_site_regions(data_coords = data_reversed) |>
        dplyr::arrange(.data[["dataset_name"]]),
      dplyr::arrange(res, .data[["dataset_name"]])
    )

    vec_sizes <-
      base::table(dplyr::pull(res, "site_region"))

    testthat::expect_length(vec_sizes, 10L)
    testthat::expect_lte(base::diff(base::range(vec_sizes)), 1L)
  }
)

testthat::test_that(
  "build_association_site_regions() validates its inputs",
  {
    data_coords <-
      tibble::tibble(
        dataset_name = base::letters[1:4],
        coord_long = 1:4,
        coord_lat = 50
      )

    testthat::expect_error(
      build_association_site_regions(data_coords = data_coords),
      "at least one per region"
    )
    testthat::expect_error(
      build_association_site_regions(
        data_coords = data_coords,
        n_strips = 0
      ),
      "positive integers"
    )
    testthat::expect_error(
      build_association_site_regions(
        data_coords = dplyr::select(data_coords, -"dataset_name")
      ),
      "dataset_name"
    )
  }
)
