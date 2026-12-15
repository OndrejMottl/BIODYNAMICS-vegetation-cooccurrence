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
#'   \item A store with coverage descriptors but none for the slice: the
#'     slice stopped upstream, so its pipeline status decides, unless that
#'     status is `ok`.
#'   \item A terminal target built without error: `available`.
#'   \item Otherwise its pipeline status.
#' }
#' The terminal target of a slice that stopped upstream is still built,
#' holding `NULL` without an error, which is why rule 5 precedes rule 6.
#' Stores built before the low-coverage targets have no coverage
#' descriptors and skip rule 5.
#'
#' The coverage category is `"not_possible"` for a slice without a
#' category that is `expected_infeasible`, and for a slice with a category
#' whose model is not `available`; otherwise it is the slice's category.
#' @seealso [classify_sjsdm_timeslice_status()],
#'   [classify_temporal_slice_coverage()]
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

  flag_coverage_store <-
    base::nrow(data_coverage_lookup) > 0L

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
    purrr::pmap(
      .f = function(
          slice_id,
          status,
          reason_code,
          root_target,
          root_error,
          model_source) {
        target_terminal <-
          stringr::str_c(terminal_target_prefix, slice_id)

        vec_terminal_error <-
          data_target_meta[["error"]][
            data_target_meta[["name"]] == target_terminal
          ]

        list_status_slice <-
          base::list(
            status = status,
            reason_code = reason_code,
            root_target = root_target,
            root_error = root_error
          )

        list_status <-
          if (
            slice_id %in% vec_excluded_slice_ids
          ) {
            base::list(
              status = "expected_infeasible",
              reason_code = "excluded_in_configuration",
              root_target = NA_character_,
              root_error = NA_character_
            )
          } else if (
            status == "outside_window"
          ) {
            base::list(
              status = "outside_window",
              reason_code = reason_code,
              root_target = NA_character_,
              root_error = NA_character_
            )
          } else if (
            base::isTRUE(model_source %in% base::c("low_coverage", "none"))
          ) {
            purrr::list_modify(
              list_status_slice,
              status = dplyr::if_else(status == "ok", "available", status)
            )
          } else if (
            base::length(vec_terminal_error) == 0L
          ) {
            base::list(
              status = "missing_model",
              reason_code = NA_character_,
              root_target = target_terminal,
              root_error = NA_character_
            )
          } else if (
            flag_coverage_store &&
              base::is.na(model_source) &&
              status != "ok"
          ) {
            list_status_slice
          } else if (
            base::is.na(vec_terminal_error[[1L]]) ||
              !base::nzchar(vec_terminal_error[[1L]])
          ) {
            base::list(
              status = "available",
              reason_code = NA_character_,
              root_target = NA_character_,
              root_error = NA_character_
            )
          } else {
            list_status_slice
          }

        tibble::tibble(
          slice_id = slice_id,
          availability_status = base::as.character(list_status[["status"]]),
          infeasibility_reason = base::as.character(
            list_status[["reason_code"]]
          ),
          root_target = base::as.character(list_status[["root_target"]]),
          model_error = base::as.character(list_status[["root_error"]])
        )
      }
    ) |>
    purrr::list_rbind()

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
