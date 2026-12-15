#' @title Resolve the Model Availability and Coverage of Temporal Slices
#' @description
#' Combines the per-slice pipeline status, the metadata of each slice's
#' terminal model target, and the slice coverage categories into one
#' availability status and one checked coverage category per slice, as
#' published in the temporal synthesis tables.
#' @param data_slice_status
#' Data frame with one row per slice, as returned by
#' [classify_sjsdm_timeslice_status()] without its shared row: columns
#' `slice_id`, `status`, `reason_code`, `root_target`, `root_error`, and
#' `model_source`. `slice_id` must be unique and not missing.
#' @param data_target_meta
#' Data frame of target metadata with columns `name` and `error`, for
#' example from [targets::tar_meta()]. Only the rows of the terminal
#' targets `<terminal_target_prefix><slice_id>` are used.
#' @param data_slice_coverage
#' Optional data frame with columns `slice_id` and `coverage_category`, as
#' returned by [classify_temporal_slice_coverage()]. `NULL` (default) means
#' the store has no coverage descriptors.
#' @param vec_excluded_slice_ids
#' Character vector of the slices excluded in the configuration profile.
#' Default: none.
#' @param terminal_target_prefix
#' Single string. Prefix of the terminal main-route target of each slice.
#' Default: `"list_jsdm_variance_partition_"`.
#' @return
#' A tibble with one row per row of `data_slice_status` and columns
#' `slice_id`, `availability_status`, `infeasibility_reason`,
#' `root_target`, `model_error`, and `coverage_category`.
#' @details
#' The availability of each slice is the first rule that applies:
#' \enumerate{
#'   \item Excluded in the profile: `expected_infeasible`, reason
#'     `excluded_in_configuration`.
#'   \item Outside the modelled window: `outside_window`.
#'   \item A low-coverage slice or a slice without a model
#'     (`model_source` `"low_coverage"` or `"none"`): its pipeline status,
#'     with `ok` reported as `available`.
#'   \item No metadata row for the terminal target: `missing_model`.
#'   \item A pipeline status other than `ok`: that status.
#'   \item A terminal target built without error: `available`.
#'   \item Otherwise its pipeline status.
#' }
#' The pipeline stores keep going after an error, so the terminal target of
#' a slice that stopped upstream, or whose fit failed, is still built,
#' holding `NULL` without an error. This is why rule 5 precedes rule 6. The
#' pipeline status must therefore be judged on current targets only (see
#' `vec_current_target_names` in [classify_sjsdm_timeslice_status()]), so
#' that errors of retired targets do not mark a slice as failed.
#'
#' The coverage category is `"not_possible"` for a slice without a
#' category that is `expected_infeasible`, and for a slice with a category
#' whose model is not `available`; otherwise it is the slice's category.
#' @seealso [classify_sjsdm_timeslice_status()],
#'   [classify_temporal_slice_coverage()]
#' @examples
#' resolve_temporal_slice_availability(
#'   data_slice_status = tibble::tibble(
#'     slice_id = base::c("timeslice_500", "timeslice_1000"),
#'     status = base::c("ok", "unexpected_error"),
#'     reason_code = base::c(NA_character_, "unclassified_error"),
#'     root_target = base::c(NA_character_, "mod_jsdm_timeslice_1000"),
#'     root_error = base::c(NA_character_, "out of memory"),
#'     model_source = "main"
#'   ),
#'   data_target_meta = tibble::tibble(
#'     name = base::c(
#'       "list_jsdm_variance_partition_timeslice_500",
#'       "list_jsdm_variance_partition_timeslice_1000"
#'     ),
#'     error = NA_character_
#'   ),
#'   data_slice_coverage = tibble::tibble(
#'     slice_id = base::c("timeslice_500", "timeslice_1000"),
#'     coverage_category = base::c("excellent", "good")
#'   )
#' )
#' @export
resolve_temporal_slice_availability <- function(
    data_slice_status = NULL,
    data_target_meta = NULL,
    data_slice_coverage = NULL,
    vec_excluded_slice_ids = base::character(),
    terminal_target_prefix = "list_jsdm_variance_partition_") {
  assertthat::assert_that(
    base::is.data.frame(data_slice_status),
    base::all(
      base::c(
        "slice_id",
        "status",
        "reason_code",
        "root_target",
        "root_error",
        "model_source"
      ) %in% base::colnames(data_slice_status)
    ),
    msg = stringr::str_c(
      "data_slice_status must be a data frame with slice_id, status,",
      " reason_code, root_target, root_error, and model_source."
    )
  )

  assertthat::assert_that(
    !base::anyNA(data_slice_status[["slice_id"]]),
    !base::anyDuplicated(data_slice_status[["slice_id"]]),
    msg = "slice_id in data_slice_status must be unique and not missing."
  )

  assertthat::assert_that(
    base::is.data.frame(data_target_meta),
    base::all(
      base::c("name", "error") %in% base::colnames(data_target_meta)
    ),
    msg = "data_target_meta must be a data frame with name and error."
  )

  assertthat::assert_that(
    base::is.null(data_slice_coverage) ||
      (
        base::is.data.frame(data_slice_coverage) &&
          base::all(
            base::c("slice_id", "coverage_category") %in%
              base::colnames(data_slice_coverage)
          )
      ),
    msg = stringr::str_c(
      "data_slice_coverage must be NULL or a data frame with slice_id and",
      " coverage_category."
    )
  )

  assertthat::assert_that(
    base::is.character(vec_excluded_slice_ids),
    msg = "vec_excluded_slice_ids must be a character vector."
  )

  assertthat::assert_that(
    assertthat::is.string(terminal_target_prefix),
    msg = "terminal_target_prefix must be one string."
  )


  data_coverage_lookup <-
    if (
      base::is.null(data_slice_coverage)
    ) {
      tibble::tibble(
        slice_id = base::character(),
        coverage_category = base::character()
      )
    } else {
      data_slice_coverage |>
        dplyr::select("slice_id", "coverage_category")
    }

  # First metadata row of each target, as the terminal error of a slice
  data_terminal_meta <-
    data_target_meta |>
    dplyr::select("name", "error") |>
    dplyr::filter(!base::duplicated(.data[["name"]])) |>
    dplyr::rename(terminal_error = "error")

  data_availability <-
    data_slice_status |>
    dplyr::select(
      "slice_id",
      "status",
      "reason_code",
      "root_target",
      "root_error",
      "model_source"
    ) |>
    dplyr::mutate(
      terminal_target = stringr::str_c(
        terminal_target_prefix,
        .data[["slice_id"]]
      )
    ) |>
    dplyr::left_join(
      data_terminal_meta,
      by = dplyr::join_by("terminal_target" == "name"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      availability_rule = dplyr::case_when(
        .data[["slice_id"]] %in% vec_excluded_slice_ids ~ "excluded",
        .data[["status"]] %in% "outside_window" ~ "outside_window",
        .data[["model_source"]] %in% base::c("low_coverage", "none") ~
          "low_coverage",
        !.data[["terminal_target"]] %in% data_target_meta[["name"]] ~
          "missing_model",
        !.data[["status"]] %in% "ok" ~ "slice_status",
        base::is.na(.data[["terminal_error"]]) |
          !base::nzchar(.data[["terminal_error"]]) ~ "available",
        .default = "slice_status"
      ),
      flag_slice_status = .data[["availability_rule"]] %in%
        base::c("low_coverage", "slice_status"),
      availability_status = dplyr::case_when(
        .data[["availability_rule"]] == "excluded" ~ "expected_infeasible",
        .data[["availability_rule"]] == "low_coverage" &
          .data[["status"]] %in% "ok" ~ "available",
        .data[["flag_slice_status"]] ~ .data[["status"]],
        .default = .data[["availability_rule"]]
      ),
      infeasibility_reason = dplyr::case_when(
        .data[["availability_rule"]] == "excluded" ~
          "excluded_in_configuration",
        .data[["availability_rule"]] == "outside_window" ~
          .data[["reason_code"]],
        .data[["flag_slice_status"]] ~ .data[["reason_code"]],
        .default = NA_character_
      ),
      root_target = dplyr::case_when(
        .data[["availability_rule"]] == "missing_model" ~
          .data[["terminal_target"]],
        .data[["flag_slice_status"]] ~ .data[["root_target"]],
        .default = NA_character_
      ),
      model_error = dplyr::case_when(
        .data[["flag_slice_status"]] ~ .data[["root_error"]],
        .default = NA_character_
      )
    ) |>
    dplyr::select(
      "slice_id",
      "availability_status",
      "infeasibility_reason",
      "root_target",
      "model_error"
    ) |>
    dplyr::mutate(
      dplyr::across(
        .cols = -"slice_id",
        .fns = base::as.character
      )
    )

  res <-
    data_availability |>
    dplyr::left_join(
      data_coverage_lookup,
      by = dplyr::join_by("slice_id"),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      coverage_category = dplyr::case_when(
        base::is.na(.data[["coverage_category"]]) &
          .data[["availability_status"]] %in% "expected_infeasible" ~
          "not_possible",
        !base::is.na(.data[["coverage_category"]]) &
          !.data[["availability_status"]] %in% "available" ~
          "not_possible",
        .default = .data[["coverage_category"]]
      )
    )

  return(res)
}
