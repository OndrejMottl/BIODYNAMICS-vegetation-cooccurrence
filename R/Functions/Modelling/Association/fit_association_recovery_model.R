#' @title Fit One Recovery Refit of a Penalised Association Model
#' @description
#' Refits a production sjSDM model from its own store with the covariance
#' penalty of a recovery variant, keeping the data, every other
#' regularisation setting and the fitting budget of the production fit,
#' and returns the record of the refit.
#' @param data_design_row
#' A one-row data frame from [build_association_recovery_design()]: the
#' columns that [fit_association_replicate_model()] needs, plus
#' `regularization_variant`, `lambda_cov_override` and
#' `alpha_cov_override`.
#' @param min_n_taxa
#' Positive integer passed to [fit_association_replicate_model()].
#' Default `10L`.
#' @param max_linear_trend_slope,max_median_diff
#' Convergence thresholds passed to [fit_association_replicate_model()].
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
#' A one-row tibble from [fit_association_replicate_model()]. It carries
#' the design columns, so `regularization_variant` identifies the variant,
#' and its `lambda_cov`, `alpha_cov`, `candidate_id` and
#' `regularization_source` are those the refit used.
#' @details
#' The function calls [fit_association_replicate_model()] unchanged and
#' gives it a reader that passes every target through, except the
#' regularisation selection named by `selection_target_name`, which it
#' replaces with [resolve_association_recovery_regularization()]. The
#' arguments of the fit are therefore those of the production target,
#' with only the seed, `lambda_cov` and `alpha_cov` changed. A design row
#' with `NA` overrides (a pass-through control) refits with the production
#' regularisation. The production store is never written.
#' @seealso [build_association_recovery_design()],
#'   [resolve_association_recovery_regularization()],
#'   [fit_association_replicate_model()]
#' @examples
#' \dontrun{
#' fit_association_recovery_model(
#'   data_design_row = data_association_recovery_design[1, ]
#' )
#' }
#' @export
fit_association_recovery_model <- function(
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
      "selection_target_name",
      "regularization_variant",
      "lambda_cov_override",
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
    base::is.function(read_target_fn),
    base::is.function(fit_fn),
    msg = "`read_target_fn` and `fit_fn` must be functions."
  )

  selection_target_name <-
    dplyr::pull(data_design_row, "selection_target_name")

  regularization_variant <-
    dplyr::pull(data_design_row, "regularization_variant")

  lambda_cov_override <-
    dplyr::pull(data_design_row, "lambda_cov_override")

  alpha_cov_override <-
    dplyr::pull(data_design_row, "alpha_cov_override")

  # The replicate refit is called unchanged; only the regularisation
  #   selection it reads is replaced, so every other argument of the fit
  #   stays that of the production target.
  res <-
    fit_association_replicate_model(
      data_design_row = data_design_row,
      min_n_taxa = min_n_taxa,
      max_linear_trend_slope = max_linear_trend_slope,
      max_median_diff = max_median_diff,
      device = device,
      read_target_fn = function(name, store) {
        target_value <-
          read_target_fn(name = name, store = store)

        if (
          !base::identical(name, selection_target_name)
        ) {
          return(target_value)
        }

        data_selection_resolved <-
          resolve_association_recovery_regularization(
            data_selection = target_value,
            regularization_variant = regularization_variant,
            lambda_cov = lambda_cov_override,
            alpha_cov = alpha_cov_override
          )

        return(data_selection_resolved)
      },
      fit_fn = fit_fn
    )

  return(res)
}
