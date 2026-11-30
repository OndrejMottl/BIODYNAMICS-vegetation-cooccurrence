# Fixture: "Fagus" occurs only through species names and is never a
#   row of the classification table; "Quercus" is

testthat::test_that(
  "resolve_modern_community_resolution() keeps every genus at genus level",
  {
    data_plantae <-
      tibble::tibble(
        dataset_name = base::c("plot_1", "plot_1", "plot_1", "plot_2"),
        sample_name = base::c("plot_1", "plot_1", "plot_1", "plot_2"),
        taxon = base::c(
          "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
        ),
        age = 0,
        value = base::c(0.4, 0.1, 0.5, 1)
      )

    data_table <-
      tibble::tibble(
        sel_name = base::c(
          "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
        ),
        kingdom = "Plantae",
        family = "Fagaceae",
        genus = base::c("Fagus", "Fagus", "Quercus", "Quercus")
      )

    data_classified <-
      classify_taxonomic_resolution(
        data_source = data_plantae,
        data_classification_table = data_table,
        vec_taxonomic_resolution = "genus",
        verbose = FALSE
      )

    res <-
      resolve_modern_community_resolution(
        resolution_id = "genus",
        data_community_plantae = data_plantae,
        data_community_classified = data_classified,
        data_combined_classification_table = data_table,
        file_functional_type_classification_modern = NA_character_
      )

    testthat::expect_identical(res, data_classified)
    testthat::expect_true("Fagus" %in% dplyr::pull(res, taxon))
  }
)

testthat::test_that(
  "resolve_modern_community_resolution() keeps such genera at family level",
  {
    data_plantae <-
      tibble::tibble(
        dataset_name = base::c("plot_1", "plot_1", "plot_1", "plot_2"),
        sample_name = base::c("plot_1", "plot_1", "plot_1", "plot_2"),
        taxon = base::c(
          "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
        ),
        age = 0,
        value = base::c(0.4, 0.1, 0.5, 1)
      )

    data_table <-
      tibble::tibble(
        sel_name = base::c(
          "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
        ),
        kingdom = "Plantae",
        family = "Fagaceae",
        genus = base::c("Fagus", "Fagus", "Quercus", "Quercus")
      )

    res <-
      resolve_modern_community_resolution(
        resolution_id = "family",
        data_community_plantae = data_plantae,
        data_community_classified = data_plantae[0L, ],
        data_combined_classification_table = data_table,
        file_functional_type_classification_modern = NA_character_
      )

    testthat::expect_equal(
      dplyr::pull(res, taxon),
      base::c("Fagaceae", "Fagaceae")
    )
    testthat::expect_equal(
      dplyr::pull(res, value),
      base::c(1, 1),
      tolerance = 1e-8
    )
  }
)

testthat::test_that(
  "resolve_modern_community_resolution() classifies ft_modern from genera",
  {
    data_classified <-
      tibble::tibble(
        dataset_name = base::c("plot_1", "plot_1", "plot_2"),
        sample_name = base::c("plot_1", "plot_1", "plot_2"),
        taxon = base::c("Fagus", "Quercus", "Quercus"),
        age = 0,
        value = base::c(0.5, 0.5, 1)
      )

    path_ft <-
      base::tempfile(fileext = ".qs")

    qs2::qs_save(
      object = tibble::tibble(
        taxon_name = base::c("Fagus", "Quercus"),
        functional_type = base::c(1L, 1L)
      ),
      file = path_ft
    )

    # The Plantae records are not used for functional types, so an empty
    #   frame must not change the result
    res <-
      resolve_modern_community_resolution(
        resolution_id = "ft_modern",
        data_community_plantae = data_classified[0L, ],
        data_community_classified = data_classified,
        data_combined_classification_table = tibble::tibble(),
        file_functional_type_classification_modern = path_ft
      )

    testthat::expect_equal(
      dplyr::pull(res, taxon),
      base::c("FT_1", "FT_1")
    )
    testthat::expect_equal(
      dplyr::pull(res, value),
      base::c(1, 1),
      tolerance = 1e-8
    )
  }
)
