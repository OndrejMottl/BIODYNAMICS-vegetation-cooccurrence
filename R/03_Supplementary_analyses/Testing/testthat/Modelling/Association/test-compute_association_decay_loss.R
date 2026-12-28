testthat::test_that(
  "compute_association_decay_loss() gives the loss of the fitted curve",
  {
    data_pairs <-
      tibble::tibble(
        separation = base::c(1000, 2000, 6000, 12000),
        similarity = base::c(0.8, 0.7, 0.5, 0.3)
      )

    # floor 0.1, s0 0.9, half-life 4000: 0.9 at 0, 0.5 at 4000, 0.3 at 8000
    data_decay_fit <-
      tibble::tibble(
        s0 = 0.9,
        floor = 0.1,
        half_life = 4000,
        flag_converged = TRUE
      )

    data_decay_bootstrap <-
      tibble::tibble(
        s0 = base::c(0.9, 0.9, NA),
        floor = base::c(0.1, 0.5, NA),
        half_life = base::c(4000, 4000, NA),
        flag_converged = base::c(TRUE, TRUE, FALSE)
      )

    res <-
      compute_association_decay_loss(
        data_pairs = data_pairs,
        data_decay_fit = data_decay_fit,
        data_decay_bootstrap = data_decay_bootstrap,
        min_separation = 2000,
        vec_separation_window = base::c(4000, 8000)
      )

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(dplyr::pull(res, "similarity_start"), 0.5)
    testthat::expect_equal(dplyr::pull(res, "similarity_end"), 0.3)
    testthat::expect_equal(dplyr::pull(res, "loss_per_unit"), 0.05)
    testthat::expect_equal(dplyr::pull(res, "share_retained"), 0.6)

    # Losses of the two converged draws: 0.05 and 0.025 per 1000.
    testthat::expect_equal(
      dplyr::pull(res, "loss_per_unit_lwr_95"),
      0.025 + 0.025 * 0.025
    )
    testthat::expect_equal(
      dplyr::pull(res, "loss_per_unit_upr_95"),
      0.025 + 0.975 * 0.025
    )
    testthat::expect_identical(dplyr::pull(res, "n_bootstrap"), 3L)
    testthat::expect_identical(
      dplyr::pull(res, "n_bootstrap_converged"),
      2L
    )
    testthat::expect_true(dplyr::pull(res, "flag_window_in_fit"))
  }
)

testthat::test_that(
  "compute_association_decay_loss() flags a window beyond the data",
  {
    data_decay_fit <-
      tibble::tibble(
        s0 = 0.9,
        floor = 0.1,
        half_life = 4000,
        flag_converged = TRUE
      )

    vec_flags <-
      base::list(
        base::c(2000, 8000),
        base::c(2000, 12000),
        base::c(1000, 8000)
      ) |>
      purrr::map_lgl(
        .f = ~ compute_association_decay_loss(
          data_pairs = tibble::tibble(
            separation = base::c(1000, 2000, 10000, 15000),
            similarity = base::c(0.8, 0.7, 0.3, NA)
          ),
          data_decay_fit = data_decay_fit,
          data_decay_bootstrap = data_decay_fit,
          min_separation = 2000,
          vec_separation_window = .x
        ) |>
          dplyr::pull("flag_window_in_fit")
      )

    # 15000 has no similarity, and 1000 is below the smallest separation of
    #   the fit.
    testthat::expect_identical(vec_flags, base::c(TRUE, FALSE, FALSE))
  }
)

testthat::test_that(
  "compute_association_decay_loss() returns NA without a converged fit",
  {
    data_decay_failed <-
      tibble::tibble(
        s0 = NA_real_,
        floor = NA_real_,
        half_life = NA_real_,
        flag_converged = FALSE
      )

    res <-
      compute_association_decay_loss(
        data_pairs = tibble::tibble(
          separation = base::c(2000, 10000),
          similarity = base::c(0.7, 0.3)
        ),
        data_decay_fit = data_decay_failed,
        data_decay_bootstrap = data_decay_failed,
        min_separation = 2000,
        vec_separation_window = base::c(2000, 10000)
      )

    testthat::expect_true(base::is.na(dplyr::pull(res, "loss_per_unit")))
    testthat::expect_true(
      base::is.na(dplyr::pull(res, "loss_per_unit_lwr_95"))
    )
    testthat::expect_identical(
      dplyr::pull(res, "n_bootstrap_converged"),
      0L
    )
  }
)

testthat::test_that(
  "compute_association_decay_loss() validates its inputs",
  {
    list_arguments <-
      base::list(
        data_pairs = tibble::tibble(separation = 2000, similarity = 0.5),
        data_decay_fit = tibble::tibble(
          s0 = 0.9,
          floor = 0.1,
          half_life = 4000,
          flag_converged = TRUE
        ),
        data_decay_bootstrap = tibble::tibble(
          s0 = 0.9,
          floor = 0.1,
          half_life = 4000,
          flag_converged = TRUE
        ),
        min_separation = 2000,
        vec_separation_window = base::c(2000, 10000)
      )

    list_invalid <-
      base::list(
        data_pairs = tibble::tibble(separation = 2000),
        data_decay_fit = tibble::tibble(s0 = 0.9),
        data_decay_bootstrap = tibble::tibble(s0 = 0.9),
        min_separation = -1,
        vec_separation_window = base::c(10000, 2000),
        separation_unit = 0
      )

    list_invalid |>
      purrr::iwalk(
        .f = ~ testthat::expect_error(
          rlang::exec(
            compute_association_decay_loss,
            !!!purrr::list_modify(
              list_arguments,
              !!!rlang::set_names(base::list(.x), .y)
            )
          ),
          regexp = .y
        )
      )
  }
)
