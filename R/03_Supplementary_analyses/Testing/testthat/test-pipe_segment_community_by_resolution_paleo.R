# -- Helpers ---------------------------------------------------------------

# find_target_command() and select_segment_target_command() are defined in
#   helper-pipe-segment-commands.R

evaluate_paleo_resolution <- function(resolution_id) {
  data_plantae <-
    tibble::tibble(
      dataset_name = base::c("core_1", "core_1", "core_1", "core_2"),
      taxon = base::c(
        "Fagus sylvatica", "Fagus orientalis", "Quercus", "Quercus robur"
      ),
      age = 500,
      value = base::c(0.4, 0.1, 0.5, 1)
    )

  # Only original names are rows of the table: "Fagus" never occurs as
  #   a recorded name, "Quercus" does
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

  environment_command <-
    base::list2env(
      base::list(
        resolution_id = resolution_id,
        data_community_plantae = data_plantae,
        data_community_classified = data_classified,
        data_combined_classification_table = data_table,
        file_functional_type_classification_paleo = NA_character_
      ),
      parent = base::globalenv()
    )

  res_resolved <-
    base::list(
      classified = data_classified,
      resolved = base::eval(
        select_segment_target_command(
          segment_file = "pipe_segment_community_by_resolution_paleo.R",
          target_name = "data_community_by_resolution"
        ),
        envir = environment_command
      )
    )

  return(res_resolved)
}

# -- Taxonomic resolutions -------------------------------------------------

testthat::test_that(
  "fossil per-resolution step keeps every genus at genus resolution",
  {
    list_res <-
      evaluate_paleo_resolution(resolution_id = "genus")

    testthat::expect_identical(
      purrr::chuck(list_res, "resolved"),
      purrr::chuck(list_res, "classified")
    )
  }
)

testthat::test_that(
  "fossil per-resolution step keeps genera missing from the table",
  {
    res <-
      evaluate_paleo_resolution(resolution_id = "family") |>
      purrr::chuck("resolved")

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
