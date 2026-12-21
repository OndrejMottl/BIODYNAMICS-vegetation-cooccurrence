testthat::test_that(
  "compute_association_ceiling_correction() divides by the ceilings",
  {
    # Three slices: 6000 and 12000 measured, 9000 interpolated in
    #   log(sites), 500 beyond the measured range (held at 6000)
    data_pairs <-
      tibble::tibble(
        continent_id = "europe",
        method = "union_zero",
        age_1 = base::c(500, 6000, 6000, 9000),
        age_2 = base::c(6000, 9000, 12000, 12000),
        n_sites_1 = base::c(800, 600, 600, 380),
        n_sites_2 = base::c(600, 380, 240, 240),
        similarity = base::c(0.6, 0.5, 0.4, 0.45)
      )

    data_ceiling_slices <-
      tibble::tibble(
        continent_id = "europe",
        method = "union_zero",
        age = base::c(6000, 12000),
        ceiling = base::c(0.9, 0.7)
      )

    res <-
      compute_association_ceiling_correction(
        data_pairs = data_pairs,
        data_ceiling_slices = data_ceiling_slices
      )

    value_ceiling_9000 <-
      stats::approx(
        x = base::log(base::c(240, 600)),
        y = base::c(0.7, 0.9),
        xout = base::log(380)
      )[["y"]]

    testthat::expect_equal(
      dplyr::pull(res, "ceiling_1"),
      base::c(0.9, 0.9, 0.9, value_ceiling_9000)
    )
    testthat::expect_equal(
      dplyr::pull(res, "ceiling_2"),
      base::c(0.9, value_ceiling_9000, 0.7, 0.7)
    )
    testthat::expect_equal(
      dplyr::pull(res, "ceiling_source_1"),
      base::c("held_constant", "measured", "measured", "interpolated")
    )
    testthat::expect_equal(
      dplyr::pull(res, "similarity_corrected"),
      dplyr::pull(res, "similarity") /
        base::sqrt(
          dplyr::pull(res, "ceiling_1") * dplyr::pull(res, "ceiling_2")
        )
    )
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() keeps groups apart",
  {
    data_pairs <-
      tibble::tibble(
        continent_id = base::c("europe", "america"),
        method = "shared",
        age_1 = 6000,
        age_2 = 12000,
        n_sites_1 = base::c(600, 330),
        n_sites_2 = base::c(240, 210),
        similarity = 0.5
      )

    data_ceiling_slices <-
      tibble::tibble(
        continent_id = base::c("europe", "europe", "america", "america"),
        method = "shared",
        age = base::c(6000, 12000, 6000, 12000),
        ceiling = base::c(0.9, 0.8, 0.6, 0.5)
      )

    res <-
      compute_association_ceiling_correction(
        data_pairs = data_pairs,
        data_ceiling_slices = data_ceiling_slices
      )

    testthat::expect_equal(dplyr::pull(res, "ceiling_1"), base::c(0.9, 0.6))
    testthat::expect_equal(dplyr::pull(res, "ceiling_2"), base::c(0.8, 0.5))
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() needs a measured slice per group",
  {
    testthat::expect_error(
      compute_association_ceiling_correction(
        data_pairs = tibble::tibble(
          continent_id = "america",
          method = "shared",
          age_1 = 6000,
          age_2 = 12000,
          n_sites_1 = 330,
          n_sites_2 = 210,
          similarity = 0.5
        ),
        data_ceiling_slices = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age = 6000,
          ceiling = 0.9
        )
      ),
      regexp = "ceiling"
    )
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() warns about an unused ceiling",
  {
    data_pairs <-
      tibble::tibble(
        continent_id = "europe",
        method = "shared",
        age_1 = 6000,
        age_2 = 12000,
        n_sites_1 = 600,
        n_sites_2 = 240,
        similarity = 0.5
      )

    data_ceiling_slices <-
      tibble::tibble(
        continent_id = "europe",
        method = "shared",
        age = base::c(6000, 17000),
        ceiling = base::c(0.9, 0.8)
      )

    testthat::expect_warning(
      res <-
        compute_association_ceiling_correction(
          data_pairs = data_pairs,
          data_ceiling_slices = data_ceiling_slices
        ),
      regexp = "17000"
    )

    testthat::expect_equal(dplyr::pull(res, "ceiling_2"), 0.9)
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() validates its inputs",
  {
    testthat::expect_error(
      compute_association_ceiling_correction(
        data_pairs = tibble::tibble(continent_id = "europe"),
        data_ceiling_slices = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age = 6000,
          ceiling = 0.9
        )
      ),
      regexp = "data_pairs"
    )

    testthat::expect_error(
      compute_association_ceiling_correction(
        data_pairs = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age_1 = 6000,
          age_2 = 12000,
          n_sites_1 = 600,
          n_sites_2 = 240,
          similarity = 0.5
        ),
        data_ceiling_slices = tibble::tibble(continent_id = "europe")
      ),
      regexp = "data_ceiling_slices"
    )
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() is silent when not verbose",
  {
    testthat::expect_no_warning(
      compute_association_ceiling_correction(
        data_pairs = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age_1 = 6000,
          age_2 = 12000,
          n_sites_1 = 600,
          n_sites_2 = 240,
          similarity = 0.5
        ),
        data_ceiling_slices = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age = base::c(6000, 17000),
          ceiling = base::c(0.9, NA)
        ),
        verbose = FALSE
      )
    )
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() drops missing ceilings",
  {
    # The 9000 slice has no converged seed pair: its ceiling is
    #   missing, so it is placed between 6000 and 12000 like any other
    #   unmeasured slice
    data_pairs <-
      tibble::tibble(
        continent_id = "europe",
        method = "union_zero",
        age_1 = base::c(6000, 9000),
        age_2 = base::c(9000, 12000),
        n_sites_1 = base::c(600, 380),
        n_sites_2 = base::c(380, 240),
        similarity = 0.5
      )

    data_ceiling_slices <-
      tibble::tibble(
        continent_id = "europe",
        method = "union_zero",
        age = base::c(6000, 9000, 12000),
        ceiling = base::c(0.9, NA, 0.7)
      )

    testthat::expect_warning(
      res <-
        compute_association_ceiling_correction(
          data_pairs = data_pairs,
          data_ceiling_slices = data_ceiling_slices
        ),
      regexp = "9000"
    )

    testthat::expect_equal(
      dplyr::pull(res, "ceiling_source_2"),
      base::c("interpolated", "measured")
    )
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() aborts on all-missing ceilings",
  {
    testthat::expect_error(
      compute_association_ceiling_correction(
        data_pairs = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age_1 = 6000,
          age_2 = 12000,
          n_sites_1 = 600,
          n_sites_2 = 240,
          similarity = 0.5
        ),
        data_ceiling_slices = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age = base::c(6000, 12000),
          ceiling = NA_real_
        ),
        verbose = FALSE
      ),
      regexp = "No measured ceiling"
    )
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() averages tied site counts",
  {
    # Two measured slices share one site count: every unmeasured slice
    #   gets their mean
    res <-
      compute_association_ceiling_correction(
        data_pairs = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age_1 = base::c(6000, 6000),
          age_2 = base::c(9000, 12000),
          n_sites_1 = 300,
          n_sites_2 = base::c(500, 300),
          similarity = 0.5
        ),
        data_ceiling_slices = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age = base::c(6000, 12000),
          ceiling = base::c(0.9, 0.7)
        )
      )

    testthat::expect_equal(dplyr::pull(res, "ceiling_2"), base::c(0.8, 0.7))
    testthat::expect_equal(
      dplyr::pull(res, "ceiling_source_2"),
      base::c("held_constant", "measured")
    )
  }
)

testthat::test_that(
  "compute_association_ceiling_correction() checks site counts and verbose",
  {
    testthat::expect_error(
      compute_association_ceiling_correction(
        data_pairs = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age_1 = base::c(6000, 6000),
          age_2 = base::c(9000, 12000),
          n_sites_1 = base::c(600, 500),
          n_sites_2 = base::c(380, 240),
          similarity = 0.5
        ),
        data_ceiling_slices = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age = 6000,
          ceiling = 0.9
        )
      ),
      regexp = "more than one site count"
    )

    testthat::expect_error(
      compute_association_ceiling_correction(
        data_pairs = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age_1 = 6000,
          age_2 = 12000,
          n_sites_1 = 600,
          n_sites_2 = 240,
          similarity = 0.5
        ),
        data_ceiling_slices = tibble::tibble(
          continent_id = "europe",
          method = "shared",
          age = 6000,
          ceiling = 0.9
        ),
        verbose = "yes"
      ),
      regexp = "verbose"
    )
  }
)
