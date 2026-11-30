# The tests evaluate the exact command of the data_community_by_resolution
#   target parsed from the modern pipe segment (helpers in helper-*.R), so
#   they also check which upstream targets the pipeline passes

testthat::test_that(
  "modern per-resolution step keeps every genus at genus resolution",
  {
    data_classified <-
      classify_taxonomic_resolution(
        data_source = build_resolution_plantae_fixture(),
        data_classification_table = build_resolution_classification_fixture(),
        vec_taxonomic_resolution = "genus",
        verbose = FALSE
      )

    res <-
      evaluate_segment_target_command(
        segment_file = "pipe_segment_community_by_resolution_modern.R",
        target_name = "data_community_by_resolution",
        list_inputs = base::list(
          resolution_id = "genus",
          data_community_plantae = build_resolution_plantae_fixture(),
          data_community_classified = data_classified,
          data_combined_classification_table =
            build_resolution_classification_fixture(),
          file_functional_type_classification_modern = NA_character_
        )
      )

    testthat::expect_identical(res, data_classified)
    testthat::expect_true("Fagus" %in% dplyr::pull(res, taxon))
  }
)

testthat::test_that(
  "modern per-resolution step keeps genera missing from the table",
  {
    data_classified <-
      classify_taxonomic_resolution(
        data_source = build_resolution_plantae_fixture(),
        data_classification_table = build_resolution_classification_fixture(),
        vec_taxonomic_resolution = "genus",
        verbose = FALSE
      )

    res <-
      evaluate_segment_target_command(
        segment_file = "pipe_segment_community_by_resolution_modern.R",
        target_name = "data_community_by_resolution",
        list_inputs = base::list(
          resolution_id = "family",
          data_community_plantae = build_resolution_plantae_fixture(),
          data_community_classified = data_classified,
          data_combined_classification_table =
            build_resolution_classification_fixture(),
          file_functional_type_classification_modern = NA_character_
        )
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
