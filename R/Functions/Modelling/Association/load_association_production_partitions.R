#' @title Load the Variance Partitions of the Production Models
#' @description
#' Reads, for every source model in a refit design, the variance partition
#' of its selected production model from its own store.
#' @param data_design
#' A data frame from [build_association_replicate_design()] or a design
#' built on it, with at least `source_model_id`, `store_path`,
#' `target_suffix` and `model_route` (`"main"` or `"low_coverage"`).
#' @param read_target_fn
#' Function with the arguments `name` and `store` that reads one target.
#' Default [targets::tar_read_raw()]; injected in tests.
#' @return
#' A tibble with one row per source model and the columns
#' `source_model_id`, `partition_target_name` and
#' `list_variance_partition`, a list column holding the stored
#' `sjSDManova` object.
#' @details
#' The main route reads `list_jsdm_variance_partition_<suffix>` and the
#' low-coverage route `list_low_coverage_jsdm_variance_partition_<suffix>`,
#' the targets of the production pipelines. The store is only read; a
#' missing target aborts through `read_target_fn`.
#' @seealso [load_association_production_records()],
#'   [diagnose_association_penalised_ridge_control()]
#' @examples
#' \dontrun{
#' load_association_production_partitions(
#'   data_design = data_penalised_ridge_design
#' )
#' }
#' @export
load_association_production_partitions <- function(
  data_design,
  read_target_fn = targets::tar_read_raw
) {
  vec_required_columns <-
    base::c("source_model_id", "store_path", "target_suffix", "model_route")

  assertthat::assert_that(
    base::is.data.frame(data_design) &&
      base::nrow(data_design) > 0L,
    msg = "`data_design` must be a non-empty data frame."
  )

  assertthat::assert_that(
    base::all(vec_required_columns %in% base::names(data_design)),
    msg = stringr::str_c(
      "`data_design` must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.function(read_target_fn),
    msg = "`read_target_fn` must be a function."
  )

  data_models <-
    data_design |>
    dplyr::distinct(
      .data[["source_model_id"]],
      .data[["store_path"]],
      .data[["target_suffix"]],
      .data[["model_route"]]
    )

  vec_routes_unknown <-
    base::setdiff(
      dplyr::pull(data_models, "model_route"),
      base::c("main", "low_coverage")
    )

  if (
    base::length(vec_routes_unknown) > 0L
  ) {
    cli::cli_abort(
      c(
        "Unknown model route{?s}: {.val {vec_routes_unknown}}.",
        "i" = "The route must be \"main\" or \"low_coverage\"."
      )
    )
  }

  data_targets <-
    data_models |>
    dplyr::mutate(
      partition_target_name = stringr::str_c(
        dplyr::if_else(
          condition = .data[["model_route"]] == "main",
          true = "list_jsdm_variance_partition_",
          false = "list_low_coverage_jsdm_variance_partition_"
        ),
        .data[["target_suffix"]]
      )
    )

  list_partitions <-
    base::seq_len(base::nrow(data_targets)) |>
    purrr::map(
      .f = ~ read_target_fn(
        name = dplyr::pull(data_targets, "partition_target_name")[[.x]],
        store = dplyr::pull(data_targets, "store_path")[[.x]]
      )
    )

  res <-
    data_targets |>
    dplyr::mutate(list_variance_partition = list_partitions) |>
    dplyr::select(
      "source_model_id",
      "partition_target_name",
      "list_variance_partition"
    )

  return(res)
}
