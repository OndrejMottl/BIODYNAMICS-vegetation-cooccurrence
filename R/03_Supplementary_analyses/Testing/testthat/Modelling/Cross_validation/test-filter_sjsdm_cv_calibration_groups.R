testthat::test_that(
  "filter_sjsdm_cv_calibration_groups() keeps in-scope groups only",
  {
    data_source <-
      tibble::tibble(
        analysis_id = base::c(
          "modern_spatial", "paleo_spatial", "paleo_spatial",
          "paleo_temporal", "paleo_spatial"
        ),
        resolution_id = base::c(
          "genus", "functional_type", "genus", "genus", "family"
        ),
        scale_id = base::c("europe", "eu_r001", "eu_r002", "asia", "am_r001"),
        value = base::c(1, 2, 3, 4, 5)
      )

    res <-
      filter_sjsdm_cv_calibration_groups(
        data_source = data_source,
        vec_group_ids = base::c(
          "paleo_spatial_genus",
          "paleo_spatial_family",
          "paleo_temporal_genus"
        )
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_identical(
      base::colnames(res),
      base::colnames(data_source)
    )
    testthat::expect_identical(
      dplyr::pull(res, scale_id),
      base::c("eu_r002", "asia", "am_r001")
    )
  }
)

testthat::test_that(
  "filter_sjsdm_cv_calibration_groups() returns input for all groups",
  {
    data_source <-
      tibble::tibble(
        analysis_id = base::c("modern_spatial", "paleo_temporal"),
        resolution_id = base::c("functional_type", "genus"),
        scale_id = base::c("eu_r001_l001", "europe")
      )

    res <-
      filter_sjsdm_cv_calibration_groups(
        data_source = data_source,
        vec_group_ids = resolve_sjsdm_cv_calibration_group_ids(
          group_ids_text = ""
        )
      )

    testthat::expect_identical(res, data_source)
  }
)

testthat::test_that(
  "filter_sjsdm_cv_calibration_groups() keeps zero rows typed",
  {
    data_source <-
      tibble::tibble(
        analysis_id = "modern_spatial",
        resolution_id = "genus",
        scale_id = "europe"
      )

    res <-
      filter_sjsdm_cv_calibration_groups(
        data_source = data_source,
        vec_group_ids = "paleo_spatial_genus"
      )

    testthat::expect_equal(base::nrow(res), 0L)
    testthat::expect_identical(
      base::colnames(res),
      base::colnames(data_source)
    )
  }
)

testthat::test_that(
  "filter_sjsdm_cv_calibration_groups() validates its inputs",
  {
    data_source <-
      tibble::tibble(
        analysis_id = "paleo_spatial",
        resolution_id = "genus"
      )

    testthat::expect_error(
      filter_sjsdm_cv_calibration_groups(
        data_source = base::list(analysis_id = "paleo_spatial"),
        vec_group_ids = "paleo_spatial_genus"
      ),
      regexp = "analysis_id.*resolution_id"
    )
    testthat::expect_error(
      filter_sjsdm_cv_calibration_groups(
        data_source = dplyr::select(data_source, -resolution_id),
        vec_group_ids = "paleo_spatial_genus"
      ),
      regexp = "analysis_id.*resolution_id"
    )
    testthat::expect_error(
      filter_sjsdm_cv_calibration_groups(
        data_source = data_source,
        vec_group_ids = base::character()
      ),
      regexp = "known calibration group"
    )
    testthat::expect_error(
      filter_sjsdm_cv_calibration_groups(
        data_source = data_source,
        vec_group_ids = "paleo_spatial_species"
      ),
      regexp = "known calibration group"
    )
    testthat::expect_error(
      filter_sjsdm_cv_calibration_groups(
        data_source = data_source,
        vec_group_ids = NA_character_
      ),
      regexp = "known calibration group"
    )
  }
)
