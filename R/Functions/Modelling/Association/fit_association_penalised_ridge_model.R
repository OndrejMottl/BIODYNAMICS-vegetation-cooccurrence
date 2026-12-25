#' @title Fit One Ridge Refit of a Penalised Model with Its Partition
#' @description
#' Refits a production sjSDM model with the covariance penalty of its
#' design row, exactly as [fit_association_recovery_model()] does, and,
#' when the row asks for it, computes the variance partition of the refit
#' with the settings of the production partition.
#' @param data_design_row
#' A one-row data frame from [build_association_penalised_ridge_design()]:
#' the columns that [fit_association_recovery_model()] needs, plus
#' `flag_variance_partition`.
#' @param min_n_taxa
#' Positive integer passed to [fit_association_recovery_model()].
#' Default `10L`.
#' @param max_linear_trend_slope,max_median_diff
#' Convergence thresholds passed to [fit_association_recovery_model()].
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
#' @param partition_fn
#' The variance-partition function, with the arguments `mod`, `n_samples`
#' and `verbose`. Default [compute_jsdm_variance_partition()]; injected in
#' tests.
#' @return
#' The one-row tibble of [fit_association_recovery_model()], with two more
#' columns: `list_variance_partition`, a list column holding the
#' `sjSDManova` object of the refit (`NULL` when the row asks for none),
#' and `partition_seconds`, the time the partition took (`NA` when none
#' was computed).
#' @details
#' The fit itself is that of [fit_association_recovery_model()], called
#' unchanged; the fitting function it receives is wrapped only to keep the
#' fitted model for the partition, so the arguments of the fit stay those
#' of the recovery refits. The partition uses the production setting
#' `n_samples_anova` of the fitting configuration named by
#' `config_target_name`, as the production targets
#' `list_jsdm_variance_partition` and
#' `list_low_coverage_jsdm_variance_partition` do. The production store is
#' only read.
#' @seealso [build_association_penalised_ridge_design()],
#'   [fit_association_recovery_model()],
#'   [compute_jsdm_variance_partition()]
#' @examples
#' \dontrun{
#' fit_association_penalised_ridge_model(
#'   data_design_row = data_penalised_ridge_design[1, ]
#' )
#' }
#' @export
fit_association_penalised_ridge_model <- function(
  data_design_row,
  min_n_taxa = 10L,
  max_linear_trend_slope = 0.01,
  max_median_diff = 1,
  device = "gpu",
  read_target_fn = targets::tar_read_raw,
  fit_fn = fit_jsdm_model,
  partition_fn = compute_jsdm_variance_partition
) {
  assertthat::assert_that(
    base::is.data.frame(data_design_row) &&
      base::nrow(data_design_row) == 1L,
    msg = "`data_design_row` must be one row."
  )

  assertthat::assert_that(
    "flag_variance_partition" %in% base::names(data_design_row),
    msg = "`data_design_row` must hold `flag_variance_partition`."
  )

  assertthat::assert_that(
    base::is.function(fit_fn),
    base::is.function(read_target_fn),
    msg = "`fit_fn` and `read_target_fn` must be functions."
  )

  assertthat::assert_that(
    base::is.function(partition_fn),
    msg = "`partition_fn` must be a function."
  )

  flag_variance_partition <-
    base::isTRUE(dplyr::pull(data_design_row, "flag_variance_partition"))

  mod_refit <- NULL

  # The recovery refit is called unchanged; its fitting function only keeps
  #   the fitted model, so the partition below uses the same refit.
  data_record <-
    fit_association_recovery_model(
      data_design_row = data_design_row,
      min_n_taxa = min_n_taxa,
      max_linear_trend_slope = max_linear_trend_slope,
      max_median_diff = max_median_diff,
      device = device,
      read_target_fn = read_target_fn,
      fit_fn = function(...) {
        mod_refit <<-
          fit_fn(...)
        mod_refit
      }
    )

  if (
    !flag_variance_partition
  ) {
    res_no_partition <-
      data_record |>
      dplyr::mutate(
        list_variance_partition = base::list(NULL),
        partition_seconds = NA_real_
      )

    return(res_no_partition)
  }

  config_model_fitting <-
    read_target_fn(
      name = dplyr::pull(data_design_row, "config_target_name"),
      store = dplyr::pull(data_design_row, "store_path")
    )

  time_start <-
    base::proc.time()[["elapsed"]]

  # The setting of the production partition targets.
  anova_partition <-
    partition_fn(
      mod = mod_refit,
      n_samples = purrr::chuck(config_model_fitting, "n_samples_anova"),
      verbose = FALSE
    )

  partition_seconds <-
    base::proc.time()[["elapsed"]] - time_start

  res <-
    data_record |>
    dplyr::mutate(
      list_variance_partition = base::list(anova_partition),
      partition_seconds = partition_seconds
    )

  return(res)
}
