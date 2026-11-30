source(
  here::here(
    "R/Pipelines/_pipes/_helpers",
    "make_pipe_segment_ft_classification_continental.R"
  )
)

# -- Helpers ---------------------------------------------------------------

select_target_command_string <- function(list_targets, target_name) {
  res_command_string <-
    list_targets |>
    purrr::detect(
      .f = ~ .x[["settings"]][["name"]] == target_name
    ) |>
    purrr::chuck("command", "string")

  return(res_command_string)
}

# -- Minimum proportion ----------------------------------------------------

testthat::test_that(
  "FT group-count selection uses the pollen threshold by default",
  {
    list_targets <-
      make_pipe_segment_ft_classification_continental()

    command_string <-
      select_target_command_string(
        list_targets = list_targets,
        target_name = "n_functional_type_groups_selected_continental"
      )

    testthat::expect_match(
      command_string,
      "minimum_proportion = config_minimal_proportion_of_pollen",
      fixed = TRUE
    )
  }
)

testthat::test_that(
  "FT group-count selection uses a supplied minimum proportion",
  {
    list_targets <-
      make_pipe_segment_ft_classification_continental(
        output_target_name = "file_functional_type_classification_modern",
        data_source_prefix = "modern",
        minimum_proportion_expr = quote(
          config_minimal_relative_abundance_plots
        )
      )

    command_string <-
      select_target_command_string(
        list_targets = list_targets,
        target_name = "n_functional_type_groups_selected_continental"
      )

    testthat::expect_match(
      command_string,
      "minimum_proportion = config_minimal_relative_abundance_plots",
      fixed = TRUE
    )
    testthat::expect_false(
      stringr::str_detect(command_string, "minimal_proportion_of_pollen")
    )
  }
)

testthat::test_that(
  "FT reference check uses the supplied minimum proportion",
  {
    list_targets_default <-
      make_pipe_segment_ft_classification_continental(
        include_reference_check = TRUE
      )

    list_targets_supplied <-
      make_pipe_segment_ft_classification_continental(
        include_reference_check = TRUE,
        minimum_proportion_expr = quote(config_threshold_test)
      )

    command_default <-
      select_target_command_string(
        list_targets = list_targets_default,
        target_name = "data_functional_type_reference_validation_paleo"
      )

    command_supplied <-
      select_target_command_string(
        list_targets = list_targets_supplied,
        target_name = "data_functional_type_reference_validation_paleo"
      )

    testthat::expect_match(
      command_default,
      "minimum_proportion = config_minimal_proportion_of_pollen",
      fixed = TRUE
    )
    testthat::expect_match(
      command_supplied,
      "minimum_proportion = config_threshold_test",
      fixed = TRUE
    )
  }
)

# -- Arguments -------------------------------------------------------------

testthat::test_that(
  "FT pipe factory validates the minimum proportion expression",
  {
    testthat::expect_error(
      make_pipe_segment_ft_classification_continental(
        minimum_proportion_expr = 0.01
      ),
      regexp = "unevaluated expression"
    )
  }
)
