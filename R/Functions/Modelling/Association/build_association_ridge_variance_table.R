#' @title Build a Variance Table with Ridge Partitions Substituted
#' @description
#' Replaces the variance components of every model whose penalty form is
#' `"ridge"` by those of its refit, and labels every row with the penalty
#' form of its record.
#' @param data_variance
#' A data frame with one row per model and component, with `record_id`,
#' `component` (`"Abiotic"`, `"Associations"`, `"Spatial"`) and at least
#' one of `R2_Nagelkerke_adjusted`, `R2_Nagelkerke_percentage`,
#' `R2_Nagelkerke_predictor_inclusive` and
#' `R2_Nagelkerke_predictor_inclusive_percentage`.
#' @param data_penalty_form
#' A data frame with one row per association record and the columns
#' `record_id` and `penalty_form` (`NA` for a record that is not fitted or
#' not read).
#' @param data_ridge_refits
#' A data frame of production-seed refits from
#' [load_association_ridge_refits()], with `source_model_id`,
#' `regularization_variant`, `candidate_id`, `refit_built_at` and
#' `list_variance_partition`.
#' @param regularization_variant
#' A single character string, the refit variant whose partitions are used.
#' Default `"ridge"`; `"no_penalty"` gives the same table with the refits
#' without a covariance penalty.
#' @param vec_columns_not_refitted
#' Character vector of columns that describe the production fit and have no
#' counterpart in the refit (for example its predictive AUC). They become
#' `NA` in the replaced rows. Default none.
#' @return
#' A tibble with the rows, the order and the columns of `data_variance`
#' and the column `penalty_form`.
#' @details
#' The components are computed from the stored partition exactly as for the
#' production models: [extract_jsdm_variance_fractions()] with negative
#' fractions set to 0, then [compute_shapley_variance_components()] and
#' [compute_predictor_inclusive_variance_components()]. When the table has
#' the columns `candidate_id`, `final_model_built_at` or
#' `variance_partition_built_at`, they take the values of the refit; both
#' build times are the time of the refit target, which holds the model and
#' its partition.
#'
#' `penalty_form` is always the form of the record in the association
#' analyses, also when `regularization_variant` is not `"ridge"`. The
#' function stops when a row has no association record or a replaced model
#' has no refit.
#' @seealso [build_association_ridge_record_set()],
#'   [load_association_ridge_refits()]
#' @examples
#' \dontrun{
#' build_association_ridge_variance_table(
#'   data_variance = data_paleo_unit,
#'   data_penalty_form = data_association_matrix_records,
#'   data_ridge_refits = purrr::chuck(list_ridge_refits, "data_refits"),
#'   vec_columns_not_refitted = "predictive_auc_mean"
#' )
#' }
#' @export
build_association_ridge_variance_table <- function(
  data_variance,
  data_penalty_form,
  data_ridge_refits,
  regularization_variant = "ridge",
  vec_columns_not_refitted = base::character()
) {
  vec_value_columns <-
    base::c(
      "R2_Nagelkerke_adjusted",
      "R2_Nagelkerke_percentage",
      "R2_Nagelkerke_predictor_inclusive",
      "R2_Nagelkerke_predictor_inclusive_percentage"
    )

  assertthat::assert_that(
    base::is.data.frame(data_variance) &&
      base::all(
        base::c("record_id", "component") %in% base::names(data_variance)
      ) &&
      base::any(vec_value_columns %in% base::names(data_variance)),
    msg = stringr::str_c(
      "`data_variance` must be a data frame with `record_id`, ",
      "`component` and at least one of ",
      stringr::str_c(vec_value_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::anyDuplicated(
      dplyr::select(data_variance, "record_id", "component")
    ) ==
      0L,
    msg = "`data_variance` must hold one row per model and component."
  )

  assertthat::assert_that(
    base::is.data.frame(data_penalty_form) &&
      base::all(
        base::c("record_id", "penalty_form") %in%
          base::names(data_penalty_form)
      ),
    msg = stringr::str_c(
      "`data_penalty_form` must be a data frame with `record_id` and ",
      "`penalty_form`."
    )
  )

  vec_refit_columns <-
    base::c(
      "source_model_id",
      "regularization_variant",
      "candidate_id",
      "refit_built_at",
      "list_variance_partition"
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
    assertthat::is.string(regularization_variant),
    regularization_variant %in%
      dplyr::pull(data_ridge_refits, "regularization_variant"),
    msg = stringr::str_glue(
      "`data_ridge_refits` holds no refit of the variant ",
      "'{stringr::str_c(regularization_variant, collapse = ', ')}'."
    )
  )

  vec_columns_unknown <-
    base::setdiff(vec_columns_not_refitted, base::names(data_variance))

  assertthat::assert_that(
    base::is.character(vec_columns_not_refitted),
    base::length(vec_columns_unknown) == 0L,
    msg = stringr::str_c(
      "`vec_columns_not_refitted` must name columns of `data_variance`; ",
      "unknown: ",
      stringr::str_c(vec_columns_unknown, collapse = ", "),
      "."
    )
  )

  vec_ids_without_record <-
    base::setdiff(
      dplyr::pull(data_variance, "record_id"),
      dplyr::pull(data_penalty_form, "record_id")
    )

  if (
    base::length(vec_ids_without_record) > 0L
  ) {
    cli::cli_abort(
      c(
        "{base::length(vec_ids_without_record)} model{?s} of the variance
        table without an association record.",
        "x" = "{vec_ids_without_record}"
      )
    )
  }

  data_labelled <-
    data_variance |>
    tibble::as_tibble() |>
    dplyr::left_join(
      dplyr::select(data_penalty_form, "record_id", "penalty_form"),
      by = dplyr::join_by("record_id"),
      relationship = "many-to-one"
    )

  vec_ridge_ids <-
    data_labelled |>
    dplyr::filter(.data[["penalty_form"]] == "ridge") |>
    dplyr::pull("record_id") |>
    base::unique()

  if (
    base::length(vec_ridge_ids) == 0L
  ) {
    return(data_labelled)
  }

  # Named apart from the column, which would mask the argument.
  sel_variant <- regularization_variant

  data_refits_selected <-
    data_ridge_refits |>
    dplyr::filter(
      .data[["regularization_variant"]] == sel_variant,
      .data[["source_model_id"]] %in% vec_ridge_ids
    )

  vec_ids_without_refit <-
    base::setdiff(
      vec_ridge_ids,
      dplyr::pull(data_refits_selected, "source_model_id")
    )

  if (
    base::length(vec_ids_without_refit) > 0L
  ) {
    cli::cli_abort(
      c(
        "{base::length(vec_ids_without_refit)} ridge model{?s} without a
        {.val {sel_variant}} refit.",
        "x" = "{vec_ids_without_refit}"
      )
    )
  }

  # The components need an age as their grouping key; one model is one
  #   group, so any constant serves. It is dropped afterwards, because the
  #   table may have an age of its own.
  data_components <-
    data_refits_selected |>
    dplyr::select(dplyr::all_of(vec_refit_columns)) |>
    purrr::pmap(
      .f = ~ {
        data_fractions <-
          extract_jsdm_variance_fractions(
            anova_object = ..5,
            clamp_negative = TRUE
          ) |>
          dplyr::mutate(age = 0)

        compute_shapley_variance_components(data_source = data_fractions) |>
          dplyr::left_join(
            compute_predictor_inclusive_variance_components(
              data_source = data_fractions
            ),
            by = dplyr::join_by("age", "component"),
            relationship = "one-to-one"
          ) |>
          dplyr::mutate(
            record_id = ..1,
            candidate_id = ..3,
            final_model_built_at = ..4,
            variance_partition_built_at = ..4
          )
      }
    ) |>
    purrr::list_rbind() |>
    dplyr::semi_join(
      data_variance,
      by = dplyr::join_by("record_id", "component")
    ) |>
    dplyr::select(
      dplyr::any_of(base::setdiff(base::names(data_variance), "age"))
    )

  res <-
    data_labelled |>
    dplyr::rows_update(
      y = data_components,
      by = base::c("record_id", "component"),
      unmatched = "error"
    ) |>
    dplyr::mutate(
      dplyr::across(
        .cols = dplyr::all_of(vec_columns_not_refitted),
        .fns = ~ dplyr::if_else(
          condition = .data[["penalty_form"]] %in% "ridge",
          true = NA,
          false = .x
        )
      )
    )

  return(res)
}
