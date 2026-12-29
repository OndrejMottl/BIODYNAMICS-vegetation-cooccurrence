#' @title Run a Pipeline of Association Refits
#' @description
#' Runs a pipeline that refits production models, checks that the
#' production stores did not change, and stops when a target failed.
#' @param path_pipeline
#' Character scalar. The path of the pipeline script, from the project
#' root.
#' @param vec_production_store_paths
#' Character vector. The production stores that the refits read.
#' @param run_fn
#' The function that runs the pipeline. Default [run_pipeline()];
#' injected in tests.
#' @param checksum_fn
#' The function that takes the checksums of the stores. Default
#' [compute_store_metadata_checksums()]; injected in tests.
#' @param store_path
#' Character scalar. The store of the pipeline. Default: the store of the
#' active profile.
#' @param meta_fn
#' The function that reads the metadata of the store. Default
#' [targets::tar_meta()]; injected in tests.
#' @param verbose
#' Logical. If `TRUE` (default), progress messages are printed to the
#' console via `cli`.
#' @return
#' The path of the store, invisibly.
#' @details
#' The pipelines go on after a failed refit, so the failed targets are
#' listed here; a rerun reuses every finished refit. The stores are also
#' compared when the pipeline stopped with an error. Only errors of the
#' latest run count: the metadata keeps the records of branches that the
#' pipeline no longer has.
#' @seealso [run_pipeline()], [compute_store_metadata_checksums()]
#' @examples
#' \dontrun{
#' run_association_refit_pipeline(
#'   path_pipeline = "R/Pipelines/pipeline_paleo_association_site_groups.R",
#'   vec_production_store_paths = vec_production_store_paths
#' )
#' }
#' @export
run_association_refit_pipeline <- function(
  path_pipeline,
  vec_production_store_paths,
  run_fn = run_pipeline,
  checksum_fn = compute_store_metadata_checksums,
  store_path = resolve_pipeline_store_path(
    pipeline_script = here::here(path_pipeline),
    target_store = load_active_config_value("target_store")
  ),
  meta_fn = targets::tar_meta,
  verbose = TRUE
) {
  assertthat::assert_that(
    assertthat::is.string(path_pipeline),
    base::is.character(vec_production_store_paths),
    base::length(vec_production_store_paths) > 0L,
    assertthat::is.string(store_path),
    msg = stringr::str_c(
      "`path_pipeline` and `store_path` must be single strings and ",
      "`vec_production_store_paths` one or more paths."
    )
  )

  assertthat::assert_that(
    base::is.function(run_fn),
    base::is.function(checksum_fn),
    base::is.function(meta_fn),
    msg = "`run_fn`, `checksum_fn` and `meta_fn` must be functions."
  )

  data_checksums_before <-
    checksum_fn(vec_store_paths = vec_production_store_paths)

  time_start <-
    base::Sys.time()

  # The error is kept until the production stores are compared and the
  #   failed targets are listed.
  error_pipeline <-
    rlang::catch_cnd(
      run_fn(
        sel_script = path_pipeline,
        plot_progress = FALSE
      ),
      classes = "error"
    )

  minutes_elapsed <-
    base::difftime(base::Sys.time(), time_start, units = "mins") |>
    base::as.numeric() |>
    base::round(digits = 1)

  data_checksums_changed <-
    dplyr::anti_join(
      data_checksums_before,
      checksum_fn(vec_store_paths = vec_production_store_paths),
      by = dplyr::join_by("store_path", "meta_md5")
    )

  if (
    base::nrow(data_checksums_changed) > 0L
  ) {
    cli::cli_abort(
      c(
        "A production store changed during the run.",
        "x" = "{data_checksums_changed[['store_path']]}"
      ),
      parent = error_pipeline
    )
  }

  if (
    base::isTRUE(verbose)
  ) {
    cli::cli_inform(
      c(
        "v" = "Production stores unchanged
        ({base::length(vec_production_store_paths)} checked).",
        "i" = "Run time: {minutes_elapsed} min."
      )
    )
  }

  if (
    !base::is.null(error_pipeline)
  ) {
    vec_failed_targets <-
      rlang::try_fetch(
        meta_fn(fields = "error", complete_only = TRUE, store = store_path) |>
          dplyr::pull("name"),
        error = function(cnd) base::character(0)
      )

    cli::cli_abort(
      c(
        "The pipeline stopped or left failed targets.",
        rlang::set_names(vec_failed_targets, "x"),
        "i" = "Rerun after the cause is resolved; finished refits are
        reused."
      ),
      parent = error_pipeline
    )
  }

  return(base::invisible(store_path))
}
