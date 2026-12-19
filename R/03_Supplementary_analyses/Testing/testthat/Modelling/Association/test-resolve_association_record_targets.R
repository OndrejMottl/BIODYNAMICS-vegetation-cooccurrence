testthat::test_that(
  "resolve_association_record_targets() names spatial targets",
  {
    res <-
      resolve_association_record_targets(
        model_family = base::c("paleo_spatial", "modern_spatial"),
        resolution_id = base::c("family", "ft_modern"),
        age = base::c(NA_real_, NA_real_),
        model_source = base::c("main", "main")
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(
        "model_target_name",
        "input_target_name",
        "sample_ids_target_name",
        "regularization_target_name"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, model_target_name),
      base::c("mod_jsdm_selected_family", "mod_jsdm_selected_ft_modern")
    )
    testthat::expect_equal(
      dplyr::pull(res, input_target_name),
      base::c("data_model_input_family", "data_model_input_ft_modern")
    )
    testthat::expect_equal(
      dplyr::pull(res, sample_ids_target_name),
      base::c("data_sample_ids_family", "data_sample_ids_ft_modern")
    )
    testthat::expect_equal(
      dplyr::pull(res, regularization_target_name),
      base::c(
        "data_sjsdm_regularization_selection_for_fit_family",
        "data_sjsdm_regularization_selection_for_fit_ft_modern"
      )
    )
  }
)

testthat::test_that(
  "resolve_association_record_targets() names temporal routes",
  {
    res <-
      resolve_association_record_targets(
        model_family = base::rep("paleo_temporal", 3L),
        resolution_id = base::rep("genus", 3L),
        age = base::c(500, 16500, 20000),
        model_source = base::c("main", "low_coverage", "none")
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
      dplyr::pull(res, input_target_name),
      base::c(
        "data_model_input_timeslice_500",
        "data_model_input_timeslice_16500",
        NA_character_
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, sample_ids_target_name),
      base::c(
        "data_sample_ids_timeslice_500",
        "data_sample_ids_timeslice_16500",
        NA_character_
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, regularization_target_name),
      base::c(
        "data_sjsdm_regularization_selection_for_fit_timeslice_500",
        "data_low_coverage_regularization_selection_timeslice_16500",
        NA_character_
      )
    )
  }
)

testthat::test_that(
  "resolve_association_record_targets() names June archive targets",
  {
    res <-
      resolve_association_record_targets(
        model_family = base::c("paleo_temporal", "paleo_temporal"),
        resolution_id = base::c("genus", "genus"),
        age = base::c(1000, 100000),
        model_source = base::c("main", "main"),
        target_naming = "june_archive"
      )

    testthat::expect_equal(
      dplyr::pull(res, model_target_name),
      base::c(
        "model_jsdm_selected_timeslice_1000",
        "model_jsdm_selected_timeslice_100000"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, regularization_target_name),
      base::c(NA_character_, NA_character_)
    )
  }
)

testthat::test_that(
  "resolve_association_record_targets() rejects invalid inputs",
  {
    testthat::expect_error(
      resolve_association_record_targets(
        model_family = "paleo_core",
        resolution_id = "genus",
        age = 0,
        model_source = "main"
      ),
      regexp = "`model_family`"
    )

    testthat::expect_error(
      resolve_association_record_targets(
        model_family = "paleo_spatial",
        resolution_id = base::c("genus", "family"),
        age = 0,
        model_source = "main"
      ),
      regexp = "`resolution_id`"
    )

    testthat::expect_error(
      resolve_association_record_targets(
        model_family = "paleo_temporal",
        resolution_id = "genus",
        age = 500,
        model_source = "pooled"
      ),
      regexp = "`model_source`"
    )

    testthat::expect_error(
      resolve_association_record_targets(
        model_family = "paleo_spatial",
        resolution_id = "genus",
        age = NA_real_,
        model_source = "low_coverage"
      ),
      regexp = "Spatial records"
    )

    testthat::expect_error(
      resolve_association_record_targets(
        model_family = "paleo_temporal",
        resolution_id = "genus",
        age = 250.5,
        model_source = "main"
      ),
      regexp = "whole, non-negative"
    )

    testthat::expect_error(
      resolve_association_record_targets(
        model_family = "paleo_spatial",
        resolution_id = "genus",
        age = NA_real_,
        model_source = "main",
        target_naming = "june_archive"
      ),
      regexp = "june_archive"
    )

    testthat::expect_error(
      resolve_association_record_targets(
        model_family = "paleo_temporal",
        resolution_id = "genus",
        age = 500,
        model_source = "main",
        target_naming = "october"
      ),
      regexp = "`target_naming`"
    )
  }
)
