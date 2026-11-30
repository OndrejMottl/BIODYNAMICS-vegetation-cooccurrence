source(
  here::here(
    "R/Pipelines/_pipes/_helpers/make_community_filter_targets.R"
  )
)


testthat::test_that(
  "make_community_filter_targets() returns the expected targets",
  {
    list_targets <-
      make_community_filter_targets("data_community_classified")

    testthat::expect_length(list_targets, 4L)

    vec_is_target <-
      base::vapply(
        list_targets,
        function(x) {
          base::inherits(x, "tar_target")
        },
        logical(1)
      )

    testthat::expect_true(base::all(vec_is_target))

    vec_target_names <-
      base::vapply(
        list_targets,
        function(x) {
          x[["name"]]
        },
        character(1)
      )

    testthat::expect_identical(
      vec_target_names,
      c(
        "data_community_rare_filtered",
        "data_community_filtered_cores",
        "data_community_filtered_samples",
        "data_community_analysis_subset"
      )
    )
  }
)

testthat::test_that(
  "make_community_filter_targets() injects the supplied input symbol",
  {
    list_targets <-
      make_community_filter_targets("data_community_classified")

    command_string <-
      list_targets[[1]][["command"]][["string"]]

    testthat::expect_match(
      command_string,
      "data_community_classified",
      fixed = TRUE
    )

    testthat::expect_false(
      base::grepl(
        pattern = "input_name",
        x = command_string,
        fixed = TRUE
      )
    )
  }
)

testthat::test_that(
  "make_community_filter_targets() keeps the pollen threshold by default",
  {
    list_targets <-
      make_community_filter_targets(input_name = "data_community_classified")

    target_expected <-
      targets::tar_target_raw(
        name = "data_community_rare_filtered",
        command = quote(
          filter_community_by_minimum_proportion(
            data_community = data_community_classified,
            minimum_proportion = purrr::chuck(
              config_data_processing,
              "minimal_proportion_of_pollen"
            )
          )
        )
      )

    testthat::expect_identical(
      list_targets[[1L]][["command"]][["hash"]],
      target_expected[["command"]][["hash"]]
    )
  }
)

testthat::test_that(
  "make_community_filter_targets() injects a supplied minimum proportion",
  {
    list_targets <-
      make_community_filter_targets(
        input_name = "data_community_by_resolution",
        minimum_proportion_expr = quote(
          config_minimal_relative_abundance_plots
        )
      )

    command_string <-
      list_targets[[1L]][["command"]][["string"]]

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
  "make_community_filter_targets() validates the minimum proportion",
  {
    testthat::expect_error(
      make_community_filter_targets(
        input_name = "data_community_classified",
        minimum_proportion_expr = 0.01
      ),
      regexp = "unevaluated expression"
    )
  }
)
