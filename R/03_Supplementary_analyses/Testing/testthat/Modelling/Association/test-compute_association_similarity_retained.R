testthat::test_that(
  "compute_association_similarity_retained() corrects for agreement",
  {
    vec_ages <-
      base::c(1000, 2000, 3000)

    # Agreements 0.9, 0.4 and 0.4; the retained similarities are 0.8 for a
    #   lag of 1 kyr (two pairs) and 0.5 for 2 kyr.
    vec_agreement <-
      base::c(0.9, 0.4, 0.4)

    mat_true <-
      base::matrix(
        base::c(1, 0.8, 0.5, 0.8, 1, 0.8, 0.5, 0.8, 1),
        nrow = 3L
      )

    res <-
      compute_association_similarity_retained(
        mat_similarity = mat_true *
          base::sqrt(base::outer(vec_agreement, vec_agreement)),
        vec_ages = vec_ages
      )

    testthat::expect_equal(res, base::c("1000" = 0.8, "2000" = 0.5))
  }
)

testthat::test_that(
  "compute_association_similarity_retained() marks slices without agreement",
  {
    mat_similarity <-
      base::matrix(0.5, nrow = 3L, ncol = 3L)

    mat_similarity[3L, 3L] <- 0

    res <-
      compute_association_similarity_retained(
        mat_similarity = mat_similarity,
        vec_ages = base::c(1000, 2000, 4000)
      )

    testthat::expect_equal(
      res,
      base::c("1000" = 1, "2000" = NA, "3000" = NA)
    )
  }
)

testthat::test_that(
  "compute_association_similarity_retained() validates its inputs",
  {
    testthat::expect_error(
      compute_association_similarity_retained(
        mat_similarity = base::matrix(1, nrow = 2L, ncol = 3L),
        vec_ages = 1:2
      ),
      "square matrix"
    )
    testthat::expect_error(
      compute_association_similarity_retained(
        mat_similarity = base::diag(2L),
        vec_ages = base::c(2000, 1000)
      ),
      "increasing ages"
    )
  }
)
