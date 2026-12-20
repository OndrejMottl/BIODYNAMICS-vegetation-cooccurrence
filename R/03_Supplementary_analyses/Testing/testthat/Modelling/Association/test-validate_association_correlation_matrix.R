testthat::test_that(
  "validate_association_correlation_matrix() returns a valid matrix",
  {
    mat_valid <-
      build_association_matrix_fixture(
        vec_taxon_names = base::c("Alnus", "Betula", "Corylus")
      )

    res <-
      validate_association_correlation_matrix(
        mat_correlation = mat_valid,
        arg_name = "mat_correlation_1"
      )

    testthat::expect_identical(res, mat_valid)
  }
)

testthat::test_that(
  "validate_association_correlation_matrix() rejects non-matrices",
  {
    testthat::expect_error(
      validate_association_correlation_matrix(
        mat_correlation = base::data.frame(a = 1:2, b = 1:2),
        arg_name = "mat_correlation_1"
      ),
      "mat_correlation_1"
    )

    testthat::expect_error(
      validate_association_correlation_matrix(
        mat_correlation = base::matrix(
          data = base::c("a", "b", "c", "d"),
          nrow = 2L,
          dimnames = base::list(
            base::c("Alnus", "Betula"),
            base::c("Alnus", "Betula")
          )
        ),
        arg_name = "mat_correlation_1"
      ),
      "numeric"
    )
  }
)

testthat::test_that(
  "validate_association_correlation_matrix() checks shape and names",
  {
    mat_valid <-
      build_association_matrix_fixture(
        vec_taxon_names = base::c("Alnus", "Betula", "Corylus")
      )

    mat_not_square <-
      mat_valid[, 1:2]

    testthat::expect_error(
      validate_association_correlation_matrix(
        mat_correlation = mat_not_square,
        arg_name = "mat_x"
      ),
      "square"
    )

    mat_unnamed <-
      base::unname(mat_valid)

    testthat::expect_error(
      validate_association_correlation_matrix(
        mat_correlation = mat_unnamed,
        arg_name = "mat_x"
      ),
      "names"
    )

    mat_mismatched_names <-
      mat_valid

    base::colnames(mat_mismatched_names) <-
      base::c("Alnus", "Corylus", "Betula")

    testthat::expect_error(
      validate_association_correlation_matrix(
        mat_correlation = mat_mismatched_names,
        arg_name = "mat_x"
      ),
      "names"
    )

    mat_duplicated_names <-
      mat_valid

    base::dimnames(mat_duplicated_names) <-
      base::list(
        base::c("Alnus", "Alnus", "Betula"),
        base::c("Alnus", "Alnus", "Betula")
      )

    testthat::expect_error(
      validate_association_correlation_matrix(
        mat_correlation = mat_duplicated_names,
        arg_name = "mat_x"
      ),
      "unique"
    )
  }
)

testthat::test_that(
  "validate_association_correlation_matrix() rejects NA and one taxon",
  {
    mat_with_na <-
      build_association_matrix_fixture(
        vec_taxon_names = base::c("Alnus", "Betula", "Corylus")
      )

    mat_with_na[1, 2] <- NA_real_

    testthat::expect_error(
      validate_association_correlation_matrix(
        mat_correlation = mat_with_na,
        arg_name = "mat_x"
      ),
      "NA"
    )

    mat_one_taxon <-
      base::matrix(
        data = 1,
        nrow = 1L,
        dimnames = base::list("Alnus", "Alnus")
      )

    testthat::expect_error(
      validate_association_correlation_matrix(
        mat_correlation = mat_one_taxon,
        arg_name = "mat_x"
      ),
      "two"
    )
  }
)
