testthat::test_that(
  "build_association_unchanged_data_set() uses one continent",
  {
    list_fixture <-
      build_association_site_group_fixture()

    data_slice_inputs <-
      list_fixture[["data_source_records"]] |>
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
          purrr::map(.f = ~ dplyr::pull(.x, "dataset_name"))
      )

    list_settings <-
      base::list(
        loading_strength = 0.7,
        climate_effect = 0.5,
        n_factors = 3L,
        persistence = 15000,
        spatial_share = 0.3,
        spatial_range = 500
      )

    res <-
      build_association_unchanged_data_set(
        data_data_set = tibble::tibble(
          continent_id = "america",
          data_set = 4L,
          seed_data_set = 900723L
        ),
        data_slice_inputs = data_slice_inputs,
        data_site_groups = build_association_site_group_table(
          data_source_records = list_fixture[["data_source_records"]],
          list_config = list_fixture[["list_config"]]
        ),
        list_settings = list_settings
      )

    data_america <-
      dplyr::filter(
        data_slice_inputs,
        .data[["continent_id"]] == "america"
      )

    data_expected <-
      rlang::exec(
        .fn = build_association_unchanged_communities,
        data_slice_inputs = data_america,
        data_coords = dplyr::pull(data_america, "data_site_coords") |>
          purrr::list_rbind() |>
          dplyr::distinct(),
        seed = 900723L,
        !!!list_settings
      )

    testthat::expect_identical(base::nrow(res), 3L)
    testthat::expect_identical(
      base::unique(dplyr::pull(res, "data_set")),
      4L
    )
    testthat::expect_equal(dplyr::select(res, -"data_set"), data_expected)
  }
)

testthat::test_that(
  "build_association_unchanged_data_set() validates its inputs",
  {
    data_data_set <-
      tibble::tibble(
        continent_id = "europe",
        data_set = 1:2,
        seed_data_set = 1:2
      )

    testthat::expect_error(
      build_association_unchanged_data_set(
        data_data_set = data_data_set,
        data_slice_inputs = tibble::tibble(),
        data_site_groups = tibble::tibble(),
        list_settings = base::list()
      ),
      "one row"
    )
    testthat::expect_error(
      build_association_unchanged_data_set(
        data_data_set = dplyr::slice(data_data_set, 1L),
        data_slice_inputs = tibble::tibble(),
        data_site_groups = tibble::tibble(),
        list_settings = "a"
      ),
      "list_settings"
    )
  }
)
