testthat::test_that(
  "resolve_temporal_slice_availability() validates inputs",
  {
    data_slice_status <-
      tibble::tibble(
        slice_id = "timeslice_500",
        status = "ok",
        reason_code = NA_character_,
        root_target = NA_character_,
        root_error = NA_character_,
        model_source = NA_character_
      )

    data_target_meta <-
      tibble::tibble(
        name = "list_jsdm_variance_partition_timeslice_500",
        error = NA_character_
      )

    testthat::expect_error(
      resolve_temporal_slice_availability(
        data_slice_status = dplyr::select(data_slice_status, -"status"),
        data_target_meta = data_target_meta
      ),
      regexp = "data_slice_status"
    )

    testthat::expect_error(
      resolve_temporal_slice_availability(
        data_slice_status = dplyr::bind_rows(
          data_slice_status,
          data_slice_status
        ),
        data_target_meta = data_target_meta
      ),
      regexp = "slice_id"
    )

    testthat::expect_error(
      resolve_temporal_slice_availability(
        data_slice_status = data_slice_status,
        data_target_meta = dplyr::select(data_target_meta, -"error")
      ),
      regexp = "data_target_meta"
    )

    testthat::expect_error(
      resolve_temporal_slice_availability(
        data_slice_status = data_slice_status,
        data_target_meta = data_target_meta,
        data_slice_coverage = tibble::tibble(slice_id = "timeslice_500")
      ),
      regexp = "data_slice_coverage"
    )

    testthat::expect_error(
      resolve_temporal_slice_availability(
        data_slice_status = data_slice_status,
        data_target_meta = data_target_meta,
        vec_excluded_slice_ids = 1
      ),
      regexp = "vec_excluded_slice_ids"
    )

    testthat::expect_error(
      resolve_temporal_slice_availability(
        data_slice_status = data_slice_status,
        data_target_meta = data_target_meta,
        terminal_target_prefix = base::c("a", "b")
      ),
      regexp = "terminal_target_prefix"
    )
  }
)

testthat::test_that(
  "resolve_temporal_slice_availability() returns one row per slice",
  {
    res <-
      resolve_temporal_slice_availability(
        data_slice_status = tibble::tibble(
          slice_id = base::c("timeslice_500", "timeslice_1000"),
          status = "ok",
          reason_code = NA_character_,
          root_target = NA_character_,
          root_error = NA_character_,
          model_source = NA_character_
        ),
        data_target_meta = tibble::tibble(
          name = base::c(
            "list_jsdm_variance_partition_timeslice_500",
            "list_jsdm_variance_partition_timeslice_1000"
          ),
          error = NA_character_
        )
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(
      base::colnames(res),
      base::c(
        "slice_id",
        "availability_status",
        "infeasibility_reason",
        "root_target",
        "model_error",
        "coverage_category"
      )
    )
    testthat::expect_equal(
      res[["slice_id"]],
      base::c("timeslice_500", "timeslice_1000")
    )
    testthat::expect_equal(
      res[["availability_status"]],
      base::rep("available", 2L)
    )
    testthat::expect_equal(
      res[["coverage_category"]],
      base::rep(NA_character_, 2L)
    )
  }
)

testthat::test_that(
  "resolve_temporal_slice_availability() applies the slice rules in order",
  {
    vec_slice_ids <-
      base::c(
        "timeslice_0",
        "timeslice_500",
        "timeslice_1000",
        "timeslice_1500",
        "timeslice_2000",
        "timeslice_2500",
        "timeslice_3000"
      )

    data_slice_status <-
      tibble::tibble(
        slice_id = vec_slice_ids,
        status = base::c(
          "expected_infeasible",
          "outside_window",
          "ok",
          "no_model",
          "ok",
          "ok",
          "unexpected_error"
        ),
        reason_code = base::c(
          "excluded_in_configuration",
          "outside_modelled_window",
          NA_character_,
          "full_model_infeasible",
          NA_character_,
          NA_character_,
          "unclassified_error"
        ),
        root_target = base::c(
          base::rep(NA_character_, 6L),
          "mod_jsdm_timeslice_3000"
        ),
        root_error = base::c(
          base::rep(NA_character_, 6L),
          "out of memory"
        ),
        model_source = base::c(
          NA_character_,
          NA_character_,
          "low_coverage",
          "none",
          "main",
          "main",
          "main"
        )
      )

    data_target_meta <-
      tibble::tibble(
        name = stringr::str_c(
          "list_jsdm_variance_partition_",
          base::c(
            "timeslice_0",
            "timeslice_500",
            "timeslice_1000",
            "timeslice_1500",
            "timeslice_2000",
            "timeslice_3000"
          )
        ),
        error = base::c(
          base::rep(NA_character_, 5L),
          "out of memory"
        )
      )

    data_slice_coverage <-
      tibble::tibble(
        slice_id = base::c(
          "timeslice_1000",
          "timeslice_1500",
          "timeslice_2000",
          "timeslice_2500",
          "timeslice_3000"
        ),
        coverage_category = base::c(
          "low",
          "not_possible",
          "excellent",
          "good",
          "good"
        )
      )

    res <-
      resolve_temporal_slice_availability(
        data_slice_status = data_slice_status,
        data_target_meta = data_target_meta,
        data_slice_coverage = data_slice_coverage,
        vec_excluded_slice_ids = "timeslice_0"
      )

    testthat::expect_equal(res[["slice_id"]], vec_slice_ids)
    testthat::expect_equal(
      res[["availability_status"]],
      base::c(
        "expected_infeasible",
        "outside_window",
        "available",
        "no_model",
        "available",
        "missing_model",
        "unexpected_error"
      )
    )
    testthat::expect_equal(
      res[["infeasibility_reason"]],
      base::c(
        "excluded_in_configuration",
        "outside_modelled_window",
        NA_character_,
        "full_model_infeasible",
        NA_character_,
        NA_character_,
        "unclassified_error"
      )
    )
    testthat::expect_equal(
      res[["root_target"]],
      base::c(
        base::rep(NA_character_, 5L),
        "list_jsdm_variance_partition_timeslice_2500",
        "mod_jsdm_timeslice_3000"
      )
    )
    testthat::expect_equal(
      res[["coverage_category"]],
      base::c(
        "not_possible",
        NA_character_,
        "low",
        "not_possible",
        "excellent",
        "not_possible",
        "not_possible"
      )
    )
  }
)

testthat::test_that(
  "a slice stopped upstream is not possible despite retired-target errors",
  {
    # Asia 0 ka: too few samples in the current pipeline, plus an old error
    #   of a target that no longer exists. The terminal target is built
    #   holding NULL without an error.
    data_target_meta <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_0",
          "model_jsdm_timeslice_0",
          "list_jsdm_variance_partition_timeslice_0",
          "list_jsdm_variance_partition_timeslice_500"
        ),
        error = base::c(
          "Too few samples in this time slice to proceed with data.",
          "ZeroDivisionError: division by zero",
          NA_character_,
          NA_character_
        )
      )

    data_slice_coverage <-
      tibble::tibble(
        slice_id = "timeslice_500",
        model_source = "low_coverage",
        selection_status_low_coverage = "selected",
        coverage_category = "low"
      )

    data_slice_status <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_meta,
        vec_slice_ids = base::c("timeslice_0", "timeslice_500"),
        vec_current_target_names = base::c(
          "data_sample_ids_checked_timeslice_0",
          "list_jsdm_variance_partition_timeslice_0",
          "list_jsdm_variance_partition_timeslice_500"
        ),
        data_slice_coverage = data_slice_coverage
      )

    res <-
      resolve_temporal_slice_availability(
        data_slice_status = data_slice_status,
        data_target_meta = data_target_meta,
        data_slice_coverage = data_slice_coverage
      )

    testthat::expect_equal(
      res[["availability_status"]],
      base::c("expected_infeasible", "available")
    )
    testthat::expect_equal(
      res[["infeasibility_reason"]],
      base::c("insufficient_samples", NA_character_)
    )
    testthat::expect_equal(
      res[["coverage_category"]],
      base::c("not_possible", "low")
    )
  }
)

testthat::test_that(
  "a failed main-route fit is not available, with or without categories",
  {
    # The pipeline runs with error = "null": a failed fit leaves the
    #   terminal target built, holding NULL without an error.
    data_slice_status <-
      tibble::tibble(
        slice_id = base::c("timeslice_500", "timeslice_1000"),
        status = base::c("unexpected_error", "ok"),
        reason_code = base::c("unclassified_error", NA_character_),
        root_target = base::c("mod_jsdm_timeslice_500", NA_character_),
        root_error = base::c("out of memory", NA_character_),
        model_source = "main"
      )

    data_target_meta <-
      tibble::tibble(
        name = base::c(
          "mod_jsdm_timeslice_500",
          "list_jsdm_variance_partition_timeslice_500",
          "list_jsdm_variance_partition_timeslice_1000"
        ),
        error = base::c("out of memory", NA_character_, NA_character_)
      )

    res_coverage <-
      resolve_temporal_slice_availability(
        data_slice_status = data_slice_status,
        data_target_meta = data_target_meta,
        data_slice_coverage = tibble::tibble(
          slice_id = base::c("timeslice_500", "timeslice_1000"),
          coverage_category = "excellent"
        )
      )

    res_no_coverage <-
      resolve_temporal_slice_availability(
        data_slice_status = dplyr::mutate(
          data_slice_status,
          model_source = NA_character_
        ),
        data_target_meta = data_target_meta
      )

    testthat::expect_equal(
      res_coverage[["availability_status"]],
      base::c("unexpected_error", "available")
    )
    testthat::expect_equal(
      res_coverage[["model_error"]],
      base::c("out of memory", NA_character_)
    )
    testthat::expect_equal(
      res_coverage[["coverage_category"]],
      base::c("not_possible", "excellent")
    )
    testthat::expect_equal(
      res_no_coverage[["availability_status"]],
      base::c("unexpected_error", "available")
    )
  }
)
