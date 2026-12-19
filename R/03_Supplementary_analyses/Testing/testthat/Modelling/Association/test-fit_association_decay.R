testthat::test_that(
  "fit_association_decay() recovers known half-life and floor",
  {
    data_pairs <-
      build_association_decay_fixture(
        s0 = 0.6,
        floor = 0.1,
        half_life = 2000,
        noise_sd = 0.02
      )

    res <-
      fit_association_decay(
        data_pairs = data_pairs,
        min_separation = 2000
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c("n_pairs", "s0", "floor", "half_life", "flag_converged")
    )
    testthat::expect_true(dplyr::pull(res, flag_converged))
    testthat::expect_equal(
      dplyr::pull(res, half_life),
      2000,
      tolerance = 0.1
    )
    testthat::expect_equal(dplyr::pull(res, floor), 0.1, tolerance = 0.1)
    testthat::expect_equal(dplyr::pull(res, s0), 0.6, tolerance = 0.1)
  }
)

testthat::test_that(
  "fit_association_decay() recovers a slow decay with a high floor",
  {
    data_pairs <-
      build_association_decay_fixture(
        s0 = 0.85,
        floor = 0.4,
        half_life = 6000,
        noise_sd = 0.02,
        seed = 900723L
      )

    res <-
      fit_association_decay(
        data_pairs = data_pairs,
        min_separation = 2000
      )

    testthat::expect_equal(
      dplyr::pull(res, half_life),
      6000,
      tolerance = 0.15
    )
    testthat::expect_equal(dplyr::pull(res, floor), 0.4, tolerance = 0.1)
  }
)

testthat::test_that(
  "fit_association_decay() uses only pairs at the minimum separation",
  {
    data_pairs <-
      build_association_decay_fixture()

    res <-
      fit_association_decay(
        data_pairs = data_pairs,
        min_separation = 2000
      )

    n_expected <-
      data_pairs |>
      dplyr::filter(.data[["separation"]] >= 2000) |>
      base::nrow()

    testthat::expect_equal(dplyr::pull(res, n_pairs), n_expected)

    data_pairs_with_na <-
      data_pairs |>
      dplyr::mutate(
        similarity = dplyr::if_else(
          .data[["separation"]] == 5000,
          NA_real_,
          .data[["similarity"]]
        )
      )

    res_with_na <-
      fit_association_decay(
        data_pairs = data_pairs_with_na,
        min_separation = 2000
      )

    n_missing <-
      base::sum(dplyr::pull(data_pairs, separation) == 5000)

    testthat::expect_equal(
      dplyr::pull(res_with_na, n_pairs),
      n_expected - n_missing
    )
  }
)

testthat::test_that(
  "fit_association_decay() returns NA when too few pairs remain",
  {
    data_pairs <-
      build_association_decay_fixture() |>
      dplyr::slice_head(n = 3L)

    res <-
      fit_association_decay(
        data_pairs = data_pairs,
        min_separation = 0
      )

    testthat::expect_false(dplyr::pull(res, flag_converged))
    testthat::expect_true(base::is.na(dplyr::pull(res, half_life)))
    testthat::expect_equal(dplyr::pull(res, n_pairs), 3L)
  }
)

testthat::test_that(
  "fit_association_decay() validates its arguments",
  {
    data_pairs <-
      build_association_decay_fixture()

    testthat::expect_error(
      fit_association_decay(
        data_pairs = dplyr::select(data_pairs, -"similarity"),
        min_separation = 2000
      ),
      "similarity"
    )

    testthat::expect_error(
      fit_association_decay(
        data_pairs = data_pairs,
        min_separation = -1
      ),
      "min_separation"
    )
  }
)
