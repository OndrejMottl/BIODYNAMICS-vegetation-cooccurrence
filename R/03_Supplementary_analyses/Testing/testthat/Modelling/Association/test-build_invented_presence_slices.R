testthat::test_that(
  "build_invented_presence_slices() keeps prevalence and association",
  {
    # Taxa a and b share a factor with the same sign, c has the opposite
    #   sign, and d has no loading.
    vec_loadings <-
      base::c(2, 2, -2, 0)

    array_loadings <-
      base::array(
        data = base::rep(vec_loadings, each = 2L),
        dim = base::c(2L, 4L, 1L)
      )

    mat_prevalence <-
      base::cbind(
        base::c(a = 0.5, b = 0.2, c = 0.5, d = 0),
        base::c(0.5, 0.6, 0.5, 0.5)
      )

    res <-
      withr::with_seed(
        seed = 900723L,
        code = build_invented_presence_slices(
          array_loadings = array_loadings,
          mat_prevalence = mat_prevalence,
          vec_ages = base::c(1000, 2000),
          persistence = 15000,
          n_sites = 4000L
        )
      )

    testthat::expect_length(res, 2L)
    testthat::expect_identical(base::dim(res[[1L]]), base::c(4000L, 4L))
    testthat::expect_equal(
      base::unname(base::colMeans(res[[1L]])),
      base::unname(mat_prevalence[, 1L]),
      tolerance = 0.1
    )
    testthat::expect_equal(base::sum(res[[1L]][, "d"]), 0)

    mat_correlation <-
      stats::cor(res[[2L]])

    testthat::expect_gt(mat_correlation[["a", "b"]], 0.4)
    testthat::expect_lt(mat_correlation[["a", "c"]], -0.4)
    testthat::expect_lt(base::abs(mat_correlation[["a", "d"]]), 0.1)

    # A site keeps most of its values from slice to slice.
    testthat::expect_gt(
      stats::cor(res[[1L]][, "a"], res[[2L]][, "a"]),
      0.6
    )
  }
)

testthat::test_that(
  "build_invented_presence_slices() can add spatial structure",
  {
    # Sites in 20 close pairs: with spatial factors the two sites of a pair
    #   agree more often than with independent ones.
    mat_position <-
      base::cbind(
        base::rep(base::seq(0, 95, by = 5), each = 2L) +
          base::rep(base::c(0, 0.01), 20L),
        50
      )

    vec_agreement <-
      base::c(0, 1) |>
      purrr::map_dbl(
        .f = ~ {
          mat_presence <-
            withr::with_seed(
              seed = 900723L,
              code = build_invented_presence_slices(
                array_loadings = base::array(
                  data = 5,
                  dim = base::c(1L, 30L, 3L)
                ),
                mat_prevalence = base::matrix(
                  0.5,
                  nrow = 30L,
                  dimnames = base::list(stringr::str_c("t", 1:30), NULL)
                ),
                vec_ages = 1000,
                persistence = 15000,
                n_sites = 40L,
                mat_position = mat_position,
                spatial_share = .x
              )
            )[[1L]]

          base::mean(
            mat_presence[base::seq(1L, 39L, by = 2L), ] ==
              mat_presence[base::seq(2L, 40L, by = 2L), ]
          )
        }
      )

    testthat::expect_gt(vec_agreement[[2L]], 0.85)
    testthat::expect_lt(vec_agreement[[1L]], 0.75)
  }
)

testthat::test_that(
  "build_invented_presence_slices() validates its inputs",
  {
    array_loadings <-
      base::array(data = 1, dim = base::c(1L, 2L, 1L))

    mat_prevalence <-
      base::matrix(0.5, nrow = 2L, ncol = 1L)

    testthat::expect_error(
      build_invented_presence_slices(
        array_loadings = array_loadings,
        mat_prevalence = mat_prevalence,
        vec_ages = base::c(1000, 2000),
        persistence = 1000,
        n_sites = 10L
      ),
      "must fit"
    )
    testthat::expect_error(
      build_invented_presence_slices(
        array_loadings = array_loadings,
        mat_prevalence = mat_prevalence,
        vec_ages = 1000,
        persistence = 1000,
        n_sites = 10L,
        spatial_share = 0.5
      ),
      "one position"
    )
    testthat::expect_error(
      build_invented_presence_slices(
        array_loadings = array_loadings,
        mat_prevalence = mat_prevalence,
        vec_ages = 1000,
        persistence = 0,
        n_sites = 10L
      ),
      "positive"
    )
  }
)
