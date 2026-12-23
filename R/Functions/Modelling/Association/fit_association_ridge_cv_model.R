#' @title Fit the Cross-Validation Folds of One Ridge Check Run
#' @description
#' Reruns the cross-validation of one production model for one candidate:
#' the selected production candidate with the covariance alpha of the run,
#' on the stored folds, with the stored formula, fitting settings and fit
#' seeds, and returns the fold scores.
#' @param data_design_row
#' A one-row data frame from [build_association_ridge_cv_design()] with
#' `source_model_id`, `store_path`, `target_suffix`,
#' `cv_config_target_name`, `candidate_id_production`, `candidate_role`,
#' `candidate_id_run` and `alpha_cov_override`.
#' @param device
#' Character scalar, the device of the fits, or `NULL` (default) for the
#' `fit_device` of the stored cross-validation settings.
#' @param read_target_fn
#' Function with the arguments `name` and `store` that reads one target.
#' Default [targets::tar_read_raw()]; injected in tests.
#' @param run_work_item_fn
#' Function that runs one work item. Default
#' [run_sjsdm_tuning_work_item()]; injected in tests.
#' @param fit_candidate_fn
#' Function that fits one candidate on one training fold. Default
#' [fit_sjsdm_cross_validation_candidate()]; injected in tests.
#' @param predict_fn,score_fn
#' Prediction and scoring functions of the production cross-validation.
#' Defaults [predict_sjsdm_probability_matrix()] and
#' [score_sjsdm_joint_tuning_predictions()].
#' @return
#' A tibble of fold scores, one row per fold, with the columns of the
#' production fold metrics (`repeat_id`, `fold_id`, `candidate_id`, the
#' six regularisation columns, `negative_log_likelihood_test`,
#' `negative_log_likelihood_per_response`, `fit_status`, ...), preceded by
#' `source_model_id`, `candidate_role` and `candidate_id_production`, and
#' followed by `fit_seconds`, the wall time of each fold.
#' @details
#' The work items come from [build_association_ridge_cv_work_items()] on
#' the stored `data_sjsdm_tuning_work_items_<suffix>`, and each runs with
#' the arguments of the production cross-validation: the stored prepared
#' folds (`list_sjsdm_prepared_tuning_folds_<suffix>`), the formula
#' (`formula_jsdm_environment_<suffix>`) and the stored cross-validation
#' settings (`cv_config_target_name`). Only the candidate differs. The
#' production store is only read.
#' @seealso [build_association_ridge_cv_design()],
#'   [build_association_ridge_cv_work_items()],
#'   [run_sjsdm_tuning_work_item()]
#' @examples
#' \dontrun{
#' fit_association_ridge_cv_model(
#'   data_design_row = data_association_ridge_cv_design[1, ]
#' )
#' }
#' @export
fit_association_ridge_cv_model <- function(
  data_design_row,
  device = NULL,
  read_target_fn = targets::tar_read_raw,
  run_work_item_fn = run_sjsdm_tuning_work_item,
  fit_candidate_fn = fit_sjsdm_cross_validation_candidate,
  predict_fn = predict_sjsdm_probability_matrix,
  score_fn = score_sjsdm_joint_tuning_predictions
) {
  vec_required_columns <-
    base::c(
      "source_model_id",
      "store_path",
      "target_suffix",
      "cv_config_target_name",
      "candidate_id_production",
      "candidate_role",
      "candidate_id_run",
      "alpha_cov_override"
    )

  assertthat::assert_that(
    base::is.data.frame(data_design_row) &&
      base::nrow(data_design_row) == 1L &&
      base::all(vec_required_columns %in% base::names(data_design_row)),
    msg = stringr::str_c(
      "`data_design_row` must be one row with the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.null(device) || assertthat::is.string(device),
    msg = "`device` must be `NULL` or a string."
  )

  assertthat::assert_that(
    base::is.function(read_target_fn),
    base::is.function(run_work_item_fn),
    base::is.function(fit_candidate_fn),
    base::is.function(predict_fn),
    base::is.function(score_fn),
    msg = stringr::str_c(
      "The reader, runner, fit, predict and score arguments must be ",
      "functions."
    )
  )

  path_store <-
    dplyr::pull(data_design_row, "store_path")

  target_suffix <-
    dplyr::pull(data_design_row, "target_suffix")

  data_work_items_production <-
    read_target_fn(
      name = stringr::str_c("data_sjsdm_tuning_work_items_", target_suffix),
      store = path_store
    )

  list_prepared_folds <-
    read_target_fn(
      name = stringr::str_c(
        "list_sjsdm_prepared_tuning_folds_",
        target_suffix
      ),
      store = path_store
    )

  formula_environment <-
    read_target_fn(
      name = stringr::str_c("formula_jsdm_environment_", target_suffix),
      store = path_store
    )

  config_cv_fitting <-
    read_target_fn(
      name = dplyr::pull(data_design_row, "cv_config_target_name"),
      store = path_store
    )

  device_fit <-
    if (
      base::is.null(device)
    ) {
      purrr::chuck(config_cv_fitting, "cross_validation", "fit_device")
    } else {
      device
    }

  data_work_items <-
    build_association_ridge_cv_work_items(
      data_work_items = data_work_items_production,
      candidate_id_production = dplyr::pull(
        data_design_row,
        "candidate_id_production"
      ),
      candidate_id_run = dplyr::pull(data_design_row, "candidate_id_run"),
      alpha_cov_override = dplyr::pull(data_design_row, "alpha_cov_override")
    )

  # Each fold runs as in the production cross-validation; the fit closure
  #   repeats the arguments the production pipeline gives it.
  list_fold_scores <-
    base::seq_len(base::nrow(data_work_items)) |>
    purrr::map(
      .f = ~ {
        data_work_item <-
          dplyr::slice(data_work_items, .x)

        time_start <-
          base::Sys.time()

        list_result <-
          run_work_item_fn(
            data_work_item = data_work_item,
            list_prepared_folds = list_prepared_folds,
            fit_function = function(
              data_train_input,
              candidate,
              seed
            ) {
              fit_candidate_fn(
                data_train_input = data_train_input,
                candidate = candidate,
                sel_abiotic_formula = formula_environment,
                config_sjsdm_cv_fitting = config_cv_fitting,
                seed = seed,
                repeat_id = dplyr::pull(data_work_item, "repeat_id"),
                fold_id = dplyr::pull(data_work_item, "fold_id"),
                device = device_fit
              )
            },
            predict_function = predict_fn,
            score_function = score_fn,
            epsilon = 1e-6
          )

        fit_seconds <-
          base::as.numeric(
            base::difftime(base::Sys.time(), time_start, units = "secs")
          )

        data_fold_score <-
          purrr::chuck(list_result, "data_tuning") |>
          dplyr::mutate(fit_seconds = fit_seconds)

        return(data_fold_score)
      }
    )

  res <-
    list_fold_scores |>
    purrr::list_rbind() |>
    dplyr::mutate(
      source_model_id = dplyr::pull(data_design_row, "source_model_id"),
      candidate_role = dplyr::pull(data_design_row, "candidate_role"),
      candidate_id_production = dplyr::pull(
        data_design_row,
        "candidate_id_production"
      ),
      .before = 1L
    )

  return(res)
}
