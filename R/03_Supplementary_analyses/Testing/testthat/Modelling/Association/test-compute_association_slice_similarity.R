testthat::test_that(
  "compute_association_slice_similarity() averages both directions",
  {
    list_matrices <-
      withr::with_seed(
        seed = 900723L,
        code = base::seq_len(4L) |>
          purrr::map(
            .f = ~ base::matrix(
              stats::rnorm(60L),
              ncol = 3L,
              dimnames = base::list(NULL, base::c("1000", "2000", "3000"))
            )
          )
      )

    list_matrices[[1L]][1:3, 2L] <- NA_real_

    res <-
      compute_association_slice_similarity(
        list_group_1 = list_matrices[1:2],
        list_group_2 = list_matrices[3:4]
      )

    vec_flag <-
      base::c(FALSE, FALSE, FALSE, base::rep(TRUE, 17L))

    # Slices 1 and 2: two directions in each of two divisions. Missing
    #   pairs are left out.
    value_expected <-
      base::mean(
        base::c(
          stats::cor(list_matrices[[1L]][, 1L], list_matrices[[3L]][, 2L]),
          stats::cor(
            list_matrices[[1L]][vec_flag, 2L],
            list_matrices[[3L]][vec_flag, 1L]
          ),
          stats::cor(list_matrices[[2L]][, 1L], list_matrices[[4L]][, 2L]),
          stats::cor(list_matrices[[2L]][, 2L], list_matrices[[4L]][, 1L])
        )
      )

    testthat::expect_equal(res[1L, 2L], value_expected)
    testthat::expect_equal(res, base::t(res))
    testthat::expect_identical(
      base::colnames(res),
      base::c("1000", "2000", "3000")
    )
    testthat::expect_true(base::all(base::diag(res) < 1))
  }
)

testthat::test_that(
  "compute_association_slice_similarity() compares within groups",
  {
    list_matrices <-
      withr::with_seed(
        seed = 900723L,
        code = base::seq_len(2L) |>
          purrr::map(.f = ~ base::matrix(stats::rnorm(40L), ncol = 2L))
      )

    res <-
      compute_association_slice_similarity(
        list_group_1 = list_matrices[1L],
        list_group_2 = list_matrices[2L],
        comparison = "within_groups"
      )

    testthat::expect_equal(base::diag(res), base::c(1, 1))
    testthat::expect_equal(
      res[1L, 2L],
      (stats::cor(list_matrices[[1L]])[1L, 2L] +
        stats::cor(list_matrices[[2L]])[1L, 2L]) /
        2
    )
  }
)

testthat::test_that(
  "compute_association_slice_similarity() supports rank correlation",
  {
    mat_1 <-
      base::matrix(base::c(1:10, 10:1), ncol = 2L)

    res <-
      compute_association_slice_similarity(
        list_group_1 = base::list(mat_1),
        list_group_2 = base::list(base::exp(mat_1)),
        method = "spearman"
      )

    testthat::expect_equal(res, base::matrix(base::c(1, -1, -1, 1), 2L))
  }
)

testthat::test_that(
  "compute_association_slice_similarity() validates its inputs",
  {
    mat_1 <-
      base::matrix(1:4, ncol = 2L)

    testthat::expect_error(
      compute_association_slice_similarity(
        list_group_1 = base::list(mat_1),
        list_group_2 = base::list(mat_1, mat_1)
      ),
      "one matrix per division"
    )
    testthat::expect_error(
      compute_association_slice_similarity(
        list_group_1 = base::list(mat_1),
        list_group_2 = base::list(mat_1[, 1L, drop = FALSE])
      ),
      "same pairs and slices"
    )
  }
)
