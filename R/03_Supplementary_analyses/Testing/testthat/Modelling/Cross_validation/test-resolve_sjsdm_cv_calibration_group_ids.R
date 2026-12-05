testthat::test_that(
  "resolve_sjsdm_cv_calibration_group_ids() returns all for empty text",
  {
    res_empty <-
      resolve_sjsdm_cv_calibration_group_ids(group_ids_text = "")
    res_blank <-
      resolve_sjsdm_cv_calibration_group_ids(group_ids_text = "   ")

    testthat::expect_identical(
      res_empty,
      base::c(
        "paleo_spatial_genus",
        "paleo_spatial_family",
        "paleo_spatial_functional_type",
        "modern_spatial_genus",
        "modern_spatial_family",
        "modern_spatial_functional_type",
        "paleo_temporal_genus"
      )
    )
    testthat::expect_identical(res_blank, res_empty)
  }
)

testthat::test_that(
  "resolve_sjsdm_cv_calibration_group_ids() keeps the fixed order",
  {
    res <-
      resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = stringr::str_c(
          "paleo_temporal_genus, paleo_spatial_family,",
          "paleo_spatial_genus"
        )
      )

    testthat::expect_identical(
      res,
      base::c(
        "paleo_spatial_genus",
        "paleo_spatial_family",
        "paleo_temporal_genus"
      )
    )
  }
)

testthat::test_that(
  "resolve_sjsdm_cv_calibration_group_ids() accepts one group",
  {
    res <-
      resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = "modern_spatial_functional_type"
      )

    testthat::expect_identical(res, "modern_spatial_functional_type")
  }
)

testthat::test_that(
  "resolve_sjsdm_cv_calibration_group_ids() reads the variable",
  {
    res <-
      withr::with_envvar(
        new = base::c(
          BIODYNAMICS_CALIBRATION_GROUP_IDS =
            "paleo_spatial_family,paleo_spatial_genus"
        ),
        code = resolve_sjsdm_cv_calibration_group_ids()
      )
    res_unset <-
      withr::with_envvar(
        new = base::c(BIODYNAMICS_CALIBRATION_GROUP_IDS = NA),
        code = resolve_sjsdm_cv_calibration_group_ids()
      )

    testthat::expect_identical(
      res,
      base::c("paleo_spatial_genus", "paleo_spatial_family")
    )
    testthat::expect_length(res_unset, 7L)
  }
)

testthat::test_that(
  "resolve_sjsdm_cv_calibration_group_ids() rejects unknown names",
  {
    testthat::expect_error(
      resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = "paleo_spatial_genus,paleo_temporal_family"
      ),
      regexp = "Unknown calibration group: paleo_temporal_family"
    )
    testthat::expect_error(
      resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = "Paleo_spatial_genus"
      ),
      regexp = "Unknown calibration group"
    )
    testthat::expect_error(
      resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = "paleo_spatial"
      ),
      regexp = "Unknown calibration group"
    )
  }
)

testthat::test_that(
  "resolve_sjsdm_cv_calibration_group_ids() rejects empty and repeats",
  {
    testthat::expect_error(
      resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = "paleo_spatial_genus,,paleo_spatial_family"
      ),
      regexp = "must not contain empty names"
    )
    testthat::expect_error(
      resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = "paleo_spatial_genus, paleo_spatial_genus"
      ),
      regexp = "must not repeat a group"
    )
  }
)

testthat::test_that(
  "resolve_sjsdm_cv_calibration_group_ids() validates the input type",
  {
    testthat::expect_error(
      resolve_sjsdm_cv_calibration_group_ids(group_ids_text = NA),
      regexp = "one non-missing string"
    )
    testthat::expect_error(
      resolve_sjsdm_cv_calibration_group_ids(
        group_ids_text = base::c("paleo_spatial_genus", "")
      ),
      regexp = "one non-missing string"
    )
    testthat::expect_error(
      resolve_sjsdm_cv_calibration_group_ids(group_ids_text = 1),
      regexp = "one non-missing string"
    )
  }
)
