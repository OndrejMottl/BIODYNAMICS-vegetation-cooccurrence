#' @title Build the Record of One Association Replicate Model
#' @description
#' Describes one fitted model of the reproducibility-ceiling analysis (a
#' replicate refit or the production model): its residual correlation
#' matrix, its size, its regularisation and its convergence.
#' @param mod_sjsdm
#' A fitted model of class `sjSDM` with `sigma`, `species` and the loss
#' `history`.
#' @param data_design_row
#' A one-row data frame with at least `replicate_id`, `source_model_id`,
#' `replicate_type` and `seed`; every column is carried into the record.
#' @param data_selection
#' The one-row regularisation selection of the production model, with
#' `candidate_id`, `alpha_cov`, `lambda_cov`, `lambda_coef`,
#' `lambda_spatial` and `regularization_source`.
#' @param data_sample_ids
#' A data frame with one row per sample and the column `dataset_name`.
#' @param fit_seconds
#' Numeric scalar, the time the fit took, or `NA` when not measured.
#' @param max_linear_trend_slope,max_median_diff
#' Convergence thresholds on the two tail statistics of
#' [diagnose_jsdm_convergence()]. Defaults `0.01` and `1`, the thresholds
#' documented there.
#' @return
#' A one-row tibble with the design columns followed by `record_id` (the
#' `replicate_id`), `vec_taxon_names` and `mat_residual_correlation` (list
#' columns), `n_taxa`, `n_samples`, `n_sites`, the regularisation columns,
#' `linear_trend_slope`, `median_diff`, `epochs_run`,
#' `flag_early_stopping`, `flag_converged`, `fit_seconds`, and the columns
#' that [build_association_pair_table()] needs: `coverage_category`
#' (`NA`), `model_source` (`"association_ceiling"`) and
#' `separation_replicate` (0, every replicate of a model has the same
#' data).
#' @details
#' A model counts as converged when both tail statistics lie below their
#' thresholds. The full model is not kept, because only its residual
#' correlation enters the analysis.
#' @seealso [compute_sjsdm_residual_correlation()],
#'   [diagnose_jsdm_convergence()], [fit_association_replicate_model()]
#' @examples
#' \dontrun{
#' build_association_replicate_record(
#'   mod_sjsdm = mod_sjsdm,
#'   data_design_row = data_design[1, ],
#'   data_selection = data_selection,
#'   data_sample_ids = data_sample_ids
#' )
#' }
#' @export
build_association_replicate_record <- function(
  mod_sjsdm,
  data_design_row,
  data_selection,
  data_sample_ids,
  fit_seconds = NA_real_,
  max_linear_trend_slope = 0.01,
  max_median_diff = 1
) {
  assertthat::assert_that(
    base::is.data.frame(data_design_row),
    msg = "`data_design_row` must be a data frame."
  )

  assertthat::assert_that(
    base::nrow(data_design_row) == 1L,
    msg = "`data_design_row` must have exactly one row."
  )

  assertthat::assert_that(
    base::all(
      base::c("replicate_id", "source_model_id", "replicate_type", "seed") %in%
        base::names(data_design_row)
    ),
    msg = stringr::str_c(
      "`data_design_row` must hold `replicate_id`, `source_model_id`, ",
      "`replicate_type` and `seed`."
    )
  )

  vec_selection_columns <-
    base::c(
      "candidate_id",
      "alpha_cov",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial",
      "regularization_source"
    )

  assertthat::assert_that(
    base::is.data.frame(data_selection) &&
      base::nrow(data_selection) == 1L &&
      base::all(vec_selection_columns %in% base::names(data_selection)),
    msg = stringr::str_c(
      "`data_selection` must be one row with the columns ",
      stringr::str_c(vec_selection_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_sample_ids) &&
      "dataset_name" %in% base::names(data_sample_ids),
    msg = "`data_sample_ids` must be a data frame with `dataset_name`."
  )

  assertthat::assert_that(
    base::is.numeric(fit_seconds) && base::length(fit_seconds) == 1L,
    msg = "`fit_seconds` must be one number or NA."
  )

  mat_residual_correlation <-
    compute_sjsdm_residual_correlation(mod_sjsdm = mod_sjsdm)

  list_convergence <-
    diagnose_jsdm_convergence(mod_jsdm = mod_sjsdm)

  linear_trend_slope <-
    purrr::chuck(list_convergence, "linear_trend_slope")

  median_diff <-
    purrr::chuck(list_convergence, "median_diff")

  # Computed before the tibble, where `mat_residual_correlation` would
  #   refer to the new list column instead of the matrix.
  n_taxa <-
    base::nrow(mat_residual_correlation)

  data_record <-
    tibble::tibble(
      record_id = dplyr::pull(data_design_row, "replicate_id"),
      vec_taxon_names = base::list(base::rownames(mat_residual_correlation)),
      mat_residual_correlation = base::list(mat_residual_correlation),
      n_taxa = n_taxa,
      n_samples = base::nrow(data_sample_ids),
      n_sites = dplyr::n_distinct(dplyr::pull(data_sample_ids, "dataset_name")),
      data_selection |>
        dplyr::select(dplyr::all_of(vec_selection_columns)),
      linear_trend_slope = linear_trend_slope,
      median_diff = median_diff,
      epochs_run = base::as.integer(
        purrr::chuck(list_convergence, "epochs_run")
      ),
      flag_early_stopping = purrr::chuck(
        list_convergence,
        "early_stopping_triggered"
      ),
      flag_converged = base::isTRUE(
        linear_trend_slope < max_linear_trend_slope &&
          median_diff < max_median_diff
      ),
      fit_seconds = base::as.numeric(fit_seconds),
      coverage_category = NA_character_,
      model_source = "association_ceiling",
      separation_replicate = 0
    )

  res <-
    dplyr::bind_cols(
      tibble::as_tibble(data_design_row),
      data_record
    )

  return(res)
}
