# Stored and ridge-check fold scores of three models, 100 response values
#   per fold. model_a: two repeats; ridge 0.005 above the selected score,
#   whose repeat standard deviation is 0.00707; the no-penalty candidate
#   0.03 above. model_b: ridge 0.05 above. model_c: one repeat and no
#   no-penalty candidate. The control reruns candidate_008 of model_a and
#   reproduces it except on one fold of the second repeat.
build_association_ridge_cv_fold_metrics_fixture <- function() {
  data_candidates <-
    tibble::tribble(
      ~candidate_id, ~alpha_cov, ~lambda_cov, ~lambda_coef, ~lambda_spatial,
      "candidate_001", 0.5, 0, 0, 0,
      "candidate_004", 0.5, 0, 0.1, 0.1,
      "candidate_008", 0.5, 0.1, 0.1, 0.1,
      "candidate_ridge", 1, 0.1, 0.1, 0.1
    )

  data_scores <-
    tibble::tribble(
      ~source_model_id, ~candidate_id, ~repeat_id, ~fold_id, ~nll_test,
      "model_a", "candidate_001", 1L, 1L, 35,
      "model_a", "candidate_001", 1L, 2L, 37,
      "model_a", "candidate_004", 1L, 1L, 28,
      "model_a", "candidate_004", 1L, 2L, 30,
      "model_a", "candidate_004", 2L, 1L, 29,
      "model_a", "candidate_004", 2L, 2L, 31,
      "model_a", "candidate_008", 1L, 1L, 25,
      "model_a", "candidate_008", 1L, 2L, 27,
      "model_a", "candidate_008", 2L, 1L, 26,
      "model_a", "candidate_008", 2L, 2L, 28,
      "model_a", "candidate_ridge", 1L, 1L, 25.5,
      "model_a", "candidate_ridge", 1L, 2L, 27.5,
      "model_a", "candidate_ridge", 2L, 1L, 26.5,
      "model_a", "candidate_ridge", 2L, 2L, 28.5,
      "model_b", "candidate_004", 1L, 1L, 30,
      "model_b", "candidate_004", 1L, 2L, 30,
      "model_b", "candidate_004", 2L, 1L, 30,
      "model_b", "candidate_004", 2L, 2L, 30,
      "model_b", "candidate_008", 1L, 1L, 20,
      "model_b", "candidate_008", 1L, 2L, 20,
      "model_b", "candidate_008", 2L, 1L, 21,
      "model_b", "candidate_008", 2L, 2L, 21,
      "model_b", "candidate_ridge", 1L, 1L, 25,
      "model_b", "candidate_ridge", 1L, 2L, 25,
      "model_b", "candidate_ridge", 2L, 1L, 26,
      "model_b", "candidate_ridge", 2L, 2L, 26,
      "model_c", "candidate_008", 1L, 1L, 40,
      "model_c", "candidate_008", 1L, 2L, 40,
      "model_c", "candidate_ridge", 1L, 1L, 41,
      "model_c", "candidate_ridge", 1L, 2L, 41
    ) |>
    dplyr::left_join(
      data_candidates,
      by = dplyr::join_by("candidate_id"),
      relationship = "many-to-one"
    ) |>
    dplyr::mutate(
      alpha_coef = 0.5,
      alpha_spatial = 0.5,
      cv_strategy = "spatially_stratified_group_kfold",
      regularization_source = "unit_cv",
      n_response_values = 100L,
      negative_log_likelihood_test = .data[["nll_test"]],
      negative_log_likelihood_per_response = .data[["nll_test"]] / 100,
      auc_macro_test = 0.7,
      converged = TRUE,
      fit_status = "ok"
    ) |>
    dplyr::select(-"nll_test")

  data_production <-
    dplyr::filter(data_scores, .data[["candidate_id"]] != "candidate_ridge")

  data_ridge <-
    data_scores |>
    dplyr::filter(.data[["candidate_id"]] == "candidate_ridge") |>
    dplyr::mutate(
      candidate_role = "ridge",
      candidate_id_production = "candidate_008",
      fit_seconds = 6
    )

  data_control <-
    data_production |>
    dplyr::filter(
      .data[["source_model_id"]] == "model_a",
      .data[["candidate_id"]] == "candidate_008"
    ) |>
    dplyr::mutate(
      negative_log_likelihood_per_response = dplyr::if_else(
        condition = .data[["repeat_id"]] == 2L & .data[["fold_id"]] == 2L,
        true = .data[["negative_log_likelihood_per_response"]] + 0.001,
        false = .data[["negative_log_likelihood_per_response"]]
      ),
      candidate_role = "control",
      candidate_id_production = "candidate_008",
      fit_seconds = 6
    )

  res <-
    base::list(
      data_production = data_production,
      data_run = dplyr::bind_rows(data_ridge, data_control)
    )

  return(res)
}
