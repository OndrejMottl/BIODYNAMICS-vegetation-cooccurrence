#' @title Archive Incompatible sjSDM CV Calibration Evidence
#' @description
#' Classifies the saved calibration result of each representative against
#' its current prepared inputs, and moves the evidence folder of every
#' result whose inputs are incompatible into a run-specific archive.
#' @param data_representatives
#' Representatives to check, with columns `analysis_id`, `tier_id`,
#' `continent_id`, `resolution_id`, `scale_id`, `store_path`,
#' `target_suffix` and `is_temporal`.
#' @param run_id
#' Non-empty identifier of the calibration run; it names the archive folder.
#' @param path_evidence
#' Root of the calibration evidence, holding
#' `<profile_id>/<scale_id>/<resolution_id>/calibration_result.qs`.
#' @param load_evidence_function,read_target_function
#' Injectable readers of the saved result and of cached production targets.
#' @param validate_evidence_function
#' Injectable evidence classifier with the arguments and behaviour of
#' [validate_sjsdm_cv_calibration_evidence()].
#' @param verbose
#' Logical. If `TRUE` (default), progress messages are printed to
#' the console via `cli`.
#' @return
#' A tibble with one row per representative: `profile_id`, `scale_id`,
#' `resolution_id`, `evidence_status` (`missing` when no result is saved,
#' otherwise the classifier status), `path_original`, `path_archive` (`NA`
#' unless moved), and the previous accepted budget as `previous_budget_order`,
#' `previous_n_iter_initial`, `previous_n_iter_max` and
#' `previous_n_sampling` (`NA` when no accepted budget is saved).
#' @details
#' Only `incompatible_inputs` evidence is moved, to
#' `<path_evidence>/_archive/<run_id>_incompatible_inputs/<profile_id>/`
#' `<scale_id>/<resolution_id>/`. The folder is moved whole, with its
#' checkpoints and fingerprints, and never deleted; an existing archive
#' destination is an error. `compatible_legacy` evidence stays in place for
#' the verified migration of the calibration component, and accepted
#' evidence stays in place for reuse. The profile is
#' `project_paleo_temporal_<continent_id>` for temporal representatives and
#' `project_<analysis_id>_<tier_id>` otherwise.
#' @seealso [validate_sjsdm_cv_calibration_evidence()]
#' @examples
#' \dontrun{
#' save_sjsdm_cv_calibration_evidence_archive(
#'   data_representatives = data_representatives,
#'   run_id = "20261206_090000"
#' )
#' }
#' @export
save_sjsdm_cv_calibration_evidence_archive <- function(
    data_representatives,
    run_id,
    path_evidence = here::here("Data", "Temp", "Sjsdm_cv_calibration"),
    load_evidence_function = qs2::qs_read,
    read_target_function = targets::tar_read_raw,
    validate_evidence_function = validate_sjsdm_cv_calibration_evidence,
    verbose = TRUE) {
  vec_required_columns <-
    base::c(
      "analysis_id",
      "tier_id",
      "continent_id",
      "resolution_id",
      "scale_id",
      "store_path",
      "target_suffix",
      "is_temporal"
    )

  assertthat::assert_that(
    base::is.data.frame(data_representatives),
    base::all(vec_required_columns %in% base::colnames(data_representatives)),
    msg = stringr::str_c(
      "data_representatives must be a data frame with columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )
  assertthat::assert_that(
    base::is.character(run_id),
    base::length(run_id) == 1L,
    !base::is.na(run_id),
    base::nzchar(run_id),
    msg = "run_id must be one non-empty string."
  )
  assertthat::assert_that(
    base::is.character(path_evidence),
    base::length(path_evidence) == 1L,
    !base::is.na(path_evidence),
    msg = "path_evidence must be one path."
  )
  assertthat::assert_that(
    base::is.function(load_evidence_function),
    base::is.function(read_target_function),
    base::is.function(validate_evidence_function),
    msg = "The evidence readers and classifier must be functions."
  )
  assertthat::assert_that(
    assertthat::is.flag(verbose),
    msg = "verbose must be TRUE or FALSE."
  )

  path_archive_root <-
    fs::path(
      path_evidence,
      "_archive",
      stringr::str_c(run_id, "_incompatible_inputs")
    )

  data_archive <-
    data_representatives |>
    base::nrow() |>
    base::seq_len() |>
    purrr::map(
      .f = ~ {
        data_unit <-
          data_representatives[.x, , drop = FALSE]
        flag_temporal <-
          base::isTRUE(base::as.logical(data_unit[["is_temporal"]][[1L]]))
        profile_id <-
          if (
            flag_temporal
          ) {
            stringr::str_c(
              "project_paleo_temporal_",
              data_unit[["continent_id"]][[1L]]
            )
          } else {
            stringr::str_c(
              "project_",
              data_unit[["analysis_id"]][[1L]],
              "_",
              data_unit[["tier_id"]][[1L]]
            )
          }
        path_relative <-
          fs::path(
            profile_id,
            data_unit[["scale_id"]][[1L]],
            data_unit[["resolution_id"]][[1L]]
          )
        path_original <-
          fs::path(path_evidence, path_relative)
        file_result <-
          fs::path(path_original, "calibration_result.qs")
        list_result <-
          if (
            base::file.exists(file_result)
          ) {
            load_evidence_function(file = file_result)
          } else {
            NULL
          }

        evidence_status <-
          if (
            base::is.null(list_result)
          ) {
            "missing"
          } else {
            store_path <-
              data_unit[["store_path"]][[1L]]
            target_suffix <-
              data_unit[["target_suffix"]][[1L]]
            list_check <-
              validate_evidence_function(
                list_result = list_result,
                list_prepared_folds = read_target_function(
                  name = stringr::str_c(
                    "list_sjsdm_prepared_tuning_folds_",
                    target_suffix
                  ),
                  store = store_path
                ),
                config_model_fitting = read_target_function(
                  name = if (
                    flag_temporal
                  ) {
                    "config_model_fitting"
                  } else {
                    stringr::str_c("config_model_fitting_", target_suffix)
                  },
                  store = store_path
                )
              )
            purrr::chuck(list_check, "status")
          }

        path_archive <-
          if (
            evidence_status != "incompatible_inputs"
          ) {
            NA_character_
          } else {
            path_destination <-
              fs::path(path_archive_root, path_relative)
            if (
              fs::dir_exists(path_destination) ||
                fs::file_exists(path_destination)
            ) {
              cli::cli_abort(
                base::c(
                  "The archive destination already exists.",
                  "x" = "Destination: {.path {path_destination}}",
                  "i" = "Evidence in {.path {path_original}} was not moved."
                )
              )
            }
            fs::dir_create(fs::path_dir(path_destination))
            # The folder is moved whole, never deleted, so the original
            #   evidence, checkpoints and fingerprints stay auditable.
            fs::file_move(path = path_original, new_path = path_destination)
            if (
              isTRUE(verbose)
            ) {
              cli::cli_inform(
                base::c(
                  "i" = "Archived incompatible evidence of {path_relative}.",
                  " " = "Moved to {.path {path_destination}}."
                )
              )
            }
            base::as.character(path_destination)
          }

        data_previous_budget <-
          purrr::pluck(
            .x = list_result,
            "data_accepted_budget",
            .default = NULL
          )

        tibble::tibble(
          profile_id = profile_id,
          scale_id = data_unit[["scale_id"]][[1L]],
          resolution_id = data_unit[["resolution_id"]][[1L]],
          evidence_status = evidence_status,
          path_original = base::as.character(path_original),
          path_archive = path_archive,
          previous_budget_order = base::as.integer(
            purrr::pluck(
              .x = data_previous_budget,
              "budget_order",
              1L,
              .default = NA_integer_
            )
          ),
          previous_n_iter_initial = base::as.integer(
            purrr::pluck(
              .x = data_previous_budget,
              "n_iter_initial",
              1L,
              .default = NA_integer_
            )
          ),
          previous_n_iter_max = base::as.integer(
            purrr::pluck(
              .x = data_previous_budget,
              "n_iter_max",
              1L,
              .default = NA_integer_
            )
          ),
          previous_n_sampling = base::as.integer(
            purrr::pluck(
              .x = data_previous_budget,
              "n_sampling",
              1L,
              .default = NA_integer_
            )
          )
        )
      }
    ) |>
    purrr::list_rbind()

  # A zero-row input still returns the documented typed columns.
  res <-
    dplyr::bind_rows(
      tibble::tibble(
        profile_id = base::character(),
        scale_id = base::character(),
        resolution_id = base::character(),
        evidence_status = base::character(),
        path_original = base::character(),
        path_archive = base::character(),
        previous_budget_order = base::integer(),
        previous_n_iter_initial = base::integer(),
        previous_n_iter_max = base::integer(),
        previous_n_sampling = base::integer()
      ),
      data_archive
    )

  return(res)
}
