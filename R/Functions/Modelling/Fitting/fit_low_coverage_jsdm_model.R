#' @title Fit the Low-Coverage JSDM Model of a Temporal Slice
#' @description
#' Fits the full-data JSDM of a slice that has no model on the main route
#' but a feasible full model under the relaxed taxon rule. The fit uses the
#' same settings as the main-route fit, with the regularisation chosen by
#' [resolve_sjsdm_low_coverage_regularization()].
#' @param data_to_fit
#' Model input of the slice, passed to `fit_model_function` as
#' `data_to_fit`. Not inspected when no fit is made.
#' @param data_regularization_selection
#' `NULL` or a one-row table from
#' [resolve_sjsdm_low_coverage_regularization()] with `selection_status`,
#' `alpha_cov`, `alpha_coef`, `alpha_spatial`, `lambda_cov`, `lambda_coef`,
#' and `lambda_spatial`.
#' @param formula_environment
#' Formula of the abiotic predictors, passed as `sel_abiotic_formula`.
#' @param config_model_fitting
#' Named list of model-fitting settings with `use_spatial`,
#' `error_family`, `n_cores`, `n_sampling`, `n_iter`, `n_step_size`,
#' `n_early_stopping`, and a `cross_validation` list holding `fit_seed`
#' and `fit_device`.
#' @param config_sjsdm_cv_fitting
#' Named list holding the calibrated CV fitting configuration. No value is
#' taken from it; it is required so that the pipeline target rebuilds the
#' fit when the calibrated fit budget changes, as for the main-route fit.
#' @param fit_model_function
#' Injectable model fitter. Defaults to [fit_jsdm_model()].
#' @param verbose
#' Logical. Passed to `fit_model_function` to print fitting progress.
#' Defaults to `TRUE`.
#' @return
#' The fitted model returned by `fit_model_function`, or `NULL` when
#' `data_regularization_selection` is `NULL` or its `selection_status` is
#' not `"selected"`.
#' @details
#' The seed and the device are read from the `cross_validation` settings
#' (`fit_seed`, `fit_device`); in the project configuration they equal the
#' values of the main-route fit (seed 900723, GPU), so that main-route and
#' low-coverage models are fitted alike. Standard errors are computed in a
#' separate step (`compute_se = FALSE`).
#' @seealso [fit_jsdm_model()],
#'   [resolve_sjsdm_low_coverage_regularization()]
#' @examples
#' \dontrun{
#' fit_low_coverage_jsdm_model(
#'   data_to_fit = data_model_input,
#'   data_regularization_selection =
#'     data_low_coverage_regularization_selection,
#'   formula_environment = formula_jsdm_environment,
#'   config_model_fitting = config_model_fitting,
#'   config_sjsdm_cv_fitting = config_sjsdm_cv_fitting,
#'   verbose = TRUE
#' )
#' }
#' @export
fit_low_coverage_jsdm_model <- function(
    data_to_fit = NULL,
    data_regularization_selection = NULL,
    formula_environment = NULL,
    config_model_fitting = NULL,
    config_sjsdm_cv_fitting = NULL,
    fit_model_function = fit_jsdm_model,
    verbose = TRUE) {
  vec_selection_columns <-
    base::c(
      "selection_status",
      "alpha_cov",
      "alpha_coef",
      "alpha_spatial",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial"
    )

  assertthat::assert_that(
    base::is.null(data_regularization_selection) ||
      (
        base::is.data.frame(data_regularization_selection) &&
          base::nrow(data_regularization_selection) == 1L &&
          base::all(
            vec_selection_columns %in%
              base::colnames(data_regularization_selection)
          )
      ),
    msg = stringr::str_c(
      "data_regularization_selection must be NULL or one row with ",
      "the selection status and the regularisation values."
    )
  )

  assertthat::assert_that(
    base::is.list(config_model_fitting),
    msg = "config_model_fitting must be a named list."
  )

  assertthat::assert_that(
    base::is.list(config_model_fitting[["cross_validation"]]) &&
      base::all(
        base::c("fit_seed", "fit_device") %in%
          base::names(config_model_fitting[["cross_validation"]])
      ),
    msg = stringr::str_c(
      "config_model_fitting must hold cross_validation with fit_seed ",
      "and fit_device."
    )
  )

  assertthat::assert_that(
    base::is.list(config_sjsdm_cv_fitting),
    msg = "config_sjsdm_cv_fitting must be a named list."
  )

  assertthat::assert_that(
    base::is.function(fit_model_function),
    msg = "fit_model_function must be a function."
  )

  assertthat::assert_that(
    assertthat::is.flag(verbose) && !base::is.na(verbose),
    msg = "verbose must be TRUE or FALSE."
  )

  if (
    base::is.null(data_regularization_selection)
  ) {
    return(NULL)
  }

  if (
    data_regularization_selection[["selection_status"]][[1L]] !=
      "selected"
  ) {
    return(NULL)
  }

  spatial_method <-
    dplyr::if_else(
      base::isTRUE(config_model_fitting[["use_spatial"]]),
      true = "linear",
      false = "none"
    )

  res_model <-
    fit_model_function(
      data_to_fit = data_to_fit,
      abiotic_method = "linear",
      sel_abiotic_formula = formula_environment,
      spatial_method = spatial_method,
      sel_spatial_formula = ~ 0 + .,
      error_family = config_model_fitting[["error_family"]],
      device = purrr::chuck(
        config_model_fitting,
        "cross_validation",
        "fit_device"
      ),
      parallel = config_model_fitting[["n_cores"]],
      sampling = config_model_fitting[["n_sampling"]],
      iter = config_model_fitting[["n_iter"]],
      step_size = config_model_fitting[["n_step_size"]],
      n_early_stopping = config_model_fitting[["n_early_stopping"]],
      seed = purrr::chuck(
        config_model_fitting,
        "cross_validation",
        "fit_seed"
      ),
      verbose = verbose,
      compute_se = FALSE,
      alpha_cov = data_regularization_selection[["alpha_cov"]][[1L]],
      alpha_coef = data_regularization_selection[["alpha_coef"]][[1L]],
      alpha_spatial =
        data_regularization_selection[["alpha_spatial"]][[1L]],
      lambda_cov = data_regularization_selection[["lambda_cov"]][[1L]],
      lambda_coef = data_regularization_selection[["lambda_coef"]][[1L]],
      lambda_spatial =
        data_regularization_selection[["lambda_spatial"]][[1L]]
    )

  return(res_model)
}
