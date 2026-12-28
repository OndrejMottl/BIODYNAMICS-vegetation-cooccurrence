testthat::test_that("units with many sites do not decide the pooled choice", {
  data_candidates <-
    build_sjsdm_ladder_candidates(
      lambda_values = c(0, 0.01, 0.1, 1),
      common_lambda_max = 0.1
    )

  data_summary <-
    c(small_1 = 0.1, small_2 = 0.1, small_3 = 0.1, large = 0) |>
    purrr::imap(
      .f = ~ build_sjsdm_ladder_summary_fixture(
        data_candidates = data_candidates,
        vec_best_lambda = c(.x, .x, .x),
        source_id = .y
      )
    ) |>
    purrr::list_rbind() |>
    dplyr::mutate(
      source_store = "store",
      resolution_id = .data$source_id,
      tier_id = "tier",
      taxonomic_resolution = "genus",
      response_family = "binomial",
      predictor_structure = "spatial",
      candidate_table_hash = "hash",
      n_response_values = 100L
    )

  list_artifacts <-
    build_sjsdm_ladder_tier_artifacts(
      data_tuning_summary = data_summary,
      data_unit_sites = tibble::tibble(
        source_store = "store",
        resolution_id = c("small_1", "small_2", "small_3", "large"),
        source_id = c("small_1", "small_2", "small_3", "large"),
        n_sites = c(50L, 60L, 70L, 700L)
      ),
      common_lambda_max = 0.1,
      created_at = as.POSIXct("2026-12-28", tz = "UTC")
    )

  testthat::expect_equal(list_artifacts$data_artifacts$lambda_cov, 0.1)
  testthat::expect_equal(list_artifacts$data_artifacts$n_source_ids, 3L)
  testthat::expect_equal(
    list_artifacts$data_artifacts$selection_metric,
    "mean_log_relative_loss"
  )
})
