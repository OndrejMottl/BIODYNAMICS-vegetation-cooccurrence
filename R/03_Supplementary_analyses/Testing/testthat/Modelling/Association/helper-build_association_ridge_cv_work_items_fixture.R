# Stored tuning work items of one model: the no-penalty candidate_004 and
#   the selected candidate_008 on two repeats of two folds, and
#   candidate_001 on the first repeat only
build_association_ridge_cv_work_items_fixture <- function() {
  data_folds <-
    tidyr::expand_grid(repeat_id = 1:2, fold_id = 1:2) |>
    dplyr::mutate(
      fold_key = stringr::str_c(
        "repeat_00",
        .data[["repeat_id"]],
        "__fold_00",
        .data[["fold_id"]]
      )
    )

  data_candidates <-
    tibble::tribble(
      ~candidate_id, ~lambda_cov, ~lambda_coef, ~lambda_spatial,
      "candidate_001", 0, 0, 0,
      "candidate_004", 0, 0.1, 0.1,
      "candidate_008", 0.1, 0.1, 0.1
    )

  res <-
    tidyr::expand_grid(data_folds, data_candidates) |>
    dplyr::filter(
      .data[["candidate_id"]] != "candidate_001" |
        .data[["repeat_id"]] == 1L
    ) |>
    dplyr::mutate(
      round_id = .data[["repeat_id"]],
      tuning_seed = 900723L,
      work_item_id = stringr::str_c(
        "sjsdm_cv_",
        .data[["candidate_id"]],
        "_",
        .data[["fold_key"]]
      ),
      alpha_cov = 0.5,
      alpha_coef = 0.5,
      alpha_spatial = 0.5
    ) |>
    dplyr::relocate(
      "round_id",
      "fold_key",
      "tuning_seed",
      "work_item_id",
      "repeat_id",
      "fold_id",
      "candidate_id",
      "alpha_cov",
      "alpha_coef",
      "alpha_spatial",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial"
    )

  return(res)
}
