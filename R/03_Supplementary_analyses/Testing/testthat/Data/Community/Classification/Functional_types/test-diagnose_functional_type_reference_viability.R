# The reference fixtures are written to a temporary folder with the
#   file-name pattern the pipeline uses:
#   data_functional_type_classification_<continent_id>_<date>__<hash>__.qs

# -- Inputs ----------------------------------------------------------------

testthat::test_that(
  "diagnose_functional_type_reference_viability() validates its inputs",
  {
    testthat::expect_error(
      diagnose_functional_type_reference_viability(
        data_community_classified = "not a data frame",
        continent_id = "test_unit",
        minimum_proportion = 0,
        minimum_core_count = 2L,
        minimum_sample_count = 2L,
        maximum_taxon_count = Inf,
        minimum_taxon_count = 2L,
        dir_reference = base::tempdir()
      )
    )
    testthat::expect_error(
      diagnose_functional_type_reference_viability(
        data_community_classified = build_ft_reference_community_fixture(),
        continent_id = base::c("a", "b"),
        minimum_proportion = 0,
        minimum_core_count = 2L,
        minimum_sample_count = 2L,
        maximum_taxon_count = Inf,
        minimum_taxon_count = 2L,
        dir_reference = base::tempdir()
      )
    )
    testthat::expect_error(
      diagnose_functional_type_reference_viability(
        data_community_classified = build_ft_reference_community_fixture(),
        continent_id = "test_unit",
        minimum_proportion = 0,
        minimum_core_count = 2L,
        minimum_sample_count = 2L,
        maximum_taxon_count = Inf,
        minimum_taxon_count = 2L,
        dir_reference = base::file.path(base::tempdir(), "no_such_folder")
      )
    )
  }
)

# -- Missing reference -----------------------------------------------------

testthat::test_that(
  "diagnose_functional_type_reference_viability() reports a missing file",
  {
    dir_reference <-
      withr::local_tempdir()

    res <-
      diagnose_functional_type_reference_viability(
        data_community_classified = build_ft_reference_community_fixture(),
        continent_id = "test_unit",
        minimum_proportion = 0,
        minimum_core_count = 2L,
        minimum_sample_count = 2L,
        maximum_taxon_count = Inf,
        minimum_taxon_count = 2L,
        dir_reference = dir_reference
      )

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_false(dplyr::pull(res, reference_available))
    testthat::expect_false(dplyr::pull(res, viable))
    testthat::expect_true(base::is.na(dplyr::pull(res, reference_path)))
    testthat::expect_true(
      base::is.na(dplyr::pull(res, taxon_count_after_filters))
    )
    testthat::expect_equal(dplyr::pull(res, minimum_taxon_count), 2L)
  }
)

# -- Viability -------------------------------------------------------------

testthat::test_that(
  "diagnose_functional_type_reference_viability() uses the latest file",
  {
    dir_reference <-
      withr::local_tempdir()

    # The older file holds a single type, so only the latest file is viable
    qs2::qs_save(
      object = tibble::tibble(
        taxon_name = base::c("Fagus", "Quercus", "Pinus", "Carex"),
        functional_type = 1L
      ),
      file = base::file.path(
        dir_reference,
        "data_functional_type_classification_test_unit_2026-01-01__aaa__.qs"
      )
    )
    path_latest <-
      base::file.path(
        dir_reference,
        "data_functional_type_classification_test_unit_2026-02-01__bbb__.qs"
      )
    qs2::qs_save(
      object = tibble::tibble(
        taxon_name = base::c("Fagus", "Quercus", "Pinus", "Carex"),
        functional_type = base::c(1L, 1L, 2L, 3L)
      ),
      file = path_latest
    )

    res <-
      diagnose_functional_type_reference_viability(
        data_community_classified = build_ft_reference_community_fixture(),
        continent_id = "test_unit",
        minimum_proportion = 0,
        minimum_core_count = 2L,
        minimum_sample_count = 2L,
        maximum_taxon_count = Inf,
        minimum_taxon_count = 3L,
        dir_reference = dir_reference
      )

    testthat::expect_true(dplyr::pull(res, reference_available))
    testthat::expect_equal(
      base::normalizePath(dplyr::pull(res, reference_path)),
      base::normalizePath(path_latest)
    )
    testthat::expect_equal(dplyr::pull(res, taxon_count_after_filters), 3L)
    testthat::expect_true(dplyr::pull(res, viable))
    testthat::expect_true(base::is.na(dplyr::pull(res, error_message)))
  }
)

testthat::test_that(
  "diagnose_functional_type_reference_viability() applies the threshold",
  {
    dir_reference <-
      withr::local_tempdir()

    qs2::qs_save(
      object = tibble::tibble(
        taxon_name = base::c("Fagus", "Quercus", "Pinus", "Carex"),
        functional_type = base::c(1L, 1L, 2L, 3L)
      ),
      file = base::file.path(
        dir_reference,
        "data_functional_type_classification_test_unit_2026-02-01__bbb__.qs"
      )
    )

    # Functional type 3 (Carex, 0.002) falls below the threshold
    res <-
      diagnose_functional_type_reference_viability(
        data_community_classified = build_ft_reference_community_fixture(),
        continent_id = "test_unit",
        minimum_proportion = 0.0025,
        minimum_core_count = 2L,
        minimum_sample_count = 2L,
        maximum_taxon_count = Inf,
        minimum_taxon_count = 3L,
        dir_reference = dir_reference
      )

    testthat::expect_equal(dplyr::pull(res, taxon_count_after_filters), 2L)
    testthat::expect_false(dplyr::pull(res, viable))
    testthat::expect_true(base::is.na(dplyr::pull(res, error_message)))
  }
)

# -- Failure ---------------------------------------------------------------

testthat::test_that(
  "diagnose_functional_type_reference_viability() reports a failed check",
  {
    dir_reference <-
      withr::local_tempdir()

    # A reference without the functional_type column cannot classify
    qs2::qs_save(
      object = tibble::tibble(
        taxon_name = base::c("Fagus", "Quercus", "Pinus", "Carex")
      ),
      file = base::file.path(
        dir_reference,
        "data_functional_type_classification_test_unit_2026-02-01__bbb__.qs"
      )
    )

    res <-
      diagnose_functional_type_reference_viability(
        data_community_classified = build_ft_reference_community_fixture(),
        continent_id = "test_unit",
        minimum_proportion = 0,
        minimum_core_count = 2L,
        minimum_sample_count = 2L,
        maximum_taxon_count = Inf,
        minimum_taxon_count = 2L,
        dir_reference = dir_reference
      )

    testthat::expect_true(dplyr::pull(res, reference_available))
    testthat::expect_equal(dplyr::pull(res, taxon_count_after_filters), 0L)
    testthat::expect_false(dplyr::pull(res, viable))
    testthat::expect_false(base::is.na(dplyr::pull(res, error_message)))
  }
)
