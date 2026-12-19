testthat::test_that(
  "build_association_record_index() expands stores and slices",
  {
    data_spatial_store_index <-
      tibble::tibble(
        data_source = base::c("paleo", "modern"),
        scale = base::c("local", "local"),
        scale_id = base::c("eu_r001_l001", "eu_r001_l001"),
        pipeline_name = base::c(
          "pipeline_paleo_spatial_resolution",
          "pipeline_modern_spatial_resolution"
        ),
        store_path = base::c("store_paleo", "store_modern"),
        store_exists = base::c(TRUE, FALSE)
      )

    data_temporal_slice_index <-
      tibble::tibble(
        continent_id = base::c("europe", "europe", "europe"),
        store_path = "store_temporal",
        store_exists = TRUE,
        age = base::c(500, 16500, 20000),
        model_source = base::c("main", "low_coverage", "none"),
        coverage_category = base::c("excellent", "low", "not_possible")
      )

    data_spatial_grid <-
      tibble::tibble(
        scale_id = base::c("europe", "eu_r001_l001"),
        scale = base::c("continental", "local"),
        continent_id = base::c("europe", "europe"),
        x_min = base::c(-10, 0),
        x_max = base::c(40, 2),
        y_min = base::c(35, 50),
        y_max = base::c(70, 52)
      )

    data_resolution_plan <-
      tibble::tibble(
        data_source = base::c("paleo", "paleo", "modern"),
        resolution_id = base::c("genus", "functional_type", "genus"),
        record_status_planned = base::c(
          "read",
          "outdated_awaiting_rebuild",
          "outdated_awaiting_rebuild"
        )
      )

    res <-
      build_association_record_index(
        data_spatial_store_index = data_spatial_store_index,
        data_temporal_slice_index = data_temporal_slice_index,
        data_spatial_grid = data_spatial_grid,
        data_resolution_plan = data_resolution_plan
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 6L)
    testthat::expect_equal(
      base::colnames(res),
      base::c(
        "record_id",
        "model_family",
        "continent_id",
        "tier",
        "unit_id",
        "resolution_id",
        "age",
        "model_source",
        "coverage_category",
        "record_status_planned",
        "store_path",
        "store_exists",
        "unit_centroid_long",
        "unit_centroid_lat",
        "model_target_name",
        "input_target_name",
        "sample_ids_target_name",
        "regularization_target_name",
        "related_target_suffix"
      )
    )
    testthat::expect_equal(
      base::anyDuplicated(dplyr::pull(res, record_id)),
      0L
    )

    data_paleo_genus <-
      res |>
      dplyr::filter(
        model_family == "paleo_spatial",
        resolution_id == "genus"
      )

    testthat::expect_equal(
      dplyr::pull(data_paleo_genus, record_id),
      "paleo_spatial__eu_r001_l001__genus"
    )
    testthat::expect_equal(dplyr::pull(data_paleo_genus, tier), "local")
    testthat::expect_equal(
      dplyr::pull(data_paleo_genus, record_status_planned),
      "read"
    )
    testthat::expect_equal(
      dplyr::pull(data_paleo_genus, unit_centroid_long),
      1
    )
    testthat::expect_equal(
      dplyr::pull(data_paleo_genus, unit_centroid_lat),
      51
    )
    testthat::expect_equal(
      dplyr::pull(data_paleo_genus, model_target_name),
      "mod_jsdm_selected_genus"
    )

    data_flagged <-
      res |>
      dplyr::filter(
        record_status_planned == "outdated_awaiting_rebuild"
      )

    testthat::expect_setequal(
      dplyr::pull(data_flagged, record_id),
      base::c(
        "paleo_spatial__eu_r001_l001__functional_type",
        "modern_spatial__eu_r001_l001__genus"
      )
    )
  }
)

testthat::test_that(
  "build_association_record_index() describes temporal slices",
  {
    data_temporal_slice_index <-
      tibble::tibble(
        continent_id = base::c("europe", "europe", "europe"),
        store_path = "store_temporal",
        store_exists = TRUE,
        age = base::c(500, 16500, 20000),
        model_source = base::c("main", "low_coverage", "none"),
        coverage_category = base::c("excellent", "low", "not_possible")
      )

    data_spatial_grid <-
      tibble::tibble(
        scale_id = "europe",
        scale = "continental",
        continent_id = "europe",
        x_min = -10,
        x_max = 40,
        y_min = 35,
        y_max = 70
      )

    res <-
      build_association_record_index(
        data_spatial_store_index = tibble::tibble(
          data_source = base::character(),
          scale = base::character(),
          scale_id = base::character(),
          store_path = base::character(),
          store_exists = base::logical()
        ),
        data_temporal_slice_index = data_temporal_slice_index,
        data_spatial_grid = data_spatial_grid,
        data_resolution_plan = tibble::tibble(
          data_source = "paleo",
          resolution_id = "genus",
          record_status_planned = "read"
        )
      )

    testthat::expect_equal(
      dplyr::pull(res, record_id),
      base::c(
        "paleo_temporal__europe__genus__timeslice_500",
        "paleo_temporal__europe__genus__timeslice_16500",
        "paleo_temporal__europe__genus__timeslice_20000"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, record_status_planned),
      base::c("read", "read", "not_possible")
    )
    testthat::expect_equal(
      dplyr::pull(res, tier),
      base::rep("continental", 3L)
    )
    testthat::expect_equal(
      dplyr::pull(res, unit_centroid_long),
      base::rep(15, 3L)
    )
    testthat::expect_equal(
      dplyr::pull(res, coverage_category),
      base::c("excellent", "low", "not_possible")
    )
    testthat::expect_equal(
      dplyr::pull(res, model_target_name),
      base::c(
        "mod_jsdm_selected_timeslice_500",
        "mod_low_coverage_jsdm_selected_timeslice_16500",
        NA_character_
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, related_target_suffix),
      base::c("timeslice_500", "timeslice_16500", "timeslice_20000")
    )
  }
)

testthat::test_that(
  "build_association_record_index() passes June archive naming",
  {
    res <-
      build_association_record_index(
        data_spatial_store_index = tibble::tibble(
          data_source = base::character(),
          scale = base::character(),
          scale_id = base::character(),
          store_path = base::character(),
          store_exists = base::logical()
        ),
        data_temporal_slice_index = tibble::tibble(
          continent_id = "america",
          store_path = "store_june",
          store_exists = TRUE,
          age = 1000,
          model_source = "main",
          coverage_category = NA_character_
        ),
        data_spatial_grid = tibble::tibble(
          scale_id = "america",
          continent_id = "america",
          x_min = -130,
          x_max = -60,
          y_min = 30,
          y_max = 70
        ),
        data_resolution_plan = tibble::tibble(
          data_source = "paleo",
          resolution_id = "genus",
          record_status_planned = "read"
        ),
        temporal_target_naming = "june_archive"
      )

    testthat::expect_equal(
      dplyr::pull(res, model_target_name),
      "model_jsdm_selected_timeslice_1000"
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res, regularization_target_name))
    )
  }
)

testthat::test_that(
  "build_association_record_index() rejects invalid inputs",
  {
    data_empty_spatial <-
      tibble::tibble(
        data_source = base::character(),
        scale = base::character(),
        scale_id = base::character(),
        store_path = base::character(),
        store_exists = base::logical()
      )

    data_slice <-
      tibble::tibble(
        continent_id = "asia",
        store_path = "store_temporal",
        store_exists = TRUE,
        age = 500,
        model_source = "main",
        coverage_category = "good"
      )

    data_grid <-
      tibble::tibble(
        scale_id = "europe",
        continent_id = "europe",
        x_min = -10,
        x_max = 40,
        y_min = 35,
        y_max = 70
      )

    data_plan <-
      tibble::tibble(
        data_source = "paleo",
        resolution_id = "genus",
        record_status_planned = "read"
      )

    testthat::expect_error(
      build_association_record_index(
        data_spatial_store_index = base::list(),
        data_temporal_slice_index = data_slice,
        data_spatial_grid = data_grid,
        data_resolution_plan = data_plan
      ),
      regexp = "`data_spatial_store_index`"
    )

    testthat::expect_error(
      build_association_record_index(
        data_spatial_store_index = data_empty_spatial,
        data_temporal_slice_index = dplyr::select(data_slice, -"age"),
        data_spatial_grid = data_grid,
        data_resolution_plan = data_plan
      ),
      regexp = "`data_temporal_slice_index`"
    )

    testthat::expect_error(
      build_association_record_index(
        data_spatial_store_index = data_empty_spatial,
        data_temporal_slice_index = data_slice,
        data_spatial_grid = data_grid,
        data_resolution_plan = dplyr::mutate(
          data_plan,
          record_status_planned = "skip"
        )
      ),
      regexp = "`data_resolution_plan`"
    )

    testthat::expect_error(
      build_association_record_index(
        data_spatial_store_index = data_empty_spatial,
        data_temporal_slice_index = data_slice,
        data_spatial_grid = data_grid,
        data_resolution_plan = data_plan
      ),
      regexp = "no bounding box"
    )

    testthat::expect_error(
      build_association_record_index(
        data_spatial_store_index = data_empty_spatial,
        data_temporal_slice_index = dplyr::bind_rows(
          dplyr::mutate(data_slice, continent_id = "europe"),
          dplyr::mutate(data_slice, continent_id = "europe")
        ),
        data_spatial_grid = data_grid,
        data_resolution_plan = data_plan
      ),
      regexp = "duplicated"
    )

    testthat::expect_error(
      build_association_record_index(
        data_spatial_store_index = data_empty_spatial,
        data_temporal_slice_index = data_slice[0L, ],
        data_spatial_grid = data_grid,
        data_resolution_plan = data_plan
      ),
      regexp = "At least one"
    )
  }
)
