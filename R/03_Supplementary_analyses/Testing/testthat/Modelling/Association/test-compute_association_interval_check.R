testthat::test_that(
  "compute_association_interval_check() returns estimates and truth",
  {
    list_presence_slices <-
      withr::with_seed(
        seed = 900723L,
        code = base::list(
          vec_ages = base::seq(1000, 6000, by = 1000),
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
            times = 6L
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

    list_arguments <-
      base::list(
        list_presence_slices = list_presence_slices,
        seed = 5L,
        list_world = base::list(
          change_rate = 0.1,
          spatial_share = 0,
          spatial_range = 500,
          persistence = 15000,
          loading_strength = 1,
          n_factors = 3L,
          n_sites_truth = 2000L
        ),
        list_measures = base::list(
          lag_retained = 3000,
          min_lag = 1000,
          age_boundary = 3000
        )
      )

    res <-
      rlang::exec(compute_association_interval_check, !!!list_arguments)

    testthat::expect_identical(
      res,
      rlang::exec(compute_association_interval_check, !!!list_arguments)
    )
    testthat::expect_identical(base::nrow(res), 7L)
    testthat::expect_true(
      base::all(
        base::c("estimate", "truth", "lwr_95", "upr_95", "seed") %in%
          base::names(res)
      )
    )
    testthat::expect_identical(
      base::unique(dplyr::pull(res, "n_regions")),
      4L
    )

    # Two very large sets of sites agree almost fully about a slice; the
    #   two real groups less.
    data_agreement <-
      dplyr::filter(res, .data[["measure"]] == "agreement_same_slice")

    testthat::expect_gt(dplyr::pull(data_agreement, "truth"), 0.95)
    testthat::expect_lt(
      dplyr::pull(data_agreement, "estimate"),
      dplyr::pull(data_agreement, "truth")
    )
    testthat::expect_gt(
      dplyr::filter(res, .data[["measure"]] == "speed") |>
        dplyr::pull("truth"),
      0
    )
  }
)

testthat::test_that(
  "compute_association_interval_check() validates its inputs",
  {
    testthat::expect_error(
      compute_association_interval_check(
        list_presence_slices = base::list(vec_ages = 1),
        seed = 1L,
        list_world = base::list(),
        list_measures = base::list()
      ),
      "site groups"
    )
    testthat::expect_error(
      compute_association_interval_check(
        list_presence_slices = base::list(
          vec_ages = 1,
          mat_site_group = 1,
          vec_site_region = 1
        ),
        seed = 1L,
        list_world = base::list(),
        list_measures = base::list(min_lag = 1)
      ),
      "lag_retained"
    )
  }
)
