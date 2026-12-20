testthat::test_that(
  "build_association_rarefied_subsets() returns sorted subsets",
  {
    vec_shared <-
      stringr::str_c("taxon_", base::sprintf("%02d", base::seq_len(20L)))

    res <-
      build_association_rarefied_subsets(
        vec_taxon_names_shared = vec_shared,
        n_rarefied_taxa = 5L,
        n_rarefied_subsets = 7L,
        seed = 900723L
      )

    testthat::expect_type(res, "list")
    testthat::expect_length(res, 7L)
    testthat::expect_true(
      base::all(purrr::map_int(res, base::length) == 5L)
    )
    testthat::expect_true(
      base::all(purrr::map_lgl(res, ~ !base::is.unsorted(.x)))
    )
    testthat::expect_true(
      base::all(purrr::map_lgl(res, ~ base::all(.x %in% vec_shared)))
    )
    testthat::expect_true(
      base::all(purrr::map_lgl(res, ~ base::anyDuplicated(.x) == 0L))
    )
  }
)

testthat::test_that(
  "build_association_rarefied_subsets() is reproducible and order-free",
  {
    vec_shared <-
      stringr::str_c("taxon_", base::sprintf("%02d", base::seq_len(20L)))

    res_first <-
      build_association_rarefied_subsets(
        vec_taxon_names_shared = vec_shared,
        n_rarefied_taxa = 5L,
        n_rarefied_subsets = 4L,
        seed = 900723L
      )

    res_reversed <-
      build_association_rarefied_subsets(
        vec_taxon_names_shared = base::rev(vec_shared),
        n_rarefied_taxa = 5L,
        n_rarefied_subsets = 4L,
        seed = 900723L
      )

    res_other_seed <-
      build_association_rarefied_subsets(
        vec_taxon_names_shared = vec_shared,
        n_rarefied_taxa = 5L,
        n_rarefied_subsets = 4L,
        seed = 900724L
      )

    testthat::expect_identical(res_first, res_reversed)
    testthat::expect_false(base::identical(res_first, res_other_seed))
  }
)

testthat::test_that(
  "build_association_rarefied_subsets() leaves the global seed unchanged",
  {
    base::set.seed(900723)

    vec_expected <-
      stats::runif(n = 3L)

    base::set.seed(900723)

    res <-
      build_association_rarefied_subsets(
        vec_taxon_names_shared = base::letters,
        n_rarefied_taxa = 5L,
        n_rarefied_subsets = 3L,
        seed = 900723L
      )

    vec_after <-
      stats::runif(n = 3L)

    testthat::expect_length(res, 3L)
    testthat::expect_equal(vec_after, vec_expected)
  }
)

testthat::test_that(
  "build_association_rarefied_subsets() validates its arguments",
  {
    testthat::expect_error(
      build_association_rarefied_subsets(
        vec_taxon_names_shared = base::letters[1:4],
        n_rarefied_taxa = 5L,
        n_rarefied_subsets = 3L,
        seed = 900723L
      ),
      "n_rarefied_taxa"
    )

    testthat::expect_error(
      build_association_rarefied_subsets(
        vec_taxon_names_shared = base::letters,
        n_rarefied_taxa = 2L,
        n_rarefied_subsets = 3L,
        seed = 900723L
      ),
      "n_rarefied_taxa"
    )

    testthat::expect_error(
      build_association_rarefied_subsets(
        vec_taxon_names_shared = base::letters,
        n_rarefied_taxa = 5L,
        n_rarefied_subsets = 0L,
        seed = 900723L
      ),
      "n_rarefied_subsets"
    )

    testthat::expect_error(
      build_association_rarefied_subsets(
        vec_taxon_names_shared = base::c("a", "a", "b", "c"),
        n_rarefied_taxa = 3L,
        n_rarefied_subsets = 3L,
        seed = 900723L
      ),
      "unique"
    )
  }
)
