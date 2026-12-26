#' @title Load the Ridge Refits of the Penalised Fossil Models
#' @description
#' Reads from the store of the ridge refits everything that the
#' association records and the variance tables take from it: the refits
#' with the production seed, with their variance partitions and the
#' provenance of their targets, and the cross-validation comparison of the
#' ridge penalty.
#' @param store_path
#' A single character string, the path to the store of
#' `R/Pipelines/pipeline_paleo_penalised_ridge.R`.
#' @param vec_regularization_variants
#' Character vector of the refit variants to load. Default
#' `c("ridge", "no_penalty")`.
#' @param read_target_fn
#' Function with the arguments `name` and `store` that reads one target.
#' Default [targets::tar_read_raw()]; injected in tests.
#' @param meta_fn
#' Function used to load target metadata, with the arguments `fields`,
#' `complete_only` and `store`. Default [targets::tar_meta()].
#' @return
#' A list with two tibbles:
#' \describe{
#'   \item{`data_refits`}{One row per production-seed refit of the
#'     requested variants, with the columns of
#'     [fit_association_penalised_ridge_model()] and three more:
#'     `refit_target_name`, `refit_target_hash` and `refit_built_at`,
#'     the name, content hash and build time of the branch target that
#'     holds the refit.}
#'   \item{`data_rescore_comparison`}{The cross-validation comparison from
#'     [summarise_association_ridge_cv_comparison()], as stored.}
#' }
#' @details
#' The refits are read branch by branch, because the whole target holds
#' about 700 MB. The branches of `data_penalised_ridge_fit` follow the rows
#' of `data_penalised_ridge_design`; the function checks this for every
#' branch it reads by comparing the `replicate_id` of the refit with that
#' of the design row. It stops when the numbers of branches and design
#' rows differ, when a requested branch failed or has no metadata, or when
#' a requested variant has no refit. The store is only read.
#' @seealso [resolve_association_penalty_form()],
#'   [build_association_ridge_record_set()],
#'   [build_association_ridge_variance_table()]
#' @examples
#' \dontrun{
#' load_association_ridge_refits(
#'   store_path = here::here(
#'     "Data/targets/paleo_penalised_ridge",
#'     "pipeline_paleo_penalised_ridge"
#'   )
#' )
#' }
#' @export
load_association_ridge_refits <- function(
  store_path,
  vec_regularization_variants = base::c("ridge", "no_penalty"),
  read_target_fn = targets::tar_read_raw,
  meta_fn = targets::tar_meta
) {
  assertthat::assert_that(
    assertthat::is.string(store_path),
    msg = "`store_path` must be a single character string."
  )

  assertthat::assert_that(
    base::is.character(vec_regularization_variants) &&
      base::length(vec_regularization_variants) > 0L &&
      !base::anyNA(vec_regularization_variants),
    msg = stringr::str_c(
      "`vec_regularization_variants` must be a non-empty character ",
      "vector."
    )
  )

  assertthat::assert_that(
    base::is.function(read_target_fn),
    msg = "`read_target_fn` must be a function."
  )

  assertthat::assert_that(
    base::is.function(meta_fn),
    msg = "`meta_fn` must be a function."
  )

  data_design <-
    read_target_fn(
      name = "data_penalised_ridge_design",
      store = store_path
    )

  vec_variants_missing <-
    base::setdiff(
      vec_regularization_variants,
      dplyr::pull(data_design, "regularization_variant")
    )

  if (
    base::length(vec_variants_missing) > 0L
  ) {
    cli::cli_abort(
      c(
        "The ridge store holds no refit of {base::length(vec_variants_missing)}
        requested variant{?s}.",
        "x" = "{vec_variants_missing}"
      )
    )
  }

  data_meta <-
    meta_fn(
      fields = base::c("name", "error", "data", "time", "children"),
      complete_only = FALSE,
      store = store_path
    )

  vec_branch_names <-
    data_meta |>
    dplyr::filter(.data[["name"]] == "data_penalised_ridge_fit") |>
    dplyr::pull("children") |>
    base::unlist(use.names = FALSE)

  if (
    base::length(vec_branch_names) != base::nrow(data_design)
  ) {
    cli::cli_abort(
      c(
        "The refits of the ridge store do not match its design.",
        "x" = "{base::length(vec_branch_names)} branches for
        {base::nrow(data_design)} design rows.",
        "i" = "Run the component {.file 10_fit_paleo_penalised_ridge.R}
        with the argument {.val full}."
      )
    )
  }

  data_branches <-
    data_design |>
    dplyr::mutate(refit_target_name = vec_branch_names) |>
    dplyr::filter(
      .data[["regularization_variant"]] %in% vec_regularization_variants,
      .data[["replicate_type"]] == "production_seed"
    ) |>
    dplyr::select("replicate_id", "refit_target_name") |>
    dplyr::left_join(
      data_meta |>
        dplyr::select(
          refit_target_name = "name",
          "error",
          refit_target_hash = "data",
          refit_built_at = "time"
        ),
      by = dplyr::join_by("refit_target_name"),
      relationship = "one-to-one"
    )

  vec_branches_failed <-
    data_branches |>
    dplyr::filter(
      !base::is.na(.data[["error"]]) |
        base::is.na(.data[["refit_target_hash"]])
    ) |>
    dplyr::pull("refit_target_name")

  if (
    base::length(vec_branches_failed) > 0L
  ) {
    cli::cli_abort(
      c(
        "{base::length(vec_branches_failed)} refit{?s} of the ridge store
        failed or {?has/have} no metadata.",
        "x" = "{vec_branches_failed}"
      )
    )
  }

  data_refits_read <-
    dplyr::pull(data_branches, "refit_target_name") |>
    purrr::map(.f = ~ read_target_fn(name = .x, store = store_path)) |>
    purrr::list_rbind()

  if (
    !base::identical(
      dplyr::pull(data_refits_read, "replicate_id"),
      dplyr::pull(data_branches, "replicate_id")
    )
  ) {
    cli::cli_abort(
      "A refit of the ridge store does not belong to its design row."
    )
  }

  res <-
    base::list(
      data_refits = dplyr::bind_cols(
        data_refits_read,
        dplyr::select(
          data_branches,
          "refit_target_name",
          "refit_target_hash",
          "refit_built_at"
        )
      ),
      data_rescore_comparison = read_target_fn(
        name = "data_penalised_ridge_rescore_comparison",
        store = store_path
      )
    )

  return(res)
}
