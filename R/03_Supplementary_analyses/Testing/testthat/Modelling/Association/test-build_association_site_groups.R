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
      base::all(
        purrr::map_lgl(
          .x = vec_groups,
          .f = ~ base::all(.x[base::c(1, 3, 5, 7)] !=
            .x[base::c(2, 4, 6, 8)])
        )
      )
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
      base::tapply(
        X = dplyr::pull(res, "site_group"),
        INDEX = dplyr::pull(data_coords, "index_block"),
        FUN = dplyr::n_distinct
      )

    testthat::expect_gte(base::sum(vec_n_groups == 1L), 4L)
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
  }
)
