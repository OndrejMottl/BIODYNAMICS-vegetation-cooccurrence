testthat::test_that(
  "build_association_slice_matrix() arranges pairs and slices",
  {
    vec_taxa <-
      base::c("a", "b", "c")

    mat_1 <-
      base::matrix(
        base::c(1, 0.1, 0.2, 0.1, 1, 0.3, 0.2, 0.3, 1),
        nrow = 3L,
        dimnames = base::list(vec_taxa, vec_taxa)
      )

    # The second slice holds the taxa in another order, and taxon b is rare.
    data_records <-
      tibble::tibble(
        age = base::c(2000, 1000),
        mat_residual_correlation = base::list(
          -mat_1[base::c("c", "a", "b"), base::c("c", "a", "b")],
          mat_1
        ),
        vec_n_minority = base::list(
          base::c(c = 9, a = 9, b = 2),
          base::c(a = 9, b = 9, c = 9)
        )
      )

    res <-
      build_association_slice_matrix(
        data_records = data_records,
        vec_taxon_names = vec_taxa
      )

    # Rows: pairs a-b, a-c, b-c.
    testthat::expect_equal(
      base::unname(res),
      base::cbind(base::c(0.1, 0.2, 0.3), base::c(NA, -0.2, NA))
    )
    testthat::expect_identical(
      base::colnames(res),
      base::c("1000", "2000")
    )
  }
)

testthat::test_that(
  "build_association_slice_matrix() takes the taxa from the reference",
  {
    vec_taxa <-
      base::c("a", "b", "c")

    mat_slice <-
      base::matrix(
        0.5,
        nrow = 3L,
        ncol = 3L,
        dimnames = base::list(vec_taxa, vec_taxa)
      )

    data_reference <-
      tibble::tibble(
        age = 1000,
        mat_residual_correlation = base::list(mat_slice),
        vec_n_minority = base::list(base::c(a = 5, b = 5, c = 4))
      )

    # Without a region, taxon a falls below the limit but stays in use, and
    #   taxon b was not fitted.
    data_left_out <-
      tibble::tibble(
        age = 1000,
        mat_residual_correlation = base::list(mat_slice[-2L, -2L]),
        vec_n_minority = base::list(base::c(a = 1, c = 9))
      )

    testthat::expect_equal(
      base::as.numeric(
        build_association_slice_matrix(
          data_records = data_left_out,
          data_records_reference = data_reference,
          vec_taxon_names = vec_taxa
        )
      ),
      base::c(NA_real_, NA_real_, NA_real_)
    )
    testthat::expect_equal(
      base::as.numeric(
        build_association_slice_matrix(
          data_records = data_left_out,
          data_records_reference = data_reference,
          vec_taxon_names = vec_taxa,
          min_n_minority = 4
        )
      ),
      base::c(NA_real_, 0.5, NA_real_)
    )
  }
)

testthat::test_that(
  "build_association_slice_matrix() validates its inputs",
  {
    data_records <-
      build_association_change_records_fixture() |>
      dplyr::filter(
        .data[["continent_id"]] == "europe",
        .data[["division"]] == 1L,
        .data[["site_group"]] == 1L,
        base::is.na(.data[["region_left_out"]])
      )

    vec_taxa <-
      stringr::str_c("taxon_", base::letters[1:10])

    testthat::expect_error(
      build_association_slice_matrix(
        data_records = dplyr::slice(data_records, -1L),
        data_records_reference = data_records,
        vec_taxon_names = vec_taxa
      ),
      "same slices"
    )
    testthat::expect_error(
      build_association_slice_matrix(
        data_records = data_records,
        vec_taxon_names = vec_taxa[1:5]
      ),
      "lacks taxa"
    )
    testthat::expect_error(
      build_association_slice_matrix(
        data_records = dplyr::select(data_records, -"age"),
        vec_taxon_names = vec_taxa
      ),
      "age"
    )
    testthat::expect_error(
      build_association_slice_matrix(
        data_records = data_records,
        vec_taxon_names = vec_taxa,
        min_n_minority = 0
      ),
      "min_n_minority"
    )
  }
)
