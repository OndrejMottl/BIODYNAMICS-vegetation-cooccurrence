testthat::test_that(
  "build_manuscript_palette() returns stable semantic mappings",
  {
    vec_components <-
      build_manuscript_palette("variance_component")
    vec_sources <-
      build_manuscript_palette("data_source")

    testthat::expect_named(
      vec_components,
      base::c(
        "Biotic co-occurrence",
        "Climate",
        "Spatial",
        "Unexplained"
      )
    )
    testthat::expect_named(
      vec_sources,
      base::c("Paleo", "Modern")
    )
    testthat::expect_length(
      base::unique(vec_components),
      base::length(vec_components)
    )
  }
)

testthat::test_that(
  "build_manuscript_palette() maps covariance penalty classes",
  {
    vec_penalty <-
      build_manuscript_palette("covariance_penalty")

    vec_used_elsewhere <-
      base::c(
        "variance_component",
        "data_source",
        "taxonomic_resolution",
        "continent",
        "availability"
      ) |>
      purrr::map(.f = ~ build_manuscript_palette(.x)) |>
      purrr::list_c()

    testthat::expect_named(
      vec_penalty,
      base::c("both_unpenalised", "mixed", "both_penalised")
    )
    testthat::expect_length(base::unique(vec_penalty), 3L)
    testthat::expect_false(base::any(vec_penalty %in% vec_used_elsewhere))
  }
)

testthat::test_that(
  "build_manuscript_palette() gives similarity modes their own colours",
  {
    vec_mode <-
      build_manuscript_palette(domain = "similarity_mode")

    vec_used_elsewhere <-
      base::c(
        "variance_component",
        "data_source",
        "taxonomic_resolution",
        "continent",
        "availability",
        "covariance_penalty"
      ) |>
      purrr::map(.f = ~ build_manuscript_palette(domain = .x)) |>
      purrr::list_c()

    testthat::expect_named(
      vec_mode,
      base::c("shared", "union_zero", "rarefied")
    )
    testthat::expect_length(base::unique(vec_mode), 3L)
    testthat::expect_false(base::any(vec_mode %in% vec_used_elsewhere))
  }
)

testthat::test_that(
  "build_manuscript_palette() rejects unsupported domains",
  {
    testthat::expect_error(
      build_manuscript_palette("decorative"),
      "arg"
    )
  }
)
