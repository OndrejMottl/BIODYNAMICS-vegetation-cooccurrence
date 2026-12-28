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
          coord_long = base::sample(1:53),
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
  "build_association_site_regions() keeps cores of one site together",
  {
    # Many cores on a coarse grid, so that sites lie on the borders.
    data_coords <-
      withr::with_seed(
        seed = 900723L,
        code = tibble::tibble(
          dataset_name = stringr::str_c("core_", 101:160),
          coord_long = base::round(stats::runif(60L, 0, 5)),
          coord_lat = base::round(stats::runif(60L, 40, 45))
        )
      )

    data_regions <-
      build_association_site_regions(data_coords = data_coords) |>
      dplyr::left_join(
        data_coords,
        by = dplyr::join_by("dataset_name"),
        relationship = "one-to-one"
      )

    testthat::expect_identical(
      data_regions |>
        dplyr::distinct(
          .data[["coord_long"]],
          .data[["coord_lat"]],
          .data[["site_region"]]
        ) |>
        base::nrow(),
      data_coords |>
        dplyr::distinct(.data[["coord_long"]], .data[["coord_lat"]]) |>
        base::nrow()
    )
    testthat::expect_identical(
      dplyr::n_distinct(dplyr::pull(data_regions, "site_region")),
      10L
    )

    # Cores 0.36 km apart share a region only within the distance.
    data_coords_close <-
      tibble::tibble(
        dataset_name = base::letters[1:4],
        coord_long = base::c(10, 11, 11.005, 12),
        coord_lat = 50
      )

    vec_n_regions <-
      base::c(0, 1) |>
      purrr::map_int(
        .f = ~ build_association_site_regions(
          data_coords = data_coords_close,
          n_strips = 2L,
          n_regions_per_strip = 1L,
          max_distance_km = .x
        ) |>
          dplyr::slice(2:3) |>
          dplyr::pull("site_region") |>
          dplyr::n_distinct()
      )

    testthat::expect_identical(vec_n_regions, base::c(2L, 1L))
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
