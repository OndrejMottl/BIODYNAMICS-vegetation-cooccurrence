testthat::test_that(
  "prepare_spatial_variance_penalty_panels() splits the resolutions",
  {
    data_plot <-
      tibble::tibble(
        scale_id = base::c("a", "b", "c", "d", "e"),
        resolution_label = base::factor(
          base::c("Family", "Genus", "Genus", "Genus", "Family"),
          levels = base::c("Genus", "Family", "Functional type")
        ),
        penalty_form = base::c(
          "ridge",
          "ridge",
          "none",
          "production_kept",
          "production_kept"
        )
      )

    res <-
      prepare_spatial_variance_penalty_panels(data_plot = data_plot)

    testthat::expect_identical(
      dplyr::pull(res, "scale_id"),
      base::c("a", "b", "c")
    )
    testthat::expect_identical(
      base::as.character(dplyr::pull(res, "resolution_label")),
      base::c(
        "Family\nridge penalty",
        "Genus\nridge penalty",
        "Genus\nno penalty"
      )
    )
    testthat::expect_identical(
      base::levels(dplyr::pull(res, "resolution_label")),
      base::c(
        "Genus\nno penalty",
        "Genus\nridge penalty",
        "Family\nridge penalty"
      )
    )
    testthat::expect_identical(base::names(res), base::names(data_plot))
  }
)

testthat::test_that(
  "prepare_spatial_variance_penalty_panels() validates its input",
  {
    data_plot <-
      tibble::tibble(
        resolution_label = base::factor("Genus"),
        penalty_form = "ridge"
      )

    testthat::expect_error(
      prepare_spatial_variance_penalty_panels(data_plot = "text"),
      regexp = "data_plot"
    )
    testthat::expect_error(
      prepare_spatial_variance_penalty_panels(
        data_plot = dplyr::select(data_plot, -"penalty_form")
      ),
      regexp = "penalty_form"
    )
    testthat::expect_error(
      prepare_spatial_variance_penalty_panels(
        data_plot = dplyr::mutate(data_plot, resolution_label = "Genus")
      ),
      regexp = "factor"
    )
    # A unit without a known penalty form belongs to no panel.
    testthat::expect_error(
      prepare_spatial_variance_penalty_panels(
        data_plot = dplyr::mutate(data_plot, penalty_form = NA_character_)
      ),
      regexp = "penalty form"
    )
  }
)
