#' @title Build the Association Records with Ridge Refits Substituted
#' @description
#' Replaces the half-lasso production fit of every record whose penalty
#' form is `"ridge"` by its ridge refit, and labels every record with its
#' penalty form and the store that holds its model.
#' @param data_records
#' A data frame of production association records, one row per model, with
#' at least `record_id`, `record_status`, `store_path`,
#' `model_target_name`, `vec_taxon_names`, `mat_residual_correlation`,
#' `n_sites`, `n_samples`, `n_taxa`, `model_seed`, `candidate_id`,
#' `lambda_cov`, `alpha_cov`, `lambda_coef`, `lambda_spatial`,
#' `model_target_hash` and `model_built_at`.
#' @param data_penalty_form
#' A data frame from [resolve_association_penalty_form()], one row per
#' fitted record.
#' @param data_ridge_refits
#' A data frame of production-seed refits from
#' [load_association_ridge_refits()].
#' @param path_ridge_store
#' A single character string, the path of the ridge store as the records
#' should name it (relative to the project root).
#' @return
#' A tibble with the rows, the order and the columns of `data_records` and
#' three more columns: `penalty_form`, `penalty_form_reason` and
#' `model_store_path`, all `NA` for a record that is not fitted.
#' @details
#' A `"ridge"` record takes `mat_residual_correlation`, `alpha_cov` and
#' `candidate_id` from its refit, and `model_target_name`,
#' `model_target_hash` and `model_built_at` from the branch target that
#' holds the refit. Everything else stays that of the production record:
#' `store_path` still names the production store, which holds the model
#' input, and `regularization_source` still says how the strength of the
#' penalty was chosen. `model_store_path` names the store that holds the
#' model itself.
#'
#' The function stops when a refit is missing or duplicated, or when it
#' does not match its production record: the same taxa in the same order,
#' the same numbers of sites, samples and taxa, the same seed, and the
#' same `lambda_cov`, `lambda_coef` and `lambda_spatial`.
#' @seealso [resolve_association_penalty_form()],
#'   [build_association_ridge_variance_table()],
#'   [validate_association_matrix_records()]
#' @examples
#' \dontrun{
#' build_association_ridge_record_set(
#'   data_records = data_association_matrix_records,
#'   data_penalty_form = data_penalty_form,
#'   data_ridge_refits = purrr::chuck(list_ridge_refits, "data_refits"),
#'   path_ridge_store = stringr::str_c(
#'     "Data/targets/paleo_penalised_ridge/",
#'     "pipeline_paleo_penalised_ridge"
#'   )
#' )
#' }
#' @export
build_association_ridge_record_set <- function(
  data_records,
  data_penalty_form,
  data_ridge_refits,
  path_ridge_store
) {
  vec_replaced_columns <-
    base::c(
      "mat_residual_correlation",
      "alpha_cov",
      "candidate_id",
      "model_target_name",
      "model_target_hash",
      "model_built_at"
    )

  vec_compared_numbers <-
    base::c(
      "n_sites",
      "n_samples",
      "n_taxa",
      "model_seed",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial"
    )

  vec_record_columns <-
    base::c(
      "record_id",
      "record_status",
      "store_path",
      "vec_taxon_names",
      vec_replaced_columns,
      vec_compared_numbers
    )

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_record_columns %in% base::names(data_records)),
    msg = stringr::str_c(
      "`data_records` must be a data frame with the columns ",
      stringr::str_c(vec_record_columns, collapse = ", "),
      "."
    )
  )

  vec_form_columns <-
    base::c("record_id", "penalty_form", "penalty_form_reason")

  assertthat::assert_that(
    base::is.data.frame(data_penalty_form) &&
      base::all(vec_form_columns %in% base::names(data_penalty_form)),
    msg = stringr::str_c(
      "`data_penalty_form` must be a data frame with the columns ",
      stringr::str_c(vec_form_columns, collapse = ", "),
      "."
    )
  )

  vec_refit_columns <-
    base::c(
      "source_model_id",
      "regularization_variant",
      "seed",
      "vec_taxon_names",
      "mat_residual_correlation",
      "alpha_cov",
      "candidate_id",
      "refit_target_name",
      "refit_target_hash",
      "refit_built_at",
      base::setdiff(vec_compared_numbers, "model_seed")
    )

  assertthat::assert_that(
    base::is.data.frame(data_ridge_refits) &&
      base::all(vec_refit_columns %in% base::names(data_ridge_refits)),
    msg = stringr::str_c(
      "`data_ridge_refits` must be a data frame with the columns ",
      stringr::str_c(vec_refit_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    assertthat::is.string(path_ridge_store),
    !base::is.na(path_ridge_store),
    msg = "`path_ridge_store` must be a single character string."
  )

  vec_fitted_ids <-
    data_records |>
    dplyr::filter(.data[["record_status"]] == "fitted") |>
    dplyr::pull("record_id")

  vec_ids_without_form <-
    base::setdiff(
      vec_fitted_ids,
      data_penalty_form |>
        dplyr::filter(!base::is.na(.data[["penalty_form"]])) |>
        dplyr::pull("record_id")
    )

  if (
    base::length(vec_ids_without_form) > 0L
  ) {
    cli::cli_abort(
      c(
        "{base::length(vec_ids_without_form)} fitted record{?s} without a
        penalty form.",
        "x" = "{vec_ids_without_form}"
      )
    )
  }

  vec_ridge_ids <-
    data_penalty_form |>
    dplyr::filter(.data[["penalty_form"]] == "ridge") |>
    dplyr::pull("record_id")

  # The refits under the column names of the records.
  data_refits_ridge <-
    data_ridge_refits |>
    tibble::as_tibble() |>
    dplyr::filter(
      .data[["regularization_variant"]] == "ridge",
      .data[["source_model_id"]] %in% vec_ridge_ids
    ) |>
    dplyr::select(dplyr::all_of(vec_refit_columns)) |>
    dplyr::rename(
      record_id = "source_model_id",
      model_seed = "seed",
      model_target_name = "refit_target_name",
      model_target_hash = "refit_target_hash",
      model_built_at = "refit_built_at"
    )

  vec_ids_without_refit <-
    base::setdiff(vec_ridge_ids, dplyr::pull(data_refits_ridge, "record_id"))

  if (
    base::length(vec_ids_without_refit) > 0L ||
      base::anyDuplicated(dplyr::pull(data_refits_ridge, "record_id")) > 0L
  ) {
    cli::cli_abort(
      c(
        "Every ridge record needs exactly one ridge refit.",
        "x" = "{base::length(vec_ids_without_refit)} record{?s} without a
        refit: {vec_ids_without_refit}"
      )
    )
  }

  data_records_ridge <-
    data_records |>
    dplyr::filter(.data[["record_id"]] %in% vec_ridge_ids)

  data_refits_aligned <-
    dplyr::slice(
      data_refits_ridge,
      base::match(
        dplyr::pull(data_records_ridge, "record_id"),
        dplyr::pull(data_refits_ridge, "record_id")
      )
    )

  # A refit may differ from its production model in the penalty form only.
  vec_flag_same_taxa <-
    purrr::map2_lgl(
      .x = dplyr::pull(data_records_ridge, "vec_taxon_names"),
      .y = dplyr::pull(data_refits_aligned, "vec_taxon_names"),
      .f = ~ base::identical(.x, .y)
    )

  data_differences <-
    vec_compared_numbers |>
    purrr::map(
      .f = ~ tibble::tibble(
        record_id = dplyr::pull(data_records_ridge, "record_id"),
        column = .x,
        flag_same = dplyr::near(
          dplyr::pull(data_records_ridge, .x),
          dplyr::pull(data_refits_aligned, .x)
        )
      )
    ) |>
    purrr::list_rbind() |>
    dplyr::bind_rows(
      tibble::tibble(
        record_id = dplyr::pull(data_records_ridge, "record_id"),
        column = "vec_taxon_names",
        flag_same = vec_flag_same_taxa
      )
    ) |>
    dplyr::filter(!.data[["flag_same"]] %in% TRUE)

  if (
    base::nrow(data_differences) > 0L
  ) {
    vec_differences <-
      stringr::str_c(
        dplyr::pull(data_differences, "record_id"),
        ": ",
        dplyr::pull(data_differences, "column")
      )

    cli::cli_abort(
      c(
        "A ridge refit does not match its production record.",
        "x" = "{vec_differences}"
      )
    )
  }

  res <-
    data_records |>
    tibble::as_tibble() |>
    dplyr::rows_update(
      y = dplyr::select(
        data_refits_aligned,
        "record_id",
        dplyr::all_of(vec_replaced_columns)
      ),
      by = "record_id",
      unmatched = "error"
    ) |>
    dplyr::left_join(
      dplyr::select(data_penalty_form, dplyr::all_of(vec_form_columns)),
      by = dplyr::join_by("record_id"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      model_store_path = dplyr::case_when(
        base::is.na(.data[["penalty_form"]]) ~ NA_character_,
        .data[["penalty_form"]] == "ridge" ~ path_ridge_store,
        .default = .data[["store_path"]]
      )
    )

  return(res)
}
