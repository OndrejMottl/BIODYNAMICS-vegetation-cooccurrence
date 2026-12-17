testthat::test_that(
  "classify_sjsdm_timeslice_status() labels every slice",
  {
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_0",
          "data_abiotic_wide_timeslice_0",
          "mod_jsdm_timeslice_1000",
          "list_jsdm_variance_partition_timeslice_500"
        ),
        error = base::c(
          stringr::str_c(
            "Too few samples in this time slice to proceed. ",
            "Found 1 sample(s) but at least 10 are required."
          ),
          "data_sample_ids must be a data frame",
          "ZeroDivisionError: division by zero",
          NA_character_
        )
      )

    res <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_errors,
        vec_slice_ids = base::c(
          "timeslice_0",
          "timeslice_500",
          "timeslice_1000",
          "timeslice_20000"
        ),
        vec_window_slice_ids = base::c(
          "timeslice_0",
          "timeslice_500",
          "timeslice_1000"
        )
      )

    testthat::expect_equal(
      res[["status"]],
      base::c("expected_infeasible", "ok", "unexpected_error", "outside_window")
    )
    testthat::expect_equal(res[["age"]], base::c(0, 500, 1000, 20000))
    testthat::expect_equal(res[["reason_code"]][[1L]], "insufficient_samples")
    testthat::expect_equal(
      res[["root_target"]][[3L]],
      "mod_jsdm_timeslice_1000"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() keeps slice suffixes apart",
  {
    res <-
      classify_sjsdm_timeslice_status(
        data_target_errors = tibble::tibble(
          name = "mod_jsdm_timeslice_10",
          error = "failure"
        ),
        vec_slice_ids = base::c("timeslice_0", "timeslice_10")
      )

    testthat::expect_equal(res[["status"]], base::c("ok", "unexpected_error"))
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() reports shared failures separately",
  {
    res <-
      classify_sjsdm_timeslice_status(
        data_target_errors = tibble::tibble(
          name = "data_community_interpolated",
          error = "out of memory"
        ),
        vec_slice_ids = "timeslice_0"
      )

    testthat::expect_equal(base::nrow(res), 2L)
    testthat::expect_true(base::is.na(res[["slice_id"]][[2L]]))
    testthat::expect_equal(res[["status"]][[2L]], "unexpected_error")
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() validates its inputs",
  {
    testthat::expect_error(
      classify_sjsdm_timeslice_status(
        data_target_errors = tibble::tibble(name = "a"),
        vec_slice_ids = "timeslice_0"
      ),
      "name and error"
    )
    testthat::expect_error(
      classify_sjsdm_timeslice_status(
        data_target_errors = NULL,
        vec_slice_ids = character()
      ),
      "non-missing character"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() labels configured exclusions",
  {
    res <-
      classify_sjsdm_timeslice_status(
        data_target_errors = NULL,
        vec_slice_ids = base::c("timeslice_0", "timeslice_500"),
        vec_excluded_slice_ids = "timeslice_0"
      )

    testthat::expect_equal(
      res[["status"]],
      base::c("expected_infeasible", "ok")
    )
    testthat::expect_equal(
      res[["reason_code"]][[1L]],
      "excluded_in_configuration"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() needs the terminal target for ok",
  {
    data_target_meta <-
      tibble::tibble(
        name = base::c(
          "list_jsdm_variance_partition_timeslice_0",
          "list_jsdm_variance_partition_timeslice_500",
          "mod_jsdm_timeslice_1000"
        ),
        error = base::c(NA_character_, "", NA_character_)
      )

    res <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_meta,
        vec_slice_ids = base::c(
          "timeslice_0",
          "timeslice_500",
          "timeslice_1000"
        ),
        terminal_target_prefix = "list_jsdm_variance_partition_"
      )

    testthat::expect_equal(
      res[["status"]],
      base::c("ok", "ok", "not_built")
    )
    testthat::expect_equal(
      res[["reason_code"]][[3L]],
      "terminal_target_missing"
    )
    testthat::expect_equal(
      res[["root_target"]][[3L]],
      "list_jsdm_variance_partition_timeslice_1000"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() rejects a malformed prefix",
  {
    testthat::expect_error(
      classify_sjsdm_timeslice_status(
        data_target_errors = NULL,
        vec_slice_ids = "timeslice_0",
        terminal_target_prefix = base::c("a", "b")
      ),
      regexp = "terminal_target_prefix"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() ignores retired targets",
  {
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "model_jsdm_timeslice_0",
          "mod_jsdm_timeslice_0",
          "list_jsdm_variance_partition_timeslice_0"
        ),
        error = base::c(
          "ZeroDivisionError: division by zero",
          NA_character_,
          NA_character_
        )
      )

    res_all <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_errors,
        vec_slice_ids = "timeslice_0"
      )

    res_current <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_errors,
        vec_slice_ids = "timeslice_0",
        vec_current_target_names = base::c(
          "mod_jsdm_timeslice_0",
          "list_jsdm_variance_partition_timeslice_0"
        )
      )

    testthat::expect_equal(res_all[["status"]], "unexpected_error")
    testthat::expect_equal(res_current[["status"]], "ok")
    testthat::expect_true(base::is.na(res_current[["model_source"]]))
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() uses the slice coverage",
  {
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_sjsdm_regularization_selection_for_fit_timeslice_6500",
          "list_low_coverage_jsdm_variance_partition_timeslice_6500",
          "list_jsdm_variance_partition_timeslice_500",
          "list_jsdm_variance_partition_timeslice_1000",
          "mod_low_coverage_jsdm_timeslice_1500",
          "list_jsdm_variance_partition_timeslice_2000",
          "list_jsdm_variance_partition_timeslice_2500"
        ),
        error = base::c(
          "Tier-pooled feasibility requires one complete tier artifact.",
          NA_character_,
          NA_character_,
          NA_character_,
          "CUDA out of memory",
          NA_character_,
          NA_character_
        )
      )

    data_slice_coverage <-
      tibble::tibble(
        slice_id = base::c(
          "timeslice_6500",
          "timeslice_500",
          "timeslice_1000",
          "timeslice_1500",
          "timeslice_2000",
          "timeslice_2500"
        ),
        model_source = base::c(
          "low_coverage",
          "main",
          "none",
          "low_coverage",
          "none",
          "low_coverage"
        ),
        selection_status_low_coverage = base::c(
          "selected",
          "main_route",
          "full_model_infeasible",
          "selected",
          "regularization_unavailable",
          "selected"
        )
      )

    res <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_errors,
        vec_slice_ids = data_slice_coverage[["slice_id"]],
        terminal_target_prefix = "list_jsdm_variance_partition_",
        data_slice_coverage = data_slice_coverage,
        terminal_target_prefix_low_coverage =
          "list_low_coverage_jsdm_variance_partition_"
      )

    testthat::expect_equal(
      res[["status"]],
      base::c(
        "ok",
        "ok",
        "no_model",
        "unexpected_error",
        "not_built",
        "not_built"
      )
    )
    testthat::expect_equal(
      res[["model_source"]],
      data_slice_coverage[["model_source"]]
    )
    testthat::expect_equal(
      res[["reason_code"]][[1L]],
      "covered_by_low_coverage_model"
    )
    testthat::expect_equal(
      res[["root_target"]][[1L]],
      "data_sjsdm_regularization_selection_for_fit_timeslice_6500"
    )
    testthat::expect_equal(res[["reason_code"]][[3L]], "full_model_infeasible")
    testthat::expect_equal(
      res[["root_target"]][[4L]],
      "mod_low_coverage_jsdm_timeslice_1500"
    )
    testthat::expect_equal(
      res[["reason_code"]][[5L]],
      "low_coverage_regularization_unavailable"
    )
    testthat::expect_equal(
      res[["root_target"]][[6L]],
      "list_low_coverage_jsdm_variance_partition_timeslice_2500"
    )
  }
)

testthat::test_that(
  "a low-coverage model covers main fitting errors but not data errors",
  {
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_sjsdm_regularization_selection_for_fit_timeslice_6500",
          "data_network_metrics_timeslice_6500",
          "list_low_coverage_jsdm_variance_partition_timeslice_6500",
          "data_sjsdm_regularization_selection_for_fit_timeslice_7000",
          "list_low_coverage_jsdm_variance_partition_timeslice_7000"
        ),
        error = base::c(
          "Tier-pooled feasibility requires one complete tier artifact.",
          "subscript out of bounds",
          NA_character_,
          "Tier-pooled feasibility requires one complete tier artifact.",
          NA_character_
        )
      )

    res <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_errors,
        vec_slice_ids = base::c("timeslice_6500", "timeslice_7000"),
        data_slice_coverage = tibble::tibble(
          slice_id = base::c("timeslice_6500", "timeslice_7000"),
          model_source = "low_coverage",
          selection_status_low_coverage = "selected"
        ),
        terminal_target_prefix_low_coverage =
          "list_low_coverage_jsdm_variance_partition_"
      )

    testthat::expect_equal(res[["status"]], base::c("unexpected_error", "ok"))
    testthat::expect_equal(
      res[["root_target"]],
      base::c(
        "data_network_metrics_timeslice_6500",
        "data_sjsdm_regularization_selection_for_fit_timeslice_7000"
      )
    )
    testthat::expect_equal(
      res[["reason_code"]][[2L]],
      "covered_by_low_coverage_model"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() validates the coverage arguments",
  {
    testthat::expect_error(
      classify_sjsdm_timeslice_status(
        data_target_errors = NULL,
        vec_slice_ids = "timeslice_0",
        vec_current_target_names = 1
      ),
      regexp = "vec_current_target_names"
    )

    testthat::expect_error(
      classify_sjsdm_timeslice_status(
        data_target_errors = NULL,
        vec_slice_ids = "timeslice_0",
        data_slice_coverage = tibble::tibble(slice_id = "timeslice_0")
      ),
      regexp = "data_slice_coverage"
    )

    testthat::expect_error(
      classify_sjsdm_timeslice_status(
        data_target_errors = NULL,
        vec_slice_ids = "timeslice_0",
        terminal_target_prefix_low_coverage = base::c("a", "b")
      ),
      regexp = "terminal_target_prefix_low_coverage"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() expects empty main summaries",
  {
    data_target_errors <-
      tibble::tibble(
        name = base::c(
          "data_anova_components_by_age_percentage",
          "list_low_coverage_jsdm_variance_partition_timeslice_500",
          "list_low_coverage_jsdm_variance_partition_timeslice_1000"
        ),
        error = base::c(
          "'data_source' must be a non-empty data frame.",
          NA_character_,
          NA_character_
        )
      )

    res_without_main <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_errors,
        vec_slice_ids = base::c("timeslice_500", "timeslice_1000"),
        data_slice_coverage = tibble::tibble(
          slice_id = base::c("timeslice_500", "timeslice_1000"),
          model_source = base::c("low_coverage", "none"),
          selection_status_low_coverage = base::c(
            "selected",
            "full_model_infeasible"
          )
        ),
        terminal_target_prefix_low_coverage =
          "list_low_coverage_jsdm_variance_partition_"
      )

    res_with_main <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_errors,
        vec_slice_ids = base::c("timeslice_500", "timeslice_1000"),
        data_slice_coverage = tibble::tibble(
          slice_id = base::c("timeslice_500", "timeslice_1000"),
          model_source = base::c("low_coverage", "main"),
          selection_status_low_coverage = base::c(
            "selected",
            "main_route"
          )
        ),
        terminal_target_prefix_low_coverage =
          "list_low_coverage_jsdm_variance_partition_"
      )

    data_shared_without_main <-
      res_without_main |>
      dplyr::filter(base::is.na(.data[["slice_id"]]))
    data_shared_with_main <-
      res_with_main |>
      dplyr::filter(base::is.na(.data[["slice_id"]]))

    testthat::expect_equal(data_shared_without_main[["status"]], "no_model")
    testthat::expect_equal(
      data_shared_without_main[["reason_code"]],
      "no_main_route_models"
    )
    testthat::expect_equal(
      data_shared_without_main[["root_target"]],
      "data_anova_components_by_age_percentage"
    )
    testthat::expect_equal(
      data_shared_with_main[["status"]],
      "unexpected_error"
    )
  }
)

testthat::test_that(
  "classify_sjsdm_timeslice_status() assigns a branch error to its slice",
  {
    # A branch name carries a hash after the slice id; its error belongs to
    #   that slice, not to the shared targets.
    data_target_meta <-
      tibble::tibble(
        name = base::c(
          "data_sample_ids_checked_timeslice_0",
          "list_sjsdm_tuning_work_item_result_timeslice_0_1307ed9d91e22795",
          "list_jsdm_variance_partition_timeslice_500"
        ),
        error = base::c(
          stringr::str_c(
            "Too few samples in this time slice to proceed with data",
            " preparation and model fitting. Found 1 sample(s) but a",
            "t least 10 are required."
          ),
          "Granular tuning work-item inputs are incomplete.",
          NA_character_
        )
      )

    res <-
      classify_sjsdm_timeslice_status(
        data_target_errors = data_target_meta,
        vec_slice_ids = base::c("timeslice_0", "timeslice_500"),
        terminal_target_prefix = "list_jsdm_variance_partition_"
      )

    testthat::expect_equal(
      res[["slice_id"]],
      base::c("timeslice_0", "timeslice_500")
    )
    testthat::expect_equal(
      res[["status"]],
      base::c("expected_infeasible", "ok")
    )
  }
)
