# The tests evaluate the exact command of the data_community_by_resolution
#   target parsed from the fossil functional-type pipe segment (helpers in
#   helper-*.R)

testthat::test_that(
  "fossil FT step assigns taxa from the tracked classification file",
  {
    data_community <-
      tibble::tibble(
        dataset_name = base::c("ds1", "ds1", "ds1"),
        age = base::c(0L, 0L, 0L),
        taxon = base::c("Fagus", "Quercus", "Pinus"),
        value = base::c(0.2, 0.3, 0.5)
      )

    data_classification <-
      tibble::tibble(
        taxon_name = base::c("Fagus", "Quercus", "Pinus"),
        functional_type = base::c(1L, 1L, 2L)
      )

    file_classification <-
      withr::local_tempfile(fileext = ".qs")
    qs2::qs_save(data_classification, file_classification)

    res <-
      evaluate_segment_target_command(
        segment_file = "pipe_segment_community_by_functional_type_paleo.R",
        target_name = "data_community_by_resolution",
        list_inputs = base::list(
          resolution_id = "functional_type",
          data_community_classified = data_community,
          file_functional_type_classification_paleo = file_classification
        )
      )

    data_expected <-
      classify_to_functional_type(
        data_source = data_community,
        data_functional_type_classification = data_classification
      )

    testthat::expect_identical(res, data_expected)
  }
)

testthat::test_that(
  "fossil FT step reads only the classified community and FT file",
  {
    vec_command_symbols <-
      select_segment_target_command(
        segment_file = "pipe_segment_community_by_functional_type_paleo.R",
        target_name = "data_community_by_resolution"
      ) |>
      base::all.names()

    testthat::expect_true(
      "file_functional_type_classification_paleo" %in% vec_command_symbols
    )
    testthat::expect_true(
      "data_community_classified" %in% vec_command_symbols
    )
    testthat::expect_false(
      "data_community_plantae" %in% vec_command_symbols
    )
  }
)
