testthat::test_that(
  "build_association_site_locations() joins cores with the same coordinates",
  {
    data_coords <-
      tibble::tibble(
        dataset_name = base::letters[1:5],
        coord_long = base::c(10, 20, 10, 10.001, 20),
        coord_lat = base::c(50, 50, 50, 50, 51)
      )

    res <-
      build_association_site_locations(data_coords = data_coords)

    testthat::expect_named(
      res,
      base::c(
        "dataset_name",
        "site_location",
        "location_long",
        "location_lat"
      )
    )
    testthat::expect_identical(
      dplyr::pull(res, "dataset_name"),
      base::letters[1:5]
    )
    testthat::expect_identical(
      dplyr::pull(res, "site_location"),
      base::c(1L, 2L, 1L, 3L, 4L)
    )
    # A location with distinct cores keeps its exact coordinates.
    testthat::expect_identical(
      dplyr::pull(res, "location_long"),
      dplyr::pull(data_coords, "coord_long")
    )
  }
)

testthat::test_that(
  "build_association_site_locations() joins cores within the distance",
  {
    # At 50 degrees north, 0.01 degrees of longitude are 0.715 km. The
    #   first three cores form a chain with steps of 0.715 km.
    data_coords <-
      tibble::tibble(
        dataset_name = base::letters[1:4],
        coord_long = base::c(10, 10.01, 10.02, 10.05),
        coord_lat = 50
      )

    res_narrow <-
      build_association_site_locations(
        data_coords = data_coords,
        max_distance_km = 0.7
      )

    res_wide <-
      build_association_site_locations(
        data_coords = data_coords,
        max_distance_km = 0.73
      )

    testthat::expect_identical(
      dplyr::pull(res_narrow, "site_location"),
      1:4
    )
    testthat::expect_identical(
      dplyr::pull(res_wide, "site_location"),
      base::c(1L, 1L, 1L, 2L)
    )
    testthat::expect_equal(
      dplyr::pull(res_wide, "location_long"),
      base::c(10.01, 10.01, 10.01, 10.05)
    )
  }
)

testthat::test_that(
  "build_association_site_locations() validates its inputs",
  {
    data_coords <-
      tibble::tibble(
        dataset_name = base::letters[1:3],
        coord_long = 1:3,
        coord_lat = 50
      )

    testthat::expect_error(
      build_association_site_locations(
        data_coords = dplyr::select(data_coords, -"coord_lat")
      ),
      "coord_lat"
    )
    testthat::expect_error(
      build_association_site_locations(
        data_coords = dplyr::mutate(data_coords, dataset_name = "a")
      ),
      "unique"
    )
    testthat::expect_error(
      build_association_site_locations(
        data_coords = data_coords,
        max_distance_km = -1
      ),
      "max_distance_km"
    )
  }
)
