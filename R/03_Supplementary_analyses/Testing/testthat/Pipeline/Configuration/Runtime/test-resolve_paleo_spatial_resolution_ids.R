testthat::test_that(
  "resolve_paleo_spatial_resolution_ids() returns all for empty text",
  {
    res_empty <-
      resolve_paleo_spatial_resolution_ids(resolution_ids_text = "")
    res_blank <-
      resolve_paleo_spatial_resolution_ids(resolution_ids_text = "  ")

    testthat::expect_identical(
      res_empty,
      base::c("genus", "family", "functional_type")
    )
    testthat::expect_identical(res_blank, res_empty)
  }
)

testthat::test_that(
  "resolve_paleo_spatial_resolution_ids() keeps the pipeline order",
  {
    res <-
      resolve_paleo_spatial_resolution_ids(
        resolution_ids_text = "family, genus"
      )

    testthat::expect_identical(res, base::c("genus", "family"))
  }
)

testthat::test_that(
  "resolve_paleo_spatial_resolution_ids() accepts a single resolution",
  {
    res <-
      resolve_paleo_spatial_resolution_ids(
        resolution_ids_text = "functional_type"
      )

    testthat::expect_identical(res, "functional_type")
  }
)

testthat::test_that(
  "resolve_paleo_spatial_resolution_ids() reads the environment variable",
  {
    res <-
      withr::with_envvar(
        new = base::c(BIODYNAMICS_PALEO_RESOLUTION_IDS = "genus,family"),
        code = resolve_paleo_spatial_resolution_ids()
      )

    testthat::expect_identical(res, base::c("genus", "family"))
  }
)

testthat::test_that(
  "resolve_paleo_spatial_resolution_ids() rejects unknown names",
  {
    testthat::expect_error(
      resolve_paleo_spatial_resolution_ids(
        resolution_ids_text = "genus,ft_modern"
      ),
      regexp = "Unknown fossil spatial resolution: ft_modern"
    )
    testthat::expect_error(
      resolve_paleo_spatial_resolution_ids(
        resolution_ids_text = "Genus"
      ),
      regexp = "Unknown fossil spatial resolution"
    )
  }
)

testthat::test_that(
  "resolve_paleo_spatial_resolution_ids() rejects empty and repeated names",
  {
    testthat::expect_error(
      resolve_paleo_spatial_resolution_ids(
        resolution_ids_text = "genus,,family"
      ),
      regexp = "must not contain empty names"
    )
    testthat::expect_error(
      resolve_paleo_spatial_resolution_ids(
        resolution_ids_text = "genus,genus"
      ),
      regexp = "must not repeat a resolution"
    )
  }
)

testthat::test_that(
  "resolve_paleo_spatial_resolution_ids() validates the input type",
  {
    testthat::expect_error(
      resolve_paleo_spatial_resolution_ids(resolution_ids_text = NA),
      regexp = "one non-missing string"
    )
    testthat::expect_error(
      resolve_paleo_spatial_resolution_ids(
        resolution_ids_text = base::c("genus", "family")
      ),
      regexp = "one non-missing string"
    )
    testthat::expect_error(
      resolve_paleo_spatial_resolution_ids(resolution_ids_text = 1),
      regexp = "one non-missing string"
    )
  }
)
