#' @title Diagnose the Pass-Through Controls of the Ridge Refits
#' @description
#' Compares each pass-through control of the ridge refits, a refit with
#' the production regularisation and seed, with its stored production
#' model: the residual correlation matrix and the variance partition.
#' @param data_refit_records
#' A data frame of refit records from
#' [fit_association_penalised_ridge_model()] with at least
#' `source_model_id`, `regularization_variant`, `vec_taxon_names`,
#' `mat_residual_correlation` and `list_variance_partition`. Only the rows
#' with `regularization_variant == "production"` are controls.
#' @param data_production_records
#' A data frame from [load_association_production_records()] with
#' `source_model_id`, `vec_taxon_names` and `mat_residual_correlation`.
#' @param data_production_partitions
#' A data frame from [load_association_production_partitions()] with
#' `source_model_id` and `list_variance_partition`.
#' @param tolerance_correlation,tolerance_partition
#' Non-negative numbers: the largest absolute difference of a residual
#' correlation, and of a value of the partition table, at which the
#' control counts as reproduced. Defaults `1e-6`.
#' @return
#' A tibble with one row per control and the columns `source_model_id`,
#' `flag_same_taxa`, `max_abs_difference_correlation`,
#' `max_abs_difference_partition`, `flag_correlation_reproduced`,
#' `flag_partition_reproduced` and `flag_reproduced`.
#' @details
#' The correlation matrices are compared on the taxa in the order of the
#' production record; a control with other taxa gets `NA` differences and
#' is not reproduced. The partitions are compared by
#' [compute_association_partition_difference()]; a control whose partition
#' is missing, has other rows, or holds a missing or infinite value that
#' the other partition does not hold is not reproduced.
#' @seealso [fit_association_penalised_ridge_model()],
#'   [compute_association_partition_difference()],
#'   [load_association_production_records()],
#'   [load_association_production_partitions()]
#' @examples
#' \dontrun{
#' diagnose_association_penalised_ridge_control(
#'   data_refit_records = data_penalised_ridge_fit,
#'   data_production_records = data_penalised_ridge_production_records,
#'   data_production_partitions = data_penalised_ridge_production_partitions
#' )
#' }
#' @export
diagnose_association_penalised_ridge_control <- function(
  data_refit_records,
  data_production_records,
  data_production_partitions,
  tolerance_correlation = 1e-6,
  tolerance_partition = 1e-6
) {
  vec_refit_columns <-
    base::c(
      "source_model_id",
      "regularization_variant",
      "vec_taxon_names",
      "mat_residual_correlation",
      "list_variance_partition"
    )

  assertthat::assert_that(
    base::is.data.frame(data_refit_records) &&
      base::all(vec_refit_columns %in% base::names(data_refit_records)),
    msg = stringr::str_c(
      "`data_refit_records` must be a data frame with the columns ",
      stringr::str_c(vec_refit_columns, collapse = ", "),
      "."
    )
  )

  vec_production_columns <-
    base::c("source_model_id", "vec_taxon_names", "mat_residual_correlation")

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

  assertthat::assert_that(
    base::is.data.frame(data_production_partitions) &&
      base::all(
        base::c("source_model_id", "list_variance_partition") %in%
          base::names(data_production_partitions)
      ),
    msg = stringr::str_c(
      "`data_production_partitions` must be a data frame with the ",
      "columns source_model_id and list_variance_partition."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(tolerance_correlation) &&
      tolerance_correlation >= 0 &&
      assertthat::is.number(tolerance_partition) &&
      tolerance_partition >= 0,
    msg = "Each tolerance must be one non-negative number."
  )

  data_controls <-
    data_refit_records |>
    dplyr::filter(.data[["regularization_variant"]] == "production") |>
    dplyr::select(
      "source_model_id",
      vec_taxon_names_refit = "vec_taxon_names",
      mat_correlation_refit = "mat_residual_correlation",
      list_partition_refit = "list_variance_partition"
    ) |>
    dplyr::left_join(
      data_production_records |>
        dplyr::select(
          "source_model_id",
          vec_taxon_names_production = "vec_taxon_names",
          mat_correlation_production = "mat_residual_correlation"
        ),
      by = dplyr::join_by("source_model_id"),
      relationship = "one-to-one"
    ) |>
    dplyr::left_join(
      data_production_partitions |>
        dplyr::select(
          "source_model_id",
          list_partition_production = "list_variance_partition"
        ),
      by = dplyr::join_by("source_model_id"),
      relationship = "one-to-one"
    )

  data_differences <-
    data_controls |>
    dplyr::mutate(
      flag_same_taxa = purrr::map2_lgl(
        .x = .data[["vec_taxon_names_refit"]],
        .y = .data[["vec_taxon_names_production"]],
        .f = ~ base::setequal(.x, .y) &&
          base::length(.x) == base::length(.y)
      ),
      max_abs_difference_correlation = purrr::pmap_dbl(
        .l = base::list(
          .data[["flag_same_taxa"]],
          .data[["mat_correlation_refit"]],
          .data[["mat_correlation_production"]],
          .data[["vec_taxon_names_production"]]
        ),
        .f = ~ {
          if (
            !..1
          ) {
            return(NA_real_)
          }

          base::max(
            base::abs(..2[..4, ..4, drop = FALSE] - ..3[..4, ..4, drop = FALSE])
          )
        }
      ),
      max_abs_difference_partition = purrr::pmap_dbl(
        .l = base::list(
          .data[["flag_same_taxa"]],
          .data[["list_partition_refit"]],
          .data[["list_partition_production"]]
        ),
        .f = ~ {
          if (
            !..1
          ) {
            return(NA_real_)
          }

          compute_association_partition_difference(
            anova_refit = ..2,
            anova_production = ..3
          )
        }
      )
    )

  res <-
    data_differences |>
    dplyr::mutate(
      flag_correlation_reproduced = !base::is.na(
        .data[["max_abs_difference_correlation"]]
      ) &
        .data[["max_abs_difference_correlation"]] <= tolerance_correlation,
      flag_partition_reproduced = !base::is.na(
        .data[["max_abs_difference_partition"]]
      ) &
        .data[["max_abs_difference_partition"]] <= tolerance_partition,
      flag_reproduced = .data[["flag_correlation_reproduced"]] &
        .data[["flag_partition_reproduced"]]
    ) |>
    dplyr::select(
      "source_model_id",
      "flag_same_taxa",
      "max_abs_difference_correlation",
      "max_abs_difference_partition",
      "flag_correlation_reproduced",
      "flag_partition_reproduced",
      "flag_reproduced"
    )

  return(res)
}
