testthat::test_that(
  "build_association_unchanged_communities() keeps presences and taxa",
  {
    data_source_records <-
      build_association_site_group_fixture() |>
      purrr::chuck("data_source_records") |>
      dplyr::filter(.data[["continent_id"]] == "europe")

    data_slice_inputs <-
      data_source_records |>
      dplyr::mutate(
        mat_abiotic = .data[["data_site_coords"]] |>
          purrr::map(
            .f = ~ base::cbind(
              bio1 = base::as.numeric(
                base::scale(dplyr::pull(.x, "coord_lat"))
              )
            )
          ),
        vec_sites = .data[["data_site_coords"]] |>
          purrr::map(
            .f = ~ dplyr::pull(.x, "dataset_name")
          )
      )

    list_arguments <-
      base::list(
        data_slice_inputs = data_slice_inputs,
        data_coords = dplyr::pull(
          data_source_records,
          "data_site_coords"
        )[[2L]],
        seed = 900723L,
        loading_strength = 0.7,
        climate_effect = 0.5,
        n_factors = 3L,
        persistence = 15000,
        spatial_share = 0.3,
        spatial_range = 500
      )

    res <-
      rlang::exec(build_association_unchanged_communities, !!!list_arguments)

    testthat::expect_identical(
      res,
      rlang::exec(build_association_unchanged_communities, !!!list_arguments)
    )
    testthat::expect_identical(
      dplyr::pull(res, "age"),
      base::c(1000, 2000, 3000)
    )

    data_joined <-
      dplyr::inner_join(
        dplyr::select(res, "age", invented = "mat_community"),
        dplyr::select(data_slice_inputs, "age", real = "mat_community"),
        by = dplyr::join_by("age")
      )

    purrr::walk2(
      .x = dplyr::pull(data_joined, "invented"),
      .y = dplyr::pull(data_joined, "real"),
      .f = ~ {
        testthat::expect_identical(
          base::dimnames(.x),
          base::dimnames(.y)
        )
        testthat::expect_equal(base::colSums(.x), base::colSums(.y))
        testthat::expect_false(base::identical(.x, .y))
      }
    )
  }
)

testthat::test_that(
  "build_association_unchanged_communities() validates its inputs",
  {
    list_settings <-
      base::list(
        data_coords = tibble::tibble(),
        seed = 1L,
        loading_strength = 0.7,
        climate_effect = 0.5,
        n_factors = 3L,
        persistence = 15000,
        spatial_share = 0.3,
        spatial_range = 500
      )

    testthat::expect_error(
      rlang::exec(
        build_association_unchanged_communities,
        data_slice_inputs = tibble::tibble(continent_id = "europe"),
        !!!list_settings
      ),
      "mat_community"
    )
    testthat::expect_error(
      rlang::exec(
        build_association_unchanged_communities,
        data_slice_inputs = tibble::tibble(
          continent_id = base::c("europe", "america"),
          age = 1000,
          mat_community = base::list(1),
          mat_abiotic = base::list(1),
          vec_sites = base::list(1)
        ),
        !!!list_settings
      ),
      "one continent"
    )
  }
)
