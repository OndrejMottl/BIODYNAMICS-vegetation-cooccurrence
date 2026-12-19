testthat::test_that(
  "build_association_union_matrix() returns the union in the given order",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = base::c("Betula", "Alnus", "Corylus")
      )

    vec_union <-
      base::c("Abies", "Alnus", "Betula", "Corylus", "Pinus")

    res <-
      build_association_union_matrix(
        mat_correlation = mat_model,
        vec_taxon_names_union = vec_union
      )

    testthat::expect_true(base::is.matrix(res))
    testthat::expect_equal(base::dim(res), base::c(5L, 5L))
    testthat::expect_equal(base::rownames(res), vec_union)
    testthat::expect_equal(base::colnames(res), vec_union)
    testthat::expect_true(base::isSymmetric(res))
    testthat::expect_equal(base::unname(base::diag(res)), base::rep(1, 5L))
  }
)

testthat::test_that(
  "build_association_union_matrix() keeps present pairs and zeros absent",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = base::c("Alnus", "Betula", "Corylus")
      )

    vec_union <-
      base::c("Alnus", "Betula", "Corylus", "Pinus")

    res <-
      build_association_union_matrix(
        mat_correlation = mat_model,
        vec_taxon_names_union = vec_union
      )

    vec_present <-
      base::c("Alnus", "Betula", "Corylus")

    testthat::expect_equal(
      res[vec_present, vec_present],
      mat_model[vec_present, vec_present]
    )
    testthat::expect_equal(
      base::unname(res["Pinus", vec_present]),
      base::rep(0, 3L)
    )
    testthat::expect_equal(
      base::unname(res[vec_present, "Pinus"]),
      base::rep(0, 3L)
    )
  }
)

testthat::test_that(
  "build_association_union_matrix() returns the input on its own taxa",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = base::c("Alnus", "Betula", "Corylus")
      )

    res <-
      build_association_union_matrix(
        mat_correlation = mat_model,
        vec_taxon_names_union = base::c("Alnus", "Betula", "Corylus")
      )

    testthat::expect_equal(res, mat_model)
  }
)

testthat::test_that(
  "build_association_union_matrix() validates its arguments",
  {
    mat_model <-
      build_association_matrix_fixture(
        vec_taxon_names = base::c("Alnus", "Betula", "Corylus")
      )

    testthat::expect_error(
      build_association_union_matrix(
        mat_correlation = mat_model,
        vec_taxon_names_union = base::c("Alnus", "Betula")
      ),
      "contain every taxon"
    )

    testthat::expect_error(
      build_association_union_matrix(
        mat_correlation = mat_model,
        vec_taxon_names_union = base::c("Alnus", "Betula", "Corylus", "Alnus")
      ),
      "unique"
    )

    testthat::expect_error(
      build_association_union_matrix(
        mat_correlation = base::unname(mat_model),
        vec_taxon_names_union = base::c("Alnus", "Betula", "Corylus")
      ),
      "mat_correlation"
    )
  }
)
