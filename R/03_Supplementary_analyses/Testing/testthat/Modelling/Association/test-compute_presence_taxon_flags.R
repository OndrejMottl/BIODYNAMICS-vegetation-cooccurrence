testthat::test_that(
  "compute_presence_taxon_flags() counts presences and absences",
  {
    # Taxon a: 2 presences, 2 absences; b: always present; c: 1 presence.
    #   The first site of the slice (site 5) is not used.
    mat_presence <-
      base::cbind(
        a = base::c(1, 1, 1, 0, 0),
        b = base::c(0, 1, 1, 1, 1),
        c = base::c(1, 1, 0, 0, 0)
      )

    list_slices <-
      base::list(
        base::list(mat_presence = mat_presence, vec_site_index = 5:1),
        base::list(
          mat_presence = mat_presence[-1L, ],
          vec_site_index = 1:4
        )
      )

    vec_flag_sites <-
      base::c(TRUE, TRUE, TRUE, TRUE, FALSE)

    testthat::expect_identical(
      compute_presence_taxon_flags(
        list_slices = list_slices,
        vec_flag_sites = vec_flag_sites,
        min_n_minority = 2
      ),
      base::cbind(
        base::c(a = TRUE, b = FALSE, c = FALSE),
        base::c(a = TRUE, b = FALSE, c = FALSE)
      )
    )
    testthat::expect_identical(
      compute_presence_taxon_flags(
        list_slices = list_slices[1L],
        vec_flag_sites = vec_flag_sites,
        min_n_minority = 1
      )[, 1L],
      base::c(a = TRUE, b = FALSE, c = TRUE)
    )
  }
)

testthat::test_that(
  "compute_presence_taxon_flags() validates its inputs",
  {
    list_slices <-
      base::list(
        base::list(
          mat_presence = base::matrix(1, nrow = 2L, ncol = 2L),
          vec_site_index = 1:2
        )
      )

    testthat::expect_error(
      compute_presence_taxon_flags(
        list_slices = base::list(),
        vec_flag_sites = base::c(TRUE, TRUE)
      ),
      "list_slices"
    )
    testthat::expect_error(
      compute_presence_taxon_flags(
        list_slices = list_slices,
        vec_flag_sites = base::c(TRUE, NA)
      ),
      "vec_flag_sites"
    )
    testthat::expect_error(
      compute_presence_taxon_flags(
        list_slices = list_slices,
        vec_flag_sites = base::c(TRUE, TRUE),
        min_n_minority = 0
      ),
      "min_n_minority"
    )
  }
)
