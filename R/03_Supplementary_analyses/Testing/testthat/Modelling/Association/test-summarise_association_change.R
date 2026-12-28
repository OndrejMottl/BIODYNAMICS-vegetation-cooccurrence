testthat::test_that(
  "summarise_association_change() finds the faster continent",
  {
    res <-
      summarise_association_change(
        data_records = build_association_change_records_fixture(),
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000
      )

    testthat::expect_named(
      res,
      base::c("change", "retained", "pairs", "left_out")
    )

    data_speed <-
      res[["change"]] |>
      dplyr::filter(.data[["measure"]] == "speed")

    vec_speed <-
      rlang::set_names(
        dplyr::pull(data_speed, "estimate"),
        dplyr::pull(data_speed, "continent_id")
      )

    testthat::expect_gt(vec_speed[["europe"]], vec_speed[["america"]])
    testthat::expect_equal(
      vec_speed[["difference"]],
      vec_speed[["europe"]] - vec_speed[["america"]]
    )
    testthat::expect_true(
      base::all(
        dplyr::pull(data_speed, "lwr_95") <
          dplyr::pull(data_speed, "upr_95")
      )
    )

    # 2 continents x 6 lags; 28 pairs of slices each, with slice itself;
    #   3 regions x 7 measures each.
    testthat::expect_identical(base::nrow(res[["retained"]]), 12L)
    testthat::expect_identical(base::nrow(res[["pairs"]]), 56L)
    testthat::expect_identical(base::nrow(res[["left_out"]]), 42L)
  }
)

testthat::test_that(
  "summarise_association_change() leaves out rare taxa",
  {
    data_records <-
      build_association_change_records_fixture()

    res <-
      summarise_association_change(
        data_records = data_records,
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000
      )

    res_all_taxa <-
      summarise_association_change(
        data_records = data_records,
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000,
        min_n_minority = 3
      )

    # One of the ten taxa has only 3 presences or absences.
    testthat::expect_equal(
      base::unique(dplyr::pull(res[["pairs"]], "n_taxa_shared_min")),
      9
    )
    testthat::expect_equal(
      base::unique(
        dplyr::pull(res_all_taxa[["pairs"]], "n_taxa_shared_min")
      ),
      10
    )
  }
)

testthat::test_that(
  "summarise_association_change() equals a direct calculation",
  {
    data_records <-
      build_association_change_records_fixture()

    res <-
      summarise_association_change(
        data_records = data_records,
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000
      )

    vec_taxa <-
      stringr::str_c("taxon_", base::letters[1:10])

    list_matrices <-
      tidyr::expand_grid(site_group = 1:2, division = 1:2) |>
      purrr::pmap(
        .f = ~ data_records |>
          dplyr::filter(
            .data[["continent_id"]] == "europe",
            .data[["site_group"]] == ..1,
            .data[["division"]] == ..2,
            base::is.na(.data[["region_left_out"]])
          ) |>
          build_association_slice_matrix(vec_taxon_names = vec_taxa)
      )

    vec_expected <-
      compute_association_change_measures(
        mat_similarity = compute_association_slice_similarity(
          list_group_1 = list_matrices[1:2],
          list_group_2 = list_matrices[3:4]
        ),
        vec_ages = base::seq(1000, 7000, by = 1000),
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000
      )

    data_europe <-
      dplyr::filter(res[["change"]], .data[["continent_id"]] == "europe")

    testthat::expect_equal(
      rlang::set_names(
        dplyr::pull(data_europe, "estimate"),
        dplyr::pull(data_europe, "measure")
      ),
      vec_expected
    )
  }
)

testthat::test_that(
  "summarise_association_change() works without regions left out",
  {
    res <-
      build_association_change_records_fixture() |>
      dplyr::filter(base::is.na(.data[["region_left_out"]])) |>
      summarise_association_change(
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000
      )

    testthat::expect_false(
      base::anyNA(dplyr::pull(res[["change"]], "estimate"))
    )
    testthat::expect_true(
      base::all(base::is.na(dplyr::pull(res[["change"]], "lwr_95")))
    )
    testthat::expect_identical(base::nrow(res[["left_out"]]), 0L)
    testthat::expect_named(
      res[["left_out"]],
      base::c("continent_id", "region_left_out", "measure", "estimate")
    )
  }
)

testthat::test_that(
  "summarise_association_change() validates its inputs",
  {
    data_records <-
      build_association_change_records_fixture()

    testthat::expect_error(
      summarise_association_change(
        data_records = dplyr::select(data_records, -"division"),
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000
      ),
      "division"
    )
    testthat::expect_error(
      summarise_association_change(
        data_records = data_records,
        lag_retained = 3000,
        min_lag = 2000,
        age_boundary = 4000,
        vec_continents_difference = base::c("europe", "asia")
      ),
      "two continents"
    )
  }
)
