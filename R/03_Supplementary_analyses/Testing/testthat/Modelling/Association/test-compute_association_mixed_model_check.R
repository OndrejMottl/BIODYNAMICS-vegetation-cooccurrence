testthat::test_that(
  "compute_association_mixed_model_check() analyses the same world",
  {
    list_presence_slices <-
      withr::with_seed(
        seed = 900723L,
        code = base::list(
          vec_ages = base::seq(1000, 8000, by = 1000),
          list_slices = base::rep(
            base::list(
              base::list(
                mat_presence = base::matrix(
                  stats::rbinom(200L * 12L, size = 1L, prob = 0.5),
                  ncol = 12L,
                  dimnames = base::list(NULL, base::letters[1:12])
                ),
                vec_site_index = 1:200
              )
            ),
            times = 8L
          ),
          mat_position = base::matrix(
            stats::runif(400L, min = 0, max = 30),
            ncol = 2L
          ),
          mat_site_group = base::cbind(
            base::rep(1:2, times = 100L),
            base::rep(2:1, times = 100L)
          ),
          vec_site_region = base::rep(1:4, each = 50L)
        )
      )

    list_presence_slices[["mat_position_flat"]] <-
      list_presence_slices[["mat_position"]]

    list_world <-
      base::list(
        change_rate = 0.1,
        spatial_share = 0,
        spatial_range = 500,
        persistence = 15000,
        loading_strength = 1,
        n_factors = 3L,
        n_sites_truth = 200L
      )

    res <-
      compute_association_mixed_model_check(
        list_presence_slices = list_presence_slices,
        seed = 5L,
        list_world = list_world,
        min_lag = 2000
      )

    testthat::expect_identical(
      dplyr::pull(res, "model_id"),
      base::c("curve", "slice_effects", "slice_effects_time")
    )
    testthat::expect_identical(
      base::unique(dplyr::pull(res, "seed")),
      5L
    )

    # The curve must give the speed of the interval check for this seed,
    #   whatever the number of sites that define the truth.
    list_world[["n_sites_truth"]] <- 1000L

    data_interval_check <-
      compute_association_interval_check(
        list_presence_slices = list_presence_slices,
        seed = 5L,
        list_world = list_world,
        list_measures = base::list(
          lag_retained = 3000,
          min_lag = 2000,
          age_boundary = 4000
        )
      )

    testthat::expect_equal(
      dplyr::filter(res, .data[["model_id"]] == "curve") |>
        dplyr::pull("estimate"),
      dplyr::filter(
        data_interval_check,
        .data[["measure"]] == "speed"
      ) |>
        dplyr::pull("estimate"),
      tolerance = 1e-6
    )
  }
)

testthat::test_that(
  "compute_association_mixed_model_check() validates its inputs",
  {
    testthat::expect_error(
      compute_association_mixed_model_check(
        list_presence_slices = base::list(vec_ages = 1),
        seed = 1L,
        list_world = base::list()
      ),
      "site groups"
    )
    testthat::expect_error(
      compute_association_mixed_model_check(
        list_presence_slices = base::list(
          vec_ages = 1,
          mat_site_group = 1,
          mat_position = 1
        ),
        seed = 1L,
        list_world = base::list(),
        min_n_minority = 0
      ),
      "min_n_minority"
    )
  }
)
