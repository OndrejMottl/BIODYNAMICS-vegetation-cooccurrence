testthat::test_that(
  "compute_association_ridge_ceiling_correction() keeps the two kinds apart",
  {
    list_fixture <-
      build_association_ridge_ceiling_fixture()

    data_pairs <-
      purrr::chuck(list_fixture, "data_pairs")

    res <-
      compute_association_ridge_ceiling_correction(
        data_pairs = data_pairs,
        data_ceiling_unpenalised = purrr::chuck(
          list_fixture,
          "data_ceiling_unpenalised"
        ),
        data_ceiling_ridge = purrr::chuck(list_fixture, "data_ceiling_ridge")
      )

    # 9000 is interpolated between 6000 and 12000 only; the ridge slice at
    #   14000 takes its own ceiling, although its site count lies between
    #   theirs.
    value_ceiling_9000 <-
      stats::approx(
        x = base::log(base::c(240, 600)),
        y = base::c(0.7, 0.9),
        xout = base::log(380)
      )[["y"]]

    testthat::expect_equal(
      dplyr::pull(res, "ceiling_1"),
      base::c(0.9, 0.9, 0.5, value_ceiling_9000)
    )
    testthat::expect_equal(
      dplyr::pull(res, "ceiling_2"),
      base::c(value_ceiling_9000, 0.7, 0.9, 0.7)
    )
    testthat::expect_equal(
      dplyr::pull(res, "ceiling_source_1"),
      base::c("measured", "measured", "measured", "interpolated")
    )
    testthat::expect_equal(
      dplyr::pull(res, "similarity_corrected"),
      dplyr::pull(res, "similarity") /
        base::sqrt(
          dplyr::pull(res, "ceiling_1") * dplyr::pull(res, "ceiling_2")
        )
    )
    testthat::expect_identical(
      dplyr::select(res, dplyr::all_of(base::names(data_pairs))),
      data_pairs
    )
  }
)

testthat::test_that(
  "compute_association_ridge_ceiling_correction() works without ridge",
  {
    list_fixture <-
      build_association_ridge_ceiling_fixture()

    data_pairs_unpenalised <-
      purrr::chuck(list_fixture, "data_pairs") |>
      dplyr::filter(
        .data[["lambda_cov_1"]] == 0,
        .data[["lambda_cov_2"]] == 0
      )

    data_ceiling_unpenalised <-
      purrr::chuck(list_fixture, "data_ceiling_unpenalised")

    res <-
      compute_association_ridge_ceiling_correction(
        data_pairs = data_pairs_unpenalised,
        data_ceiling_unpenalised = data_ceiling_unpenalised,
        data_ceiling_ridge = purrr::chuck(
          list_fixture,
          "data_ceiling_ridge"
        ) |>
          dplyr::slice(0L)
      )

    testthat::expect_equal(
      res,
      compute_association_ceiling_correction(
        data_pairs = data_pairs_unpenalised,
        data_ceiling_slices = data_ceiling_unpenalised
      )
    )
  }
)

testthat::test_that(
  "compute_association_ridge_ceiling_correction() works with ridge only",
  {
    list_fixture <-
      build_association_ridge_ceiling_fixture()

    # Two ridge slices, both measured; no pair needs an interpolation.
    data_pairs_ridge <-
      purrr::chuck(list_fixture, "data_pairs") |>
      dplyr::slice(3L) |>
      dplyr::mutate(age_2 = 15000, lambda_cov_2 = 0.1)

    res <-
      compute_association_ridge_ceiling_correction(
        data_pairs = data_pairs_ridge,
        data_ceiling_unpenalised = purrr::chuck(
          list_fixture,
          "data_ceiling_unpenalised"
        ),
        data_ceiling_ridge = tibble::tibble(
          continent_id = "europe",
          method = "union_zero",
          age = base::c(14000, 15000),
          ceiling = base::c(0.5, 0.8)
        )
      )

    testthat::expect_equal(dplyr::pull(res, "ceiling_1"), 0.5)
    testthat::expect_equal(dplyr::pull(res, "ceiling_2"), 0.8)
    testthat::expect_identical(
      dplyr::pull(res, "ceiling_source_2"),
      "measured"
    )
    testthat::expect_equal(
      dplyr::pull(res, "similarity_corrected"),
      dplyr::pull(data_pairs_ridge, "similarity") / base::sqrt(0.5 * 0.8)
    )
  }
)

testthat::test_that(
  "compute_association_ridge_ceiling_correction() warns when verbose",
  {
    list_fixture <-
      build_association_ridge_ceiling_fixture()

    # The slice at 9000 has no converged seed pair.
    data_ceiling_missing <-
      purrr::chuck(list_fixture, "data_ceiling_unpenalised") |>
      dplyr::bind_rows(
        tibble::tibble(
          continent_id = "europe",
          method = "union_zero",
          age = 9000,
          ceiling = NA_real_
        )
      )

    testthat::expect_warning(
      compute_association_ridge_ceiling_correction(
        data_pairs = purrr::chuck(list_fixture, "data_pairs"),
        data_ceiling_unpenalised = data_ceiling_missing,
        data_ceiling_ridge = purrr::chuck(list_fixture, "data_ceiling_ridge")
      ),
      regexp = "left out"
    )
    testthat::expect_no_warning(
      compute_association_ridge_ceiling_correction(
        data_pairs = purrr::chuck(list_fixture, "data_pairs"),
        data_ceiling_unpenalised = data_ceiling_missing,
        data_ceiling_ridge = purrr::chuck(list_fixture, "data_ceiling_ridge"),
        verbose = FALSE
      )
    )
  }
)

testthat::test_that(
  "compute_association_ridge_ceiling_correction() stops without a ceiling",
  {
    list_fixture <-
      build_association_ridge_ceiling_fixture()

    data_pairs <-
      purrr::chuck(list_fixture, "data_pairs")

    data_ceiling_unpenalised <-
      purrr::chuck(list_fixture, "data_ceiling_unpenalised")

    data_ceiling_ridge <-
      purrr::chuck(list_fixture, "data_ceiling_ridge")

    # The ridge slice was not measured.
    testthat::expect_error(
      compute_association_ridge_ceiling_correction(
        data_pairs = data_pairs,
        data_ceiling_unpenalised = data_ceiling_unpenalised,
        data_ceiling_ridge = dplyr::slice(data_ceiling_ridge, 0L)
      ),
      regexp = "14000"
    )

    # Its ceiling is missing.
    testthat::expect_error(
      compute_association_ridge_ceiling_correction(
        data_pairs = data_pairs,
        data_ceiling_unpenalised = data_ceiling_unpenalised,
        data_ceiling_ridge = dplyr::mutate(
          data_ceiling_ridge,
          ceiling = NA_real_
        )
      ),
      regexp = "14000"
    )

    # A slice without a penalty that is compared with a ridge slice only.
    testthat::expect_error(
      compute_association_ridge_ceiling_correction(
        data_pairs = dplyr::bind_rows(
          data_pairs,
          data_pairs |>
            dplyr::slice(3L) |>
            dplyr::mutate(age_2 = 3000)
        ),
        data_ceiling_unpenalised = data_ceiling_unpenalised,
        data_ceiling_ridge = data_ceiling_ridge
      ),
      regexp = "3000"
    )
  }
)

testthat::test_that(
  "compute_association_ridge_ceiling_correction() validates its inputs",
  {
    list_fixture <-
      build_association_ridge_ceiling_fixture()

    data_pairs <-
      purrr::chuck(list_fixture, "data_pairs")

    data_ceiling_unpenalised <-
      purrr::chuck(list_fixture, "data_ceiling_unpenalised")

    data_ceiling_ridge <-
      purrr::chuck(list_fixture, "data_ceiling_ridge")

    testthat::expect_error(
      compute_association_ridge_ceiling_correction(
        data_pairs = dplyr::select(data_pairs, -"lambda_cov_1"),
        data_ceiling_unpenalised = data_ceiling_unpenalised,
        data_ceiling_ridge = data_ceiling_ridge
      ),
      regexp = "data_pairs"
    )

    testthat::expect_error(
      compute_association_ridge_ceiling_correction(
        data_pairs = dplyr::mutate(data_pairs, lambda_cov_1 = NA_real_),
        data_ceiling_unpenalised = data_ceiling_unpenalised,
        data_ceiling_ridge = data_ceiling_ridge
      ),
      regexp = "lambda_cov"
    )

    testthat::expect_error(
      compute_association_ridge_ceiling_correction(
        data_pairs = data_pairs,
        data_ceiling_unpenalised = dplyr::select(
          data_ceiling_unpenalised,
          -"age"
        ),
        data_ceiling_ridge = data_ceiling_ridge
      ),
      regexp = "data_ceiling_unpenalised"
    )

    testthat::expect_error(
      compute_association_ridge_ceiling_correction(
        data_pairs = data_pairs,
        data_ceiling_unpenalised = data_ceiling_unpenalised,
        data_ceiling_ridge = dplyr::select(data_ceiling_ridge, -"ceiling")
      ),
      regexp = "data_ceiling_ridge"
    )

    testthat::expect_error(
      compute_association_ridge_ceiling_correction(
        data_pairs = data_pairs,
        data_ceiling_unpenalised = data_ceiling_unpenalised,
        data_ceiling_ridge = data_ceiling_ridge,
        verbose = NA
      ),
      regexp = "verbose"
    )
  }
)
