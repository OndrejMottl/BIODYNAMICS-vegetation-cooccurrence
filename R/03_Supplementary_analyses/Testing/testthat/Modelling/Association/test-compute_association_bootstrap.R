testthat::test_that(
  "compute_association_bootstrap() binds one fit per draw",
  {
    data_pairs <-
      build_association_decay_fixture()

    res <-
      compute_association_bootstrap(
        data_pairs = data_pairs,
        fit_function = ~ tibble::tibble(n_rows = base::nrow(.x)),
        n_bootstrap = 25L,
        seed = 900723L,
        verbose = FALSE
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(res, base::c("draw_index", "n_rows"))
    testthat::expect_equal(dplyr::pull(res, draw_index), 1:25)
  }
)

testthat::test_that(
  "compute_association_bootstrap() resamples models, not pairs",
  {
    data_pairs <-
      tibble::tibble(
        record_id_1 = base::c("a", "a", "b"),
        record_id_2 = base::c("b", "c", "c"),
        similarity = base::c(0.5, 0.4, 0.3)
      )

    res <-
      compute_association_bootstrap(
        data_pairs = data_pairs,
        fit_function = ~ tibble::tibble(
          n_rows = base::nrow(.x),
          n_self_pairs = base::sum(.x[["record_id_1"]] == .x[["record_id_2"]])
        ),
        n_bootstrap = 200L,
        seed = 900723L,
        verbose = FALSE
      )

    vec_n_rows <-
      dplyr::pull(res, n_rows)

    # Three models drawn with replacement give the counts (3, 0, 0),
    #   (2, 1, 0) or (1, 1, 1), so 0, 2 or 3 pairs
    testthat::expect_true(base::all(vec_n_rows %in% base::c(0L, 2L, 3L)))
    testthat::expect_true(base::all(base::c(0L, 2L, 3L) %in% vec_n_rows))
    testthat::expect_true(base::all(dplyr::pull(res, n_self_pairs) == 0L))
  }
)

testthat::test_that(
  "compute_association_bootstrap() accepts a function and its seed",
  {
    data_pairs <-
      build_association_decay_fixture()

    base::set.seed(900723)

    vec_expected <-
      stats::runif(n = 2L)

    base::set.seed(900723)

    res_first <-
      compute_association_bootstrap(
        data_pairs = data_pairs,
        fit_function = fit_association_decay,
        n_bootstrap = 5L,
        seed = 900723L,
        verbose = FALSE,
        min_separation = 2000
      )

    vec_after <-
      stats::runif(n = 2L)

    res_second <-
      compute_association_bootstrap(
        data_pairs = data_pairs,
        fit_function = ~ fit_association_decay(
          data_pairs = .x,
          min_separation = 2000
        ),
        n_bootstrap = 5L,
        seed = 900723L,
        verbose = FALSE
      )

    testthat::expect_equal(res_first, res_second)
    testthat::expect_equal(vec_after, vec_expected)
    testthat::expect_true(base::all(dplyr::pull(res_first, flag_converged)))
  }
)

testthat::test_that(
  "compute_association_bootstrap() validates its arguments",
  {
    data_pairs <-
      build_association_decay_fixture()

    testthat::expect_error(
      compute_association_bootstrap(
        data_pairs = dplyr::select(data_pairs, -"record_id_2"),
        fit_function = ~ tibble::tibble(n_rows = base::nrow(.x)),
        verbose = FALSE
      ),
      "record_id_2"
    )

    testthat::expect_error(
      compute_association_bootstrap(
        data_pairs = data_pairs,
        fit_function = ~ tibble::tibble(n_rows = base::nrow(.x)),
        n_bootstrap = 0L,
        verbose = FALSE
      ),
      "n_bootstrap"
    )
  }
)
