testthat::test_that(
  "build_association_site_groups() separates neighbours",
  {
    # Four pairs of close sites, far from each other.
    data_coords <-
      tibble::tibble(
        dataset_name = base::letters[1:8],
        coord_long = base::rep(base::c(0, 10, 20, 30), each = 2L) +
          base::rep(base::c(0, 0.1), times = 4L),
        coord_lat = 50
      )

    vec_groups <-
      base::seq_len(20L) |>
      purrr::map(
        .f = ~ build_association_site_groups(
          data_coords = data_coords,
          seed = .x
        ) |>
          dplyr::pull("site_group")
      )

    # Each pair has one member in each group, whatever the seed.
    testthat::expect_true(
      vec_groups |>
        purrr::map_lgl(
          .f = ~ base::all(.x[base::c(1, 3, 5, 7)] !=
            .x[base::c(2, 4, 6, 8)])
        ) |>
        base::all()
    )
    testthat::expect_gt(base::length(base::unique(vec_groups)), 1L)
  }
)

testthat::test_that(
  "build_association_site_groups() is reproducible and complete",
  {
    data_coords <-
      withr::with_seed(
        seed = 900723L,
        code = tibble::tibble(
          dataset_name = stringr::str_c("site_", 1:41),
          coord_long = stats::runif(41L, 0, 30),
          coord_lat = stats::runif(41L, 40, 60)
        )
      )

    res <-
      build_association_site_groups(data_coords = data_coords, seed = 1L)

    testthat::expect_identical(
      res,
      build_association_site_groups(data_coords = data_coords, seed = 1L)
    )
    testthat::expect_named(res, base::c("dataset_name", "site_group"))
    testthat::expect_identical(
      dplyr::pull(res, "dataset_name"),
      dplyr::pull(data_coords, "dataset_name")
    )
    testthat::expect_true(
      base::abs(base::sum(dplyr::pull(res, "site_group") == 1L) - 20.5) < 1
    )
  }
)

testthat::test_that(
  "build_association_site_groups() keeps blocks together",
  {
    # Six tight clusters of five sites: each is one block.
    data_coords <-
      withr::with_seed(
        seed = 900723L,
        code = tibble::tibble(
          index_block = base::rep(1:6, each = 5L),
          dataset_name = stringr::str_c("site_", 1:30),
          coord_long = .data[["index_block"]] * 5 +
            stats::runif(30L, 0, 0.01),
          coord_lat = 50 + stats::runif(30L, 0, 0.01)
        )
      )

    res <-
      build_association_site_groups(
        data_coords = data_coords,
        split_type = "blocks",
        seed = 3L,
        n_blocks = 6L
      )

    testthat::expect_identical(
      base::sort(base::unique(dplyr::pull(res, "site_group"))),
      1:2
    )
    # A block that k-means did not cut lies in one group.
    vec_n_groups <-
      res |>
      dplyr::mutate(
        index_block = dplyr::pull(data_coords, "index_block")
      ) |>
      dplyr::summarise(
        n_groups = dplyr::n_distinct(.data[["site_group"]]),
        .by = "index_block"
      ) |>
      dplyr::pull("n_groups")

    testthat::expect_gte(base::sum(vec_n_groups == 1L), 4L)
  }
)

testthat::test_that(
  "build_association_site_groups() keeps cores of one site together",
  {
    # Ten sites on a line; sites 3 and 7 have several cores, one of them
    #   0.36 km away from the others (0.005 degrees at 50 degrees north).
    data_coords <-
      tibble::tibble(
        dataset_name = stringr::str_c("core_", 1:14),
        index_site = base::c(1:10, 3L, 3L, 7L, 7L),
        coord_long = .data[["index_site"]] +
          base::c(base::rep(0, 13L), 0.005),
        coord_lat = 50
      )

    data_n_groups <-
      tidyr::expand_grid(
        split_type = base::c("sites", "blocks"),
        max_distance_km = base::c(0, 1),
        seed = 1:20
      ) |>
      dplyr::mutate(
        data_groups = purrr::pmap(
          .l = base::list(
            .data[["split_type"]],
            .data[["max_distance_km"]],
            .data[["seed"]]
          ),
          .f = ~ build_association_site_groups(
            data_coords = data_coords,
            split_type = ..1,
            seed = ..3,
            n_blocks = 4L,
            max_distance_km = ..2
          )
        )
      ) |>
      tidyr::unnest("data_groups") |>
      dplyr::left_join(
        dplyr::select(data_coords, "dataset_name", "index_site"),
        by = dplyr::join_by("dataset_name"),
        relationship = "many-to-one"
      ) |>
      dplyr::summarise(
        n_groups = dplyr::n_distinct(.data[["site_group"]]),
        .by = base::c("split_type", "max_distance_km", "seed", "index_site")
      )

    # Identical coordinates always stay together.
    testthat::expect_true(
      data_n_groups |>
        dplyr::filter(.data[["index_site"]] == 3L) |>
        dplyr::pull("n_groups") |>
        base::max() ==
        1L
    )

    # The core close by stays with its site only within the distance.
    data_site_close <-
      data_n_groups |>
      dplyr::filter(
        .data[["index_site"]] == 7L,
        .data[["split_type"]] == "sites"
      ) |>
      dplyr::summarise(
        n_groups_max = base::max(.data[["n_groups"]]),
        .by = "max_distance_km"
      )

    testthat::expect_identical(
      dplyr::pull(data_site_close, "n_groups_max"),
      base::c(2L, 1L)
    )
  }
)

testthat::test_that(
  "build_association_site_groups() validates its inputs",
  {
    data_coords <-
      tibble::tibble(
        dataset_name = base::letters[1:4],
        coord_long = 1:4,
        coord_lat = 50
      )

    testthat::expect_error(
      build_association_site_groups(
        data_coords = dplyr::select(data_coords, -"coord_lat"),
        seed = 1L
      ),
      "coord_lat"
    )
    testthat::expect_error(
      build_association_site_groups(
        data_coords = dplyr::mutate(data_coords, dataset_name = "a"),
        seed = 1L
      ),
      "unique sites"
    )
    testthat::expect_error(
      build_association_site_groups(data_coords = data_coords, seed = NA),
      "seed"
    )
    testthat::expect_error(
      build_association_site_groups(
        data_coords = data_coords,
        split_type = "blocks",
        seed = 1L,
        n_blocks = 4L
      ),
      "n_blocks"
    )
    testthat::expect_error(
      build_association_site_groups(
        data_coords = dplyr::mutate(data_coords, coord_long = 1),
        seed = 1L
      ),
      "two or more locations"
    )
  }
)
