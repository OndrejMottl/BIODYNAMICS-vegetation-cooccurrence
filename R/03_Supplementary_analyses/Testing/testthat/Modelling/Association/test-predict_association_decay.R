testthat::test_that(
  "predict_association_decay() evaluates the curve and its band",
  {
    data_decay_fit <-
      tibble::tibble(
        n_pairs = 10L,
        s0 = 0.6,
        floor = 0.1,
        half_life = 2000,
        flag_converged = TRUE
      )

    data_decay_bootstrap <-
      tibble::tibble(
        draw_index = 1:3,
        n_pairs = 10L,
        s0 = base::c(0.5, 0.6, 0.7),
        floor = base::c(0.1, 0.1, 0.1),
        half_life = base::c(2000, 2000, 2000),
        flag_converged = TRUE
      )

    res <-
      predict_association_decay(
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_bootstrap,
        vec_separation = base::c(0, 2000, 4000)
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c("separation", "similarity_fitted", "lwr_95", "upr_95")
    )
    testthat::expect_equal(
      dplyr::pull(res, similarity_fitted),
      base::c(0.6, 0.35, 0.225),
      tolerance = 1e-8
    )
    testthat::expect_equal(
      dplyr::pull(res, lwr_95)[[1]],
      stats::quantile(
        base::c(0.5, 0.6, 0.7),
        probs = 0.025,
        names = FALSE
      ),
      tolerance = 1e-8
    )
    testthat::expect_true(
      base::all(dplyr::pull(res, lwr_95) <= dplyr::pull(res, upr_95))
    )
  }
)

testthat::test_that(
  "predict_association_decay() gives NA for failed fits",
  {
    data_decay_fit <-
      tibble::tibble(
        n_pairs = 2L,
        s0 = NA_real_,
        floor = NA_real_,
        half_life = NA_real_,
        flag_converged = FALSE
      )

    res <-
      predict_association_decay(
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = dplyr::mutate(data_decay_fit, draw_index = 1L),
        vec_separation = base::c(0, 1000)
      )

    testthat::expect_equal(base::nrow(res), 2L)
    testthat::expect_true(
      base::all(base::is.na(dplyr::pull(res, similarity_fitted)))
    )
    testthat::expect_true(base::all(base::is.na(dplyr::pull(res, lwr_95))))
  }
)

testthat::test_that(
  "predict_association_decay() validates its arguments",
  {
    data_decay_fit <-
      tibble::tibble(
        n_pairs = 10L,
        s0 = 0.6,
        floor = 0.1,
        half_life = 2000,
        flag_converged = TRUE
      )

    testthat::expect_error(
      predict_association_decay(
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_fit,
        vec_separation = -1
      ),
      "vec_separation"
    )

    testthat::expect_error(
      predict_association_decay(
        data_decay_fit = dplyr::select(data_decay_fit, -"floor"),
        data_decay_bootstrap = data_decay_fit,
        vec_separation = 0
      ),
      "floor"
    )
  }
)
