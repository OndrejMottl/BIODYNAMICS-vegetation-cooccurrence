testthat::test_that(
  "compute_presence_slice_matrix() uses the flagged sites and taxa",
  {
    mat_position <-
      withr::with_seed(
        seed = 900723L,
        code = base::matrix(stats::rnorm(60L), ncol = 2L)
      )

    list_slices <-
      base::list(1:30, 6:30) |>
      purrr::imap(
        .f = ~ base::list(
          mat_presence = withr::with_seed(
            seed = .y,
            code = base::matrix(
              stats::rbinom(base::length(.x) * 3L, size = 1L, prob = 0.5),
              ncol = 3L,
              dimnames = base::list(NULL, base::c("a", "b", "c"))
            )
          ),
          vec_site_index = .x
        )
      )

    vec_flag_sites <-
      base::seq_len(30L) > 3L

    res <-
      compute_presence_slice_matrix(
        list_slices = list_slices,
        mat_position = mat_position,
        vec_flag_sites = vec_flag_sites,
        mat_flag_taxa = base::cbind(
          base::c(TRUE, TRUE, TRUE),
          base::c(TRUE, FALSE, TRUE)
        )
      )

    mat_slice_1 <-
      compute_presence_residual_correlation(
        mat_presence = list_slices[[1L]][["mat_presence"]][4:30, ],
        mat_position = mat_position[4:30, ]
      )

    testthat::expect_equal(
      res[, 1L],
      mat_slice_1[base::upper.tri(mat_slice_1)]
    )

    # Rows: pairs a-b, a-c, b-c; taxon b is not used in slice 2.
    testthat::expect_identical(
      base::is.na(res[, 2L]),
      base::c(TRUE, FALSE, TRUE)
    )
  }
)

testthat::test_that(
  "compute_presence_slice_matrix() validates its inputs",
  {
    testthat::expect_error(
      compute_presence_slice_matrix(
        list_slices = base::list(1, 2),
        mat_position = base::matrix(1:4, ncol = 2L),
        vec_flag_sites = base::c(TRUE, TRUE),
        mat_flag_taxa = base::matrix(TRUE, nrow = 2L, ncol = 1L)
      ),
      "one column per slice"
    )
    testthat::expect_error(
      compute_presence_slice_matrix(
        list_slices = base::list(1),
        mat_position = base::matrix(1:4, ncol = 2L),
        vec_flag_sites = TRUE,
        mat_flag_taxa = base::matrix(TRUE, nrow = 2L, ncol = 1L)
      ),
      "every site"
    )
  }
)
