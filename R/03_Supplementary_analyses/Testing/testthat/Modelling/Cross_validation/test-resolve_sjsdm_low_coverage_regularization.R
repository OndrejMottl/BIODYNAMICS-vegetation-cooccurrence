testthat::test_that(
  "resolve_sjsdm_low_coverage_regularization() validates inputs",
  {
    data_context <-
      tibble::tibble(
        tier_id = "tier_a",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    data_empty <-
      build_sjsdm_empty_tier_regularization_selection()

    testthat::expect_error(
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = base::c("a", "b")
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_empty,
        data_donor_tier_artifact = data_empty
      ),
      regexp = "data_feasibility"
    )

    testthat::expect_error(
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = NULL,
        data_model_context = data_context,
        data_tier_artifact = data_empty,
        data_donor_tier_artifact = data_empty
      ),
      regexp = "data_feasibility_low_coverage"
    )

    testthat::expect_error(
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_model_context = dplyr::select(data_context, -"tier_id"),
        data_tier_artifact = data_empty,
        data_donor_tier_artifact = data_empty
      ),
      regexp = "data_model_context"
    )

    testthat::expect_error(
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_model_context = data_context,
        data_tier_artifact = "not a table",
        data_donor_tier_artifact = data_empty
      ),
      regexp = "data_tier_artifact"
    )

    testthat::expect_error(
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "unsupported_status"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_empty,
        data_donor_tier_artifact = data_empty
      ),
      regexp = "status"
    )
  }
)

testthat::test_that(
  "resolve_sjsdm_low_coverage_regularization() leaves main units alone",
  {
    data_context <-
      tibble::tibble(
        tier_id = "tier_a",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    data_own <-
      data_context |>
      dplyr::mutate(
        candidate_id = "candidate_004",
        alpha_cov = 0.5,
        alpha_coef = 0.5,
        alpha_spatial = 0.5,
        lambda_cov = 0,
        lambda_coef = 0.1,
        lambda_spatial = 0.1,
        regularization_source = "tier_pooled",
        source_tier = "tier_a"
      )

    data_empty <-
      build_sjsdm_empty_tier_regularization_selection()

    res_grouped <-
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "grouped_kfold_feasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_own,
        data_donor_tier_artifact = data_empty
      )

    res_pooled <-
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_own,
        data_donor_tier_artifact = data_empty
      )

    testthat::expect_equal(
      dplyr::pull(res_grouped, "selection_status"),
      "main_route"
    )
    testthat::expect_equal(
      dplyr::pull(res_pooled, "selection_status"),
      "main_route"
    )
    testthat::expect_equal(
      dplyr::pull(res_grouped, "regularization_source"),
      "none"
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res_grouped, "alpha_cov"))
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res_pooled, "candidate_id"))
    )
  }
)

testthat::test_that(
  "resolve_sjsdm_low_coverage_regularization() uses the own tier first",
  {
    data_context <-
      tibble::tibble(
        tier_id = "tier_a",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    data_own <-
      data_context |>
      dplyr::mutate(
        candidate_id = "candidate_004",
        alpha_cov = 0.5,
        alpha_coef = 0.25,
        alpha_spatial = 0.5,
        lambda_cov = 0,
        lambda_coef = 0.1,
        lambda_spatial = 0.2,
        regularization_source = "tier_pooled",
        source_tier = "tier_a"
      )

    data_donor <-
      data_own |>
      dplyr::mutate(
        tier_id = "tier_b",
        source_tier = "tier_b",
        candidate_id = "candidate_008"
      )

    res <-
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_own,
        data_donor_tier_artifact = data_donor
      )

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(
      base::colnames(res),
      base::c(
        "tier_id",
        "taxonomic_resolution",
        "response_family",
        "predictor_structure",
        "candidate_table_hash",
        "candidate_id",
        "alpha_cov",
        "alpha_coef",
        "alpha_spatial",
        "lambda_cov",
        "lambda_coef",
        "lambda_spatial",
        "cv_feasibility_status",
        "cv_feasibility_status_low_coverage",
        "regularization_source",
        "source_tier",
        "selection_status"
      )
    )
    testthat::expect_equal(dplyr::pull(res, "selection_status"), "selected")
    testthat::expect_equal(
      dplyr::pull(res, "regularization_source"),
      "tier_pooled"
    )
    testthat::expect_equal(dplyr::pull(res, "source_tier"), "tier_a")
    testthat::expect_equal(dplyr::pull(res, "candidate_id"), "candidate_004")
    testthat::expect_equal(dplyr::pull(res, "alpha_coef"), 0.25)
    testthat::expect_equal(dplyr::pull(res, "lambda_spatial"), 0.2)
    testthat::expect_equal(
      dplyr::pull(res, "cv_feasibility_status"),
      "full_model_infeasible"
    )
    testthat::expect_equal(
      dplyr::pull(res, "cv_feasibility_status_low_coverage"),
      "tier_pooled_regularization_required"
    )
  }
)

testthat::test_that(
  "resolve_sjsdm_low_coverage_regularization() borrows a donor tier",
  {
    data_context <-
      tibble::tibble(
        tier_id = "tier_a",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    data_donor <-
      data_context |>
      dplyr::mutate(
        tier_id = "tier_b",
        candidate_id = "candidate_008",
        alpha_cov = 0.5,
        alpha_coef = 0.5,
        alpha_spatial = 0.5,
        lambda_cov = 0.1,
        lambda_coef = 0.1,
        lambda_spatial = 0.1,
        regularization_source = "tier_pooled",
        source_tier = "tier_b"
      )

    res <-
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_model_context = data_context,
        data_tier_artifact =
          build_sjsdm_empty_tier_regularization_selection(),
        data_donor_tier_artifact = data_donor
      )

    testthat::expect_equal(dplyr::pull(res, "selection_status"), "selected")
    testthat::expect_equal(
      dplyr::pull(res, "regularization_source"),
      "borrowed_tier"
    )
    testthat::expect_equal(dplyr::pull(res, "source_tier"), "tier_b")
    testthat::expect_equal(dplyr::pull(res, "tier_id"), "tier_a")
    testthat::expect_equal(dplyr::pull(res, "candidate_id"), "candidate_008")
    testthat::expect_equal(dplyr::pull(res, "lambda_cov"), 0.1)
  }
)

testthat::test_that(
  "resolve_sjsdm_low_coverage_regularization() reports units without model",
  {
    data_context <-
      tibble::tibble(
        tier_id = "tier_a",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    data_own <-
      data_context |>
      dplyr::mutate(
        candidate_id = "candidate_004",
        alpha_cov = 0.5,
        alpha_coef = 0.5,
        alpha_spatial = 0.5,
        lambda_cov = 0,
        lambda_coef = 0.1,
        lambda_spatial = 0.1,
        regularization_source = "tier_pooled",
        source_tier = "tier_a"
      )

    data_empty <-
      build_sjsdm_empty_tier_regularization_selection()

    res_infeasible <-
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_own,
        data_donor_tier_artifact = data_empty
      )

    res_unavailable <-
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_empty,
        data_donor_tier_artifact = data_empty
      )

    testthat::expect_equal(
      dplyr::pull(res_infeasible, "selection_status"),
      "full_model_infeasible"
    )
    testthat::expect_equal(
      dplyr::pull(res_unavailable, "selection_status"),
      "regularization_unavailable"
    )
    testthat::expect_equal(
      dplyr::pull(res_unavailable, "regularization_source"),
      "none"
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res_unavailable, "lambda_coef"))
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res_infeasible, "source_tier"))
    )
  }
)

testthat::test_that(
  "resolve_sjsdm_low_coverage_regularization() rejects mismatched tiers",
  {
    data_context <-
      tibble::tibble(
        tier_id = "tier_a",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    data_own <-
      data_context |>
      dplyr::mutate(
        candidate_id = "candidate_004",
        alpha_cov = 0.5,
        alpha_coef = 0.5,
        alpha_spatial = 0.5,
        lambda_cov = 0,
        lambda_coef = 0.1,
        lambda_spatial = 0.1,
        regularization_source = "tier_pooled",
        source_tier = "tier_a"
      )

    data_empty <-
      build_sjsdm_empty_tier_regularization_selection()

    testthat::expect_error(
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_model_context = data_context,
        data_tier_artifact = dplyr::mutate(
          data_own,
          candidate_table_hash = "hash_2"
        ),
        data_donor_tier_artifact = data_empty
      ),
      regexp = "does not match"
    )

    testthat::expect_error(
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_empty,
        data_donor_tier_artifact = dplyr::mutate(
          data_own,
          tier_id = "tier_b",
          source_tier = "tier_b",
          candidate_table_hash = "hash_2"
        )
      ),
      regexp = "does not match"
    )

    testthat::expect_error(
      resolve_sjsdm_low_coverage_regularization(
        data_feasibility = tibble::tibble(
          cv_feasibility_status = "full_model_infeasible"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_model_context = data_context,
        data_tier_artifact = data_empty,
        data_donor_tier_artifact = data_own
      ),
      regexp = "does not match"
    )
  }
)
