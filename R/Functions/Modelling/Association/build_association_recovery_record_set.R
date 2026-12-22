#' @title Build the Record Set of One Recovery Variant
#' @description
#' Returns the association records an analysis would use if the
#' covariance-penalised production models were replaced by their recovery
#' refits under one variant: every unpenalised production record
#' unchanged, every penalised record whose refit is recovered with its
#' matrix replaced by the matrix of that refit, and no other penalised
#' record.
#' @param data_production_records
#' A data frame of production association records, one row per model,
#' with at least `record_id`, `lambda_cov`, `vec_taxon_names`,
#' `mat_residual_correlation` and `n_taxa`, plus whatever columns the
#' analysis needs.
#' @param data_recovery_records
#' A data frame of recovery refit records with at least `source_model_id`
#' (the `record_id` of the production model), `regularization_variant`,
#' `replicate_type`, `flag_converged`, `vec_taxon_names`,
#' `mat_residual_correlation`, `n_taxa`, `candidate_id`, `alpha_cov`,
#' `lambda_cov` and `regularization_source`.
#' @param data_ceiling_summary
#' A data frame with one row per model, variant and method, with
#' `source_model_id`, `regularization_variant`, `method`,
#' `ceiling_median` and `n_seed_replicates` (the converged seed
#' replicates in the ceiling).
#' @param regularization_variant
#' Character scalar, the recovery variant to use.
#' @param statistic
#' Character scalar, the similarity method whose ceiling decides. Default
#' `"union_zero"`.
#' @param threshold_sound
#' Numeric scalar, the ceiling a refit must reach. Default `0.85`.
#' @param min_seeds_converged
#' Positive integer, the converged seed replicates a refit must have.
#' Default `8L`.
#' @return
#' A tibble with the columns of `data_production_records` and
#' `recovery_status`: `"production_unpenalised"` for an unpenalised
#' production record, `"recovered"` for a penalised record replaced by its
#' refit. A recovered record keeps the `record_id` and every descriptive
#' column of its production record; its `vec_taxon_names`,
#' `mat_residual_correlation`, `n_taxa`, `candidate_id`, `alpha_cov`,
#' `lambda_cov` and `regularization_source` are those of the refit with
#' the production seed, and `ceiling_median` holds its ceiling (`NA` for
#' unpenalised records).
#' @details
#' A penalised record (`lambda_cov > 0`) is recovered under the variant
#' when its ceiling on `statistic` is at least `threshold_sound`, at least
#' `min_seeds_converged` seed replicates entered the ceiling, and the
#' refit with the production seed converged. The refit with the
#' production seed stands for the model because a production refit with
#' that regularisation would use the same seed. A penalised record that
#' fails any condition, or was not refitted, is dropped.
#' @seealso [build_association_recovery_design()],
#'   [summarise_association_ceiling()]
#' @examples
#' \dontrun{
#' build_association_recovery_record_set(
#'   data_production_records = data_temporal_records,
#'   data_recovery_records = data_association_recovery_records,
#'   data_ceiling_summary = data_association_recovery_ceiling_summary,
#'   regularization_variant = "ridge"
#' )
#' }
#' @export
build_association_recovery_record_set <- function(
  data_production_records,
  data_recovery_records,
  data_ceiling_summary,
  regularization_variant,
  statistic = "union_zero",
  threshold_sound = 0.85,
  min_seeds_converged = 8L
) {
  vec_production_columns <-
    base::c(
      "record_id",
      "lambda_cov",
      "vec_taxon_names",
      "mat_residual_correlation",
      "n_taxa"
    )

  assertthat::assert_that(
    base::is.data.frame(data_production_records) &&
      base::all(
        vec_production_columns %in% base::names(data_production_records)
      ),
    msg = stringr::str_c(
      "`data_production_records` must be a data frame with the columns ",
      stringr::str_c(vec_production_columns, collapse = ", "),
      "."
    )
  )

  vec_replaced_columns <-
    base::c(
      "vec_taxon_names",
      "mat_residual_correlation",
      "n_taxa",
      "candidate_id",
      "alpha_cov",
      "lambda_cov",
      "regularization_source"
    )

  vec_recovery_columns <-
    base::c(
      "source_model_id",
      "regularization_variant",
      "replicate_type",
      "flag_converged",
      vec_replaced_columns
    )

  assertthat::assert_that(
    base::is.data.frame(data_recovery_records) &&
      base::all(vec_recovery_columns %in% base::names(data_recovery_records)),
    msg = stringr::str_c(
      "`data_recovery_records` must be a data frame with the columns ",
      stringr::str_c(vec_recovery_columns, collapse = ", "),
      "."
    )
  )

  vec_ceiling_columns <-
    base::c(
      "source_model_id",
      "regularization_variant",
      "method",
      "ceiling_median",
      "n_seed_replicates"
    )

  assertthat::assert_that(
    base::is.data.frame(data_ceiling_summary) &&
      base::all(vec_ceiling_columns %in% base::names(data_ceiling_summary)),
    msg = stringr::str_c(
      "`data_ceiling_summary` must be a data frame with the columns ",
      stringr::str_c(vec_ceiling_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.character(regularization_variant) &&
      base::length(regularization_variant) == 1L &&
      !base::is.na(regularization_variant),
    msg = "`regularization_variant` must be one string."
  )

  assertthat::assert_that(
    base::is.character(statistic) && base::length(statistic) == 1L,
    msg = "`statistic` must be one string."
  )

  assertthat::assert_that(
    base::is.numeric(threshold_sound) &&
      base::length(threshold_sound) == 1L &&
      !base::is.na(threshold_sound) &&
      threshold_sound >= -1 &&
      threshold_sound <= 1,
    msg = "`threshold_sound` must be one number between -1 and 1."
  )

  assertthat::assert_that(
    base::is.numeric(min_seeds_converged) &&
      base::length(min_seeds_converged) == 1L &&
      !base::is.na(min_seeds_converged) &&
      min_seeds_converged >= 1,
    msg = "`min_seeds_converged` must be one number of at least 1."
  )

  if (
    !regularization_variant %in%
      dplyr::pull(data_ceiling_summary, "regularization_variant")
  ) {
    cli::cli_abort(
      c(
        "The ceiling summary holds no variant {.val {regularization_variant}}."
      )
    )
  }

  # Scalars named apart from the columns they are compared with, because
  #   inside dplyr verbs a column name would mask the argument.
  variant_selected <- regularization_variant
  statistic_selected <- statistic

  vec_models_sound <-
    data_ceiling_summary |>
    dplyr::filter(
      .data[["regularization_variant"]] == variant_selected,
      .data[["method"]] == statistic_selected,
      .data[["ceiling_median"]] >= threshold_sound,
      .data[["n_seed_replicates"]] >= min_seeds_converged
    ) |>
    dplyr::pull("source_model_id")

  data_ceiling_selected <-
    data_ceiling_summary |>
    dplyr::filter(
      .data[["regularization_variant"]] == variant_selected,
      .data[["method"]] == statistic_selected
    ) |>
    dplyr::select(record_id = "source_model_id", "ceiling_median")

  data_refits_representative <-
    data_recovery_records |>
    tibble::as_tibble() |>
    dplyr::filter(
      .data[["regularization_variant"]] == variant_selected,
      .data[["replicate_type"]] == "production_seed",
      .data[["flag_converged"]],
      .data[["source_model_id"]] %in% vec_models_sound
    ) |>
    dplyr::select(
      record_id = "source_model_id",
      dplyr::all_of(vec_replaced_columns)
    )

  assertthat::assert_that(
    base::anyDuplicated(dplyr::pull(data_refits_representative, "record_id")) ==
      0L,
    msg = stringr::str_c(
      "Each model must have one production-seed refit per variant in ",
      "`data_recovery_records`."
    )
  )

  data_production <-
    data_production_records |>
    tibble::as_tibble() |>
    dplyr::mutate(record_order = dplyr::row_number())

  data_unpenalised <-
    data_production |>
    dplyr::filter(.data[["lambda_cov"]] == 0) |>
    dplyr::mutate(
      recovery_status = "production_unpenalised",
      ceiling_median = NA_real_
    )

  data_recovered <-
    data_production |>
    dplyr::filter(.data[["lambda_cov"]] > 0) |>
    dplyr::select(-dplyr::any_of(vec_replaced_columns)) |>
    dplyr::inner_join(
      data_refits_representative,
      by = dplyr::join_by("record_id"),
      relationship = "one-to-one"
    ) |>
    dplyr::left_join(
      data_ceiling_selected,
      by = dplyr::join_by("record_id"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(recovery_status = "recovered")

  res <-
    dplyr::bind_rows(data_unpenalised, data_recovered) |>
    dplyr::arrange(.data[["record_order"]]) |>
    dplyr::select(
      dplyr::all_of(base::names(data_production_records)),
      "recovery_status",
      "ceiling_median"
    )

  return(res)
}
