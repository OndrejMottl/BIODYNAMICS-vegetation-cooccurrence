#' @title Summarise the Cross-Validation Score of the Ridge Candidate
#' @description
#' Compares, per production model, the out-of-sample score of the ridge
#' candidate with those of the selected production candidate and of the
#' production candidate without a covariance penalty, repeat by repeat
#' on the same folds, and applies the support rule of the ridge check.
#' @param data_fold_metrics_run
#' A data frame of fold scores from [fit_association_ridge_cv_model()];
#' only rows with `candidate_role == "ridge"` are used.
#' @param data_fold_metrics_production
#' A data frame of stored fold scores from
#' [load_association_cv_fold_metrics()].
#' @param max_difference_in_repeat_sd
#' Non-negative number: the ridge candidate counts as supported when its
#' mean paired difference from the selected candidate is at most this
#' many standard deviations of the selected candidate's repeat scores.
#' Default `1`.
#' @return
#' A tibble with one row per model: `source_model_id`,
#' `candidate_id_production`, `candidate_id_ridge`,
#' `candidate_id_no_penalty`, `n_repeats_paired`,
#' `n_repeats_no_penalty` (paired repeats in which the no-penalty
#' candidate is also complete), the mean scores `nll_selected`,
#' `nll_ridge` and `nll_no_penalty` (negative log-likelihood per response
#' value, averaged over the paired repeats; for `nll_no_penalty` over its
#' own repeats), `sd_nll_selected` (standard deviation across the paired
#' repeats), `difference_ridge`, `difference_no_penalty` (mean paired
#' differences from the selected candidate; positive is worse),
#' `difference_ridge_vs_no_penalty` (mean paired difference of the ridge
#' from the no-penalty candidate; negative means ridge is better),
#' `relative_difference_ridge` and `relative_difference_no_penalty` (each
#' difference divided by the mean selected score over the same repeats)
#' and `flag_ridge_supported`.
#' @details
#' The repeat scores come from [summarise_sjsdm_tuning_candidates()] on
#' the stored and the ridge fold scores together, so they are computed as
#' in the production selection: a repeat counts only when all its folds
#' were fitted, scored and converged. Only repeats with `summary_status ==
#' "ok"` enter. The no-penalty candidate is the production candidate with
#' `lambda_cov` 0 and the other regularisation settings of the selected
#' one; its differences use the paired repeats of the selected and ridge
#' candidates in which it is also complete. A model with fewer than two
#' paired repeats has no standard deviation, so `flag_ridge_supported`
#' is `NA`.
#' @seealso [fit_association_ridge_cv_model()],
#'   [load_association_cv_fold_metrics()]
#' @examples
#' \dontrun{
#' summarise_association_ridge_cv_comparison(
#'   data_fold_metrics_run = data_association_ridge_cv_fit,
#'   data_fold_metrics_production = data_association_ridge_cv_production
#' )
#' }
#' @export
summarise_association_ridge_cv_comparison <- function(
  data_fold_metrics_run,
  data_fold_metrics_production,
  max_difference_in_repeat_sd = 1
) {
  vec_score_columns <-
    base::c(
      "source_model_id",
      "repeat_id",
      "fold_id",
      "candidate_id",
      "alpha_cov",
      "alpha_coef",
      "alpha_spatial",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial",
      "cv_strategy",
      "regularization_source",
      "n_response_values",
      "negative_log_likelihood_test",
      "negative_log_likelihood_per_response",
      "auc_macro_test",
      "converged",
      "fit_status"
    )

  assertthat::assert_that(
    base::is.data.frame(data_fold_metrics_run),
    base::all(
      base::c(
        vec_score_columns,
        "candidate_role",
        "candidate_id_production"
      ) %in%
        base::names(data_fold_metrics_run)
    ),
    msg = stringr::str_c(
      "`data_fold_metrics_run` must hold the fold-score columns plus ",
      "`candidate_role` and `candidate_id_production`."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_fold_metrics_production),
    base::all(vec_score_columns %in% base::names(data_fold_metrics_production)),
    msg = "`data_fold_metrics_production` must hold the fold-score columns."
  )

  assertthat::assert_that(
    base::is.numeric(max_difference_in_repeat_sd),
    base::length(max_difference_in_repeat_sd) == 1L,
    max_difference_in_repeat_sd >= 0,
    msg = "`max_difference_in_repeat_sd` must be one non-negative number."
  )

  data_ridge <-
    data_fold_metrics_run |>
    dplyr::filter(.data[["candidate_role"]] == "ridge")

  if (
    base::nrow(data_ridge) == 0L
  ) {
    cli::cli_abort("`data_fold_metrics_run` holds no ridge fold score.")
  }

  data_candidates <-
    data_ridge |>
    dplyr::select(
      "source_model_id",
      "candidate_id_production",
      candidate_id_ridge = "candidate_id"
    ) |>
    dplyr::distinct()

  if (
    base::anyDuplicated(dplyr::pull(data_candidates, "source_model_id")) > 0L
  ) {
    cli::cli_abort("A model has more than one ridge candidate.")
  }

  vec_models_missing <-
    base::setdiff(
      dplyr::pull(data_candidates, "source_model_id"),
      dplyr::pull(data_fold_metrics_production, "source_model_id")
    )

  if (
    base::length(vec_models_missing) > 0L
  ) {
    cli::cli_abort(
      c(
        "Every ridge model needs its stored fold scores.",
        "x" = "Missing: {vec_models_missing}"
      )
    )
  }

  # Repeat scores of every candidate, computed as in the production
  #   selection from the stored and the ridge fold scores together.
  data_repeat_scores <-
    dplyr::bind_rows(
      dplyr::select(
        data_fold_metrics_production,
        dplyr::all_of(vec_score_columns)
      ),
      dplyr::select(data_ridge, dplyr::all_of(vec_score_columns))
    ) |>
    dplyr::filter(
      .data[["source_model_id"]] %in%
        dplyr::pull(data_candidates, "source_model_id")
    ) |>
    tidyr::nest(data_tuning = -"source_model_id") |>
    dplyr::mutate(
      data_repeat = purrr::map(
        .x = .data[["data_tuning"]],
        .f = ~ summarise_sjsdm_tuning_candidates(data_tuning = .x)
      )
    ) |>
    dplyr::select("source_model_id", "data_repeat") |>
    tidyr::unnest(cols = "data_repeat") |>
    dplyr::filter(.data[["summary_status"]] == "ok")

  # The no-penalty candidate shares every setting of the selected one
  #   except the covariance penalty.
  data_selected_settings <-
    data_repeat_scores |>
    dplyr::inner_join(
      data_candidates,
      by = dplyr::join_by(
        "source_model_id",
        "candidate_id" == "candidate_id_production"
      )
    ) |>
    dplyr::select(
      "source_model_id",
      "alpha_coef",
      "alpha_spatial",
      "lambda_coef",
      "lambda_spatial"
    ) |>
    dplyr::distinct()

  data_no_penalty_ids <-
    data_repeat_scores |>
    dplyr::filter(.data[["lambda_cov"]] == 0) |>
    dplyr::semi_join(
      data_selected_settings,
      by = dplyr::join_by(
        "source_model_id",
        "alpha_coef",
        "alpha_spatial",
        "lambda_coef",
        "lambda_spatial"
      )
    ) |>
    dplyr::select(
      "source_model_id",
      candidate_id_no_penalty = "candidate_id"
    ) |>
    dplyr::distinct()

  if (
    base::anyDuplicated(dplyr::pull(data_no_penalty_ids, "source_model_id")) >
      0L
  ) {
    cli::cli_abort("A model has more than one no-penalty candidate.")
  }

  data_candidate_ids <-
    data_candidates |>
    dplyr::left_join(
      data_no_penalty_ids,
      by = dplyr::join_by("source_model_id"),
      relationship = "one-to-one"
    )

  data_role_lookup <-
    data_candidate_ids |>
    tidyr::pivot_longer(
      cols = -"source_model_id",
      names_to = "role",
      values_to = "candidate_id"
    ) |>
    dplyr::filter(!base::is.na(.data[["candidate_id"]])) |>
    dplyr::mutate(
      role = stringr::str_remove(.data[["role"]], "^candidate_id_"),
      role = dplyr::if_else(
        .data[["role"]] == "production",
        "selected",
        .data[["role"]]
      )
    )

  # The role is a factor, so that a model without a no-penalty candidate
  #   still gets an `nll_no_penalty` column of `NA`.
  data_repeat_wide <-
    data_repeat_scores |>
    dplyr::inner_join(
      data_role_lookup,
      by = dplyr::join_by("source_model_id", "candidate_id")
    ) |>
    dplyr::mutate(
      role = base::factor(
        .data[["role"]],
        levels = base::c("selected", "ridge", "no_penalty")
      )
    ) |>
    dplyr::select(
      "source_model_id",
      "repeat_id",
      "role",
      "negative_log_likelihood_per_response"
    ) |>
    tidyr::pivot_wider(
      names_from = "role",
      values_from = "negative_log_likelihood_per_response",
      names_prefix = "nll_",
      names_expand = TRUE
    )

  data_summary <-
    data_repeat_wide |>
    dplyr::filter(
      !base::is.na(.data[["nll_selected"]]),
      !base::is.na(.data[["nll_ridge"]])
    ) |>
    dplyr::summarise(
      n_repeats_paired = dplyr::n(),
      sd_nll_selected = if (
        dplyr::n() >= 2L
      ) {
        stats::sd(.data[["nll_selected"]])
      } else {
        NA_real_
      },
      n_repeats_no_penalty = base::sum(
        !base::is.na(.data[["nll_no_penalty"]])
      ),
      difference_no_penalty = base::mean(
        .data[["nll_no_penalty"]] - .data[["nll_selected"]],
        na.rm = TRUE
      ),
      difference_ridge_vs_no_penalty = base::mean(
        .data[["nll_ridge"]] - .data[["nll_no_penalty"]],
        na.rm = TRUE
      ),
      nll_selected_no_penalty_paired = base::mean(
        .data[["nll_selected"]][!base::is.na(.data[["nll_no_penalty"]])]
      ),
      nll_no_penalty = base::mean(.data[["nll_no_penalty"]], na.rm = TRUE),
      difference_ridge = base::mean(
        .data[["nll_ridge"]] - .data[["nll_selected"]]
      ),
      nll_ridge = base::mean(.data[["nll_ridge"]]),
      nll_selected = base::mean(.data[["nll_selected"]]),
      .by = "source_model_id"
    ) |>
    dplyr::mutate(
      dplyr::across(
        .cols = base::c(
          "difference_no_penalty",
          "difference_ridge_vs_no_penalty",
          "nll_selected_no_penalty_paired",
          "nll_no_penalty"
        ),
        .fns = ~ dplyr::if_else(base::is.nan(.x), NA_real_, .x)
      ),
      relative_difference_ridge = .data[["difference_ridge"]] /
        .data[["nll_selected"]],
      relative_difference_no_penalty = .data[["difference_no_penalty"]] /
        .data[["nll_selected_no_penalty_paired"]],
      flag_ridge_supported = dplyr::if_else(
        condition = base::is.na(.data[["sd_nll_selected"]]),
        true = NA,
        false = .data[["difference_ridge"]] <=
          max_difference_in_repeat_sd * .data[["sd_nll_selected"]]
      )
    ) |>
    dplyr::select(-"nll_selected_no_penalty_paired")

  res <-
    data_candidate_ids |>
    dplyr::left_join(
      data_summary,
      by = dplyr::join_by("source_model_id"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      n_repeats_paired = dplyr::coalesce(.data[["n_repeats_paired"]], 0L),
      n_repeats_no_penalty = dplyr::coalesce(
        .data[["n_repeats_no_penalty"]],
        0L
      )
    ) |>
    dplyr::relocate(
      "source_model_id",
      "candidate_id_production",
      "candidate_id_ridge",
      "candidate_id_no_penalty",
      "n_repeats_paired",
      "n_repeats_no_penalty",
      "nll_selected",
      "nll_ridge",
      "nll_no_penalty",
      "sd_nll_selected",
      "difference_ridge",
      "difference_no_penalty",
      "difference_ridge_vs_no_penalty",
      "relative_difference_ridge",
      "relative_difference_no_penalty",
      "flag_ridge_supported"
    )

  return(res)
}
