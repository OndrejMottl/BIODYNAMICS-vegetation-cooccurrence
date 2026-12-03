#' @title Get New Targets Errors
#' @description
#' Compares `{targets}` error metadata before and after a pipeline run and
#' returns errors newly recorded or retried by that run.
#' @param data_errors_before
#' Error metadata captured before execution.
#' @param data_errors_after
#' Error metadata captured after execution.
#' @param vec_errored_target_names
#' Optional character vector of targets that errored during the run, for
#' example from [targets::tar_progress()]. Their errors in
#' `data_errors_after` are returned even when metadata are unchanged.
#' `NULL` (default) compares metadata only.
#' @return
#' A tibble of new error records with `name`, `error`, and `time` columns.
#' Direct target errors precede cascading dependency-load errors while the
#' original order is retained within both groups.
#' @details
#' `{targets}` can keep the earlier metadata time when a target fails again
#' with the same message, so a metadata comparison alone misses a repeated
#' error. `vec_errored_target_names` recovers those errors from the run's
#' progress record.
#' @export
extract_new_target_errors <- function(
    data_errors_before = NULL,
    data_errors_after = NULL,
    vec_errored_target_names = NULL) {
  vec_required_columns <-
    base::c("name", "error", "time")

  assertthat::assert_that(
    base::is.data.frame(data_errors_before),
    base::is.data.frame(data_errors_after),
    base::all(
      vec_required_columns %in%
        base::colnames(data_errors_before)
    ),
    base::all(
      vec_required_columns %in%
        base::colnames(data_errors_after)
    ),
    msg = "Targets error metadata is incomplete."
  )

  assertthat::assert_that(
    base::is.null(vec_errored_target_names) ||
      (
        base::is.character(vec_errored_target_names) &&
          base::all(!base::is.na(vec_errored_target_names))
      ),
    msg = paste(
      "vec_errored_target_names must be NULL or a character vector",
      "without missing values."
    )
  )

  data_errors_recorded <-
    data_errors_after |>
    dplyr::filter(
      !base::is.na(.data[["error"]]),
      base::nzchar(.data[["error"]])
    ) |>
    dplyr::mutate(
      index_error = dplyr::row_number()
    )

  data_errors_changed <-
    data_errors_recorded |>
    dplyr::anti_join(
      data_errors_before |>
        dplyr::filter(
          !base::is.na(.data[["error"]]),
          base::nzchar(.data[["error"]])
      ),
      by = dplyr::join_by(name, error, time)
    )

  data_errors_repeated <-
    data_errors_recorded |>
    dplyr::filter(
      .data[["name"]] %in% vec_errored_target_names
    )

  res <-
    dplyr::bind_rows(
      data_errors_changed,
      data_errors_repeated
    ) |>
    dplyr::filter(
      !base::duplicated(.data[["index_error"]])
    ) |>
    dplyr::mutate(
      flag_dependency_error = base::startsWith(
        base::tolower(.data[["error"]]),
        "could not load dependency"
      )
    ) |>
    dplyr::arrange(
      .data[["flag_dependency_error"]],
      .data[["index_error"]]
    ) |>
    dplyr::select(
      -dplyr::all_of(
        base::c("flag_dependency_error", "index_error")
      )
    )

  base::return(res)
}
