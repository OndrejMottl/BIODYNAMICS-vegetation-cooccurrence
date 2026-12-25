#' @title Compute the Largest Difference of Two Variance Partitions
#' @description
#' Compares the `results` tables of two `sjSDManova` objects of the same
#' model and returns the largest absolute difference of their values.
#' @param anova_refit,anova_production
#' Objects from [compute_jsdm_variance_partition()], or `NULL` when a
#' partition is missing. The element `results` is a data frame with the
#' character column `models` and numeric value columns.
#' @return
#' One number: the largest absolute difference over the finite values, or
#' `NA` when the two partitions cannot count as the same table.
#' @details
#' The tables are matched row by row through `models` and compared over
#' every numeric column of the production table. The result is `NA` when
#' * a partition is `NULL`;
#' * the tables hold other `models`, or the refit lacks a value column;
#' * a value that is not finite in one table differs from the other table
#'   (a missing value matches only a missing value, an infinite value only
#'   the same infinite value);
#' * no finite value is left to compare.
#' @seealso [diagnose_association_penalised_ridge_control()],
#'   [compute_jsdm_variance_partition()]
#' @examples
#' anova_production <-
#'   base::list(
#'     results = base::data.frame(models = "Full", ll = -5)
#'   )
#' compute_association_partition_difference(
#'   anova_refit = anova_production,
#'   anova_production = anova_production
#' )
#' @export
compute_association_partition_difference <- function(
  anova_refit,
  anova_production
) {
  list_partitions <-
    base::list(
      anova_refit = anova_refit,
      anova_production = anova_production
    )

  # A missing partition is allowed; any other object must hold the table.
  list_partitions |>
    purrr::iwalk(
      .f = ~ assertthat::assert_that(
        base::is.null(.x) ||
          (
            base::is.list(.x) &&
              base::is.data.frame(purrr::pluck(.x, "results")) &&
              "models" %in% base::names(purrr::pluck(.x, "results"))
          ),
        msg = stringr::str_glue(
          "`{.y}` must be NULL or hold a data frame `results` with the ",
          "column `models`."
        )
      )
    )

  if (
    base::is.null(anova_refit) || base::is.null(anova_production)
  ) {
    return(NA_real_)
  }

  data_refit <-
    purrr::chuck(anova_refit, "results")

  data_production <-
    purrr::chuck(anova_production, "results")

  vec_value_columns <-
    data_production |>
    dplyr::select(dplyr::where(base::is.numeric)) |>
    base::names()

  flag_same_table <-
    base::setequal(
      dplyr::pull(data_refit, "models"),
      dplyr::pull(data_production, "models")
    ) &&
    base::all(vec_value_columns %in% base::names(data_refit))

  if (
    !flag_same_table
  ) {
    return(NA_real_)
  }

  data_values <-
    dplyr::inner_join(
      data_refit |>
        dplyr::select("models", dplyr::all_of(vec_value_columns)) |>
        tidyr::pivot_longer(
          cols = dplyr::all_of(vec_value_columns),
          names_to = "value_name",
          values_to = "value_refit"
        ),
      data_production |>
        dplyr::select("models", dplyr::all_of(vec_value_columns)) |>
        tidyr::pivot_longer(
          cols = dplyr::all_of(vec_value_columns),
          names_to = "value_name",
          values_to = "value_production"
        ),
      by = dplyr::join_by("models", "value_name"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      flag_finite = base::is.finite(.data[["value_refit"]]) &
        base::is.finite(.data[["value_production"]]),
      # Both missing, or the same infinite value.
      flag_same_non_finite = dplyr::case_when(
        .data[["flag_finite"]] ~ NA,
        base::is.na(.data[["value_refit"]]) |
          base::is.na(.data[["value_production"]]) ~
          base::is.na(.data[["value_refit"]]) &
            base::is.na(.data[["value_production"]]),
        .default = .data[["value_refit"]] == .data[["value_production"]]
      )
    )

  flag_non_finite_differ <-
    base::any(
      !dplyr::pull(data_values, "flag_same_non_finite"),
      na.rm = TRUE
    )

  data_values_finite <-
    dplyr::filter(data_values, .data[["flag_finite"]])

  if (
    flag_non_finite_differ || base::nrow(data_values_finite) == 0L
  ) {
    return(NA_real_)
  }

  res <-
    base::max(
      base::abs(
        dplyr::pull(data_values_finite, "value_refit") -
          dplyr::pull(data_values_finite, "value_production")
      )
    )

  return(res)
}
