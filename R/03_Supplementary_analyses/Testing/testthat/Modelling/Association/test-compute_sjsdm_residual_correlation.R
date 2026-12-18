testthat::test_that(
  "compute_sjsdm_residual_correlation() returns a named correlation matrix",
  {
    mod_fixture <-
      base::structure(
        base::list(
          sigma = base::matrix(
            data = base::c(1, 0, 0.5, 0, 1, -0.5),
            nrow = 3L
          ),
          species = base::c("Alnus", "Betula", "Corylus")
        ),
        class = base::c("sjSDM", "linear")
      )

    res <-
      compute_sjsdm_residual_correlation(mod_sjsdm = mod_fixture)

    testthat::expect_true(base::is.matrix(res))
    testthat::expect_equal(base::dim(res), base::c(3L, 3L))
    testthat::expect_equal(
      base::rownames(res),
      base::c("Alnus", "Betula", "Corylus")
    )
    testthat::expect_equal(base::colnames(res), base::rownames(res))
  }
)

testthat::test_that(
  "compute_sjsdm_residual_correlation() is symmetric with unit diagonal",
  {
    base::set.seed(900723)

    mod_fixture <-
      base::structure(
        base::list(
          sigma = base::matrix(
            data = stats::rnorm(n = 40L),
            nrow = 10L
          ),
          species = stringr::str_c("taxon_", base::seq_len(10L))
        ),
        class = "sjSDM"
      )

    res <-
      compute_sjsdm_residual_correlation(mod_sjsdm = mod_fixture)

    testthat::expect_true(base::isSymmetric(res, tol = 0))
    testthat::expect_equal(base::unname(base::diag(res)), base::rep(1, 10L))
    testthat::expect_true(base::all(res >= -1 & res <= 1))
  }
)

testthat::test_that(
  "compute_sjsdm_residual_correlation() matches the sigma formula",
  {
    mat_sigma <-
      base::matrix(
        data = base::c(1, 0, 0.5, 0, 1, -0.5),
        nrow = 3L
      )

    mod_fixture <-
      base::structure(
        base::list(
          sigma = mat_sigma,
          species = base::c("Alnus", "Betula", "Corylus")
        ),
        class = "sjSDM"
      )

    mat_expected <-
      stats::cov2cor(
        mat_sigma %*% base::t(mat_sigma) + base::diag(3L)
      )

    res <-
      compute_sjsdm_residual_correlation(mod_sjsdm = mod_fixture)

    testthat::expect_equal(
      base::unname(res),
      base::unname(mat_expected),
      tolerance = 1e-12
    )
    testthat::expect_equal(res["Alnus", "Betula"], 0)
    testthat::expect_equal(res["Alnus", "Corylus"], 0.5 / base::sqrt(3))
  }
)

testthat::test_that(
  "compute_sjsdm_residual_correlation() rejects invalid models",
  {
    testthat::expect_error(
      compute_sjsdm_residual_correlation(
        mod_sjsdm = base::list(
          sigma = base::diag(2L),
          species = base::c("a", "b")
        )
      ),
      regexp = "class 'sjSDM'"
    )

    testthat::expect_error(
      compute_sjsdm_residual_correlation(
        mod_sjsdm = base::structure(
          base::list(sigma = base::diag(2L)),
          class = "sjSDM"
        )
      ),
      regexp = "'sigma' and 'species'"
    )

    testthat::expect_error(
      compute_sjsdm_residual_correlation(
        mod_sjsdm = base::structure(
          base::list(
            sigma = base::diag(2L),
            species = base::c("a", "a")
          ),
          class = "sjSDM"
        )
      ),
      regexp = "unique character names"
    )

    testthat::expect_error(
      compute_sjsdm_residual_correlation(
        mod_sjsdm = base::structure(
          base::list(
            sigma = base::matrix(data = NA_real_, nrow = 2L, ncol = 1L),
            species = base::c("a", "b")
          ),
          class = "sjSDM"
        )
      ),
      regexp = "numeric matrix without NA"
    )
  }
)

testthat::test_that(
  "compute_sjsdm_residual_correlation() aborts on misaligned taxon names",
  {
    testthat::expect_error(
      compute_sjsdm_residual_correlation(
        mod_sjsdm = base::structure(
          base::list(
            sigma = base::diag(3L),
            species = base::c("a", "b")
          ),
          class = "sjSDM"
        )
      ),
      regexp = "taxon names but"
    )
  }
)
