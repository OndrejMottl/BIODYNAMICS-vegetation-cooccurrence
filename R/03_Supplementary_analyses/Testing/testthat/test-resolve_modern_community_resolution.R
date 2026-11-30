# -- Helpers ---------------------------------------------------------------

# The resolver is defined in its pipe segment; only its definition is
#   evaluated here, so the segment's setup is not sourced again
load_modern_resolver <- function() {
  list_expressions <-
    base::parse(
      file = here::here(
        "R/Pipelines/_pipes/pipe_segment_community_by_resolution_modern.R"
      )
    )

  expression_definition <-
    base::as.list(list_expressions) |>
    purrr::keep(
      .p = ~ base::is.call(.x) &&
        base::identical(.x[[1L]], base::as.name("<-")) &&
        base::identical(
          .x[[2L]],
          base::as.name("resolve_modern_community_resolution")
        )
    ) |>
    purrr::pluck(1L)

  environment_resolver <-
    base::new.env(parent = base::globalenv())

  base::eval(expression_definition, envir = environment_resolver)

  res_resolver <-
    base::get(
      "resolve_modern_community_resolution",
      envir = environment_resolver
    )

  return(res_resolver)
}

build_plantae_fixture <- function() {
  tibble::tibble(
    dataset_name = base::c("plot_1", "plot_1", "plot_1", "plot_2"),
    sample_name = base::c("plot_1", "plot_1", "plot_1", "plot_2"),
    taxon = base::c(
      "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
    ),
    age = 0,
    value = base::c(0.4, 0.1, 0.5, 1)
  )
}

# Only original names are rows of the table: "Fagus" never occurs as a
#   recorded name, "Quercus" does
build_classification_fixture <- function() {
  tibble::tibble(
    sel_name = base::c(
      "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
    ),
    kingdom = "Plantae",
    phylum = "Tracheophyta",
    class = "Magnoliopsida",
    order = "Fagales",
    family = "Fagaceae",
    genus = base::c("Fagus", "Fagus", "Quercus", "Quercus"),
    species = base::c(
      "Fagus sylvatica", "Fagus orientalis", NA, "Quercus robur"
    )
  )
}

# -- Taxonomic resolutions -------------------------------------------------

testthat::test_that(
  "modern resolver keeps every genus at genus resolution",
  {
    resolve_modern_community_resolution <-
      load_modern_resolver()

    data_plantae <-
      build_plantae_fixture()

    data_classified <-
      classify_taxonomic_resolution(
        data_source = data_plantae,
        data_classification_table = build_classification_fixture(),
        vec_taxonomic_resolution = "genus",
        verbose = FALSE
      )

    res <-
      resolve_modern_community_resolution(
        resolution_id = "genus",
        data_community_plantae = data_plantae,
        data_community_classified = data_classified,
        data_combined_classification_table = build_classification_fixture(),
        file_functional_type_classification_modern = NA_character_
      )

    testthat::expect_identical(res, data_classified)
    testthat::expect_true("Fagus" %in% dplyr::pull(res, taxon))
  }
)

testthat::test_that(
  "modern target command keeps every genus at genus resolution",
  {
    data_plantae <-
      build_plantae_fixture()

    data_classified <-
      classify_taxonomic_resolution(
        data_source = data_plantae,
        data_classification_table = build_classification_fixture(),
        vec_taxonomic_resolution = "genus",
        verbose = FALSE
      )

    # The command is read from the segment, so the test also covers which
    #   targets the pipeline passes to the resolver
    environment_command <-
      base::list2env(
        base::list(
          resolve_modern_community_resolution = load_modern_resolver(),
          resolution_id = "genus",
          data_community_plantae = data_plantae,
          data_community_classified = data_classified,
          data_combined_classification_table = build_classification_fixture(),
          file_functional_type_classification_modern = NA_character_
        ),
        parent = base::globalenv()
      )

    res <-
      base::eval(
        select_segment_target_command(
          segment_file = "pipe_segment_community_by_resolution_modern.R",
          target_name = "data_community_by_resolution"
        ),
        envir = environment_command
      )

    testthat::expect_identical(res, data_classified)
  }
)

testthat::test_that(
  "modern resolver keeps genera missing from the table at family level",
  {
    resolve_modern_community_resolution <-
      load_modern_resolver()

    data_plantae <-
      build_plantae_fixture()

    res <-
      resolve_modern_community_resolution(
        resolution_id = "family",
        data_community_plantae = data_plantae,
        data_community_classified = classify_taxonomic_resolution(
          data_source = data_plantae,
          data_classification_table = build_classification_fixture(),
          vec_taxonomic_resolution = "genus",
          verbose = FALSE
        ),
        data_combined_classification_table = build_classification_fixture(),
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
