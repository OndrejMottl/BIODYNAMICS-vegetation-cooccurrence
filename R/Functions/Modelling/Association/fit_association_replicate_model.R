#' @title Fit One Replicate of a Production Association Model
#' @description
#' Refits a production sjSDM model from its own store with identical
#' inputs, regularisation and fitting budget, changing only the seed (and,
#' for a taxon-subset refit, the taxa), and returns the record of the
#' refit.
#' @param data_design_row
#' A one-row data frame from [build_association_replicate_design()] with
#' at least `replicate_id`, `source_model_id`, `replicate_type`, `seed`,
#' `subset_fraction`, `subset_seed`, `store_path`, `target_suffix`,
#' `config_target_name` and `selection_target_name`.
#' @param min_n_taxa
#' Positive integer passed to [prepare_association_replicate_input()].
#' Default `10L`.
#' @param max_linear_trend_slope,max_median_diff
#' Convergence thresholds passed to [build_association_replicate_record()].
#' Defaults `0.01` and `1`.
#' @param device
#' Character scalar, the device of the fit. Default `"gpu"`, as in the
#' production fits.
#' @param read_target_fn
#' Function with the arguments `name` and `store` that reads one target.
#' Default [targets::tar_read_raw()]; injected in tests.
#' @param fit_fn
#' The model-fitting function. Default [fit_jsdm_model()]; injected in
#' tests.
#' @return
#' A one-row tibble from [build_association_replicate_record()], with the
#' fit time in `fit_seconds`.
#' @details
#' The function reads, from the production store at `store_path`, the
#' targets `data_model_input_<suffix>`, `formula_jsdm_environment_<suffix>`,
#' `data_sample_ids_<suffix>`, the regularisation selection named by
#' `selection_target_name` and the fitting configuration named by
#' `config_target_name`. It never writes to that store.
#'
#' The call to `fit_fn` repeats the arguments of the production targets
#' `mod_jsdm` (`R/Pipelines/_pipes/pipe_segment_model_fit.R`) and
#' `mod_low_coverage_jsdm` ([fit_low_coverage_jsdm_model()]), which are
#' the same, with the seed of the design row in place of the production
#' seed. A model whose regularisation selection is not `"selected"` (for
#' example `"full_model_infeasible"`) has no production fit on that
#' route, so the function aborts instead of fitting it.
#' @seealso [build_association_replicate_design()],
#'   [prepare_association_replicate_input()],
#'   [build_association_replicate_record()]
#' @examples
#' \dontrun{
#' fit_association_replicate_model(
#'   data_design_row = data_association_replicate_design[1, ]
#' )
#' }
#' @export
fit_association_replicate_model <- function(
  data_design_row,
  min_n_taxa = 10L,
  max_linear_trend_slope = 0.01,
  max_median_diff = 1,
  device = "gpu",
  read_target_fn = targets::tar_read_raw,
  fit_fn = fit_jsdm_model
) {
  vec_required_columns <-
    base::c(
      "replicate_id",
      "source_model_id",
      "replicate_type",
      "seed",
      "subset_fraction",
      "subset_seed",
      "store_path",
      "target_suffix",
      "config_target_name",
      "selection_target_name"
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
    base::is.function(read_target_fn),
    base::is.function(fit_fn),
    msg = "`read_target_fn` and `fit_fn` must be functions."
  )

  path_store <-
    dplyr::pull(data_design_row, "store_path")

  target_suffix <-
    dplyr::pull(data_design_row, "target_suffix")

  data_selection <-
    read_target_fn(
      name = dplyr::pull(data_design_row, "selection_target_name"),
      store = path_store
    )

  selection_status <-
    dplyr::pull(data_selection, "selection_status")[[1L]]

  if (
    !base::identical(selection_status, "selected")
  ) {
    cli::cli_abort(
      c(
        "The production model of `{dplyr::pull(data_design_row,
        'source_model_id')}` has the selection status
        {.val {selection_status}}, so it cannot be replicated.",
        "i" = "A model infeasible by design has no production fit."
      )
    )
  }

  data_model_input <-
    read_target_fn(
      name = stringr::str_c("data_model_input_", target_suffix),
      store = path_store
    )

  formula_jsdm_environment <-
    read_target_fn(
      name = stringr::str_c("formula_jsdm_environment_", target_suffix),
      store = path_store
    )

  config_model_fitting <-
    read_target_fn(
      name = dplyr::pull(data_design_row, "config_target_name"),
      store = path_store
    )

  data_sample_ids <-
    read_target_fn(
      name = stringr::str_c("data_sample_ids_", target_suffix),
      store = path_store
    )

  data_to_fit <-
    prepare_association_replicate_input(
      data_model_input = data_model_input,
      subset_fraction = dplyr::pull(data_design_row, "subset_fraction"),
      subset_seed = dplyr::pull(data_design_row, "subset_seed"),
      min_n_taxa = min_n_taxa
    )

  time_start <-
    base::proc.time()[["elapsed"]]

  # The arguments of the production target `mod_jsdm`
  #   (pipe_segment_model_fit.R); only the seed differs.
  mod_sjsdm <-
    fit_fn(
      data_to_fit = data_to_fit,
      abiotic_method = "linear",
      sel_abiotic_formula = formula_jsdm_environment,
      spatial_method = if (
        base::isTRUE(config_model_fitting[["use_spatial"]])
      ) {
        "linear"
      } else {
        "none"
      },
      sel_spatial_formula = ~ 0 + .,
      error_family = config_model_fitting[["error_family"]],
      device = device,
      parallel = config_model_fitting[["n_cores"]],
      sampling = config_model_fitting[["n_sampling"]],
      iter = config_model_fitting[["n_iter"]],
      step_size = config_model_fitting[["n_step_size"]],
      n_early_stopping = config_model_fitting[["n_early_stopping"]],
      seed = dplyr::pull(data_design_row, "seed"),
      verbose = FALSE,
      compute_se = FALSE,
      alpha_cov = dplyr::pull(data_selection, "alpha_cov")[[1L]],
      alpha_coef = dplyr::pull(data_selection, "alpha_coef")[[1L]],
      alpha_spatial = dplyr::pull(data_selection, "alpha_spatial")[[1L]],
      lambda_cov = dplyr::pull(data_selection, "lambda_cov")[[1L]],
      lambda_coef = dplyr::pull(data_selection, "lambda_coef")[[1L]],
      lambda_spatial = dplyr::pull(data_selection, "lambda_spatial")[[1L]]
    )

  fit_seconds <-
    base::proc.time()[["elapsed"]] - time_start

  res <-
    build_association_replicate_record(
      mod_sjsdm = mod_sjsdm,
      data_design_row = data_design_row,
      data_selection = data_selection,
      data_sample_ids = data_sample_ids,
      fit_seconds = fit_seconds,
      max_linear_trend_slope = max_linear_trend_slope,
      max_median_diff = max_median_diff
    )

  return(res)
}
