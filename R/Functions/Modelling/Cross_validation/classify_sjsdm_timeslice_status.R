#' @title Classify the Status of Each Temporal Slice
#' @description
#' Classifies every time slice of one temporal store as fitted (`ok`), an
#' expected infeasible slice, a slice without a model, an unexpected error, a
#' slice that was not built, or a slice outside the modelled window, from the
#' store's target metadata.
#' @param data_target_errors
#' Data frame with `name` and `error` columns, such as `targets::tar_meta()`
#' output. Rows without an error count as built targets. May be `NULL`.
#' @param vec_slice_ids
#' Slice identifiers to report, for example `timeslice_0`.
#' @param vec_window_slice_ids
#' Slice identifiers inside the modelled-slice window. Slices in
#' `vec_slice_ids` but not here are labelled `outside_window`. Defaults to
#' `vec_slice_ids`.
#' @param vec_excluded_slice_ids
#' Slice identifiers excluded from modelling in the profile
#' (`temporal_slices.excluded_ages`). They are labelled
#' `expected_infeasible` with reason `excluded_in_configuration`.
#' @param terminal_target_prefix
#' Optional prefix of the last target of each slice, for example
#' `"list_jsdm_variance_partition_"`. When given, a slice without errors is
#' `ok` only if `<prefix><slice_id>` was built without error; otherwise it is
#' `not_built` (reason `terminal_target_missing`). `NULL` (default) skips the
#' check.
#' @param vec_current_target_names
#' Optional character vector of the target names in the current pipeline,
#' for example from [targets::tar_manifest()]. When given, metadata rows of
#' other targets (retired targets left in the store) are ignored. `NULL`
#' (default) keeps every row.
#' @param data_slice_coverage
#' Optional data frame with one row per slice and columns `slice_id`,
#' `model_source` (`"main"`, `"low_coverage"`, or `"none"`), and
#' `selection_status_low_coverage`, as built by
#' [summarise_temporal_slice_coverage()]. `NULL` (default) classifies every
#' slice as a main-route slice.
#' @param terminal_target_prefix_low_coverage
#' Optional prefix of the last low-coverage target of each slice, for
#' example `"list_low_coverage_jsdm_variance_partition_"`. Used like
#' `terminal_target_prefix` for slices whose `model_source` is
#' `"low_coverage"`.
#' @return
#' A tibble with columns `slice_id`, `age`, `status`, `reason_code`,
#' `root_target`, `root_error`, and `model_source`, one row per slice.
#' `status` is one of `ok`, `expected_infeasible`, `no_model`,
#' `unexpected_error`, `not_built`, or `outside_window`. When
#' targets shared by all slices errored, one extra row with `slice_id = NA`
#' reports their classification. `model_source` is copied from
#' `data_slice_coverage` and is `NA` when no coverage is given.
#' @details
#' The errors of each slice are the errored targets whose names end in
#' `_<slice_id>`, or in `_<slice_id>_<hash>` for a dynamic branch; they are
#' classified with
#' [classify_sjsdm_unit_pipeline_error()], whose temporal cascade rules accept
#' downstream failures only when the same slice has an expected root.
#'
#' With `data_slice_coverage`, the low-coverage targets (names containing
#' `low_coverage`) of a low-coverage slice are judged separately from its
#' main-route targets:
#' \itemize{
#'   \item A `"low_coverage"` slice is `ok` when its low-coverage targets
#'     have no error and its low-coverage terminal target was built; errors
#'     of its main fitting chain (targets named `data_cross_validation_*`,
#'     `list_cross_validation_*`, `data_sjsdm_*`, `list_sjsdm_*`,
#'     `mod_jsdm*`, or `list_jsdm_*`) are then expected and reported with
#'     reason `covered_by_low_coverage_model`. Errors of its other targets,
#'     such as the data preparation or the network metrics, are classified
#'     as for any slice.
#'   \item A `"none"` slice without errors is `no_model`, with its
#'     low-coverage selection status as the reason. When that status is
#'     `regularization_unavailable`, the slice should have had a model and
#'     is `not_built` with reason `low_coverage_regularization_unavailable`.
#'   \item When no slice has a main-route model, the main-route percentage
#'     table `data_anova_components_by_age_percentage` cannot be built; its
#'     error is reported in the shared row as `no_model` with reason
#'     `no_main_route_models`.
#' }
#' @seealso [classify_sjsdm_unit_pipeline_error()],
#'   [load_temporal_slice_ages()], [summarise_temporal_slice_coverage()]
#' @examples
#' classify_sjsdm_timeslice_status(
#'   data_target_errors = tibble::tibble(
#'     name = "data_sample_ids_checked_timeslice_0",
#'     error = stringr::str_c(
#'       "Too few samples in this time slice to proceed. ",
#'       "Found 1 sample(s) but at least 10 are required."
#'     )
#'   ),
#'   vec_slice_ids = base::c("timeslice_0", "timeslice_500")
#' )
#' @export
classify_sjsdm_timeslice_status <- function(
    data_target_errors,
    vec_slice_ids,
    vec_window_slice_ids = vec_slice_ids,
    vec_excluded_slice_ids = base::character(),
    terminal_target_prefix = NULL,
    vec_current_target_names = NULL,
    data_slice_coverage = NULL,
    terminal_target_prefix_low_coverage = NULL) {
  assertthat::assert_that(
    base::is.null(data_target_errors) ||
      (
        base::is.data.frame(data_target_errors) &&
          base::all(
            base::c("name", "error") %in% base::names(data_target_errors)
          )
      ),
    msg = "`data_target_errors` must be NULL or have name and error columns."
  )
  assertthat::assert_that(
    base::is.character(vec_slice_ids),
    base::length(vec_slice_ids) > 0L,
    base::all(!base::is.na(vec_slice_ids)),
    base::is.character(vec_window_slice_ids),
    base::is.character(vec_excluded_slice_ids),
    msg = "Slice identifiers must be non-missing character vectors."
  )
  assertthat::assert_that(
    base::is.null(terminal_target_prefix) ||
      assertthat::is.string(terminal_target_prefix),
    msg = "`terminal_target_prefix` must be NULL or one string."
  )
  assertthat::assert_that(
    base::is.null(vec_current_target_names) ||
      base::is.character(vec_current_target_names),
    msg = "`vec_current_target_names` must be NULL or a character vector."
  )
  assertthat::assert_that(
    base::is.null(data_slice_coverage) ||
      (
        base::is.data.frame(data_slice_coverage) &&
          base::all(
            base::c(
              "slice_id",
              "model_source",
              "selection_status_low_coverage"
            ) %in% base::names(data_slice_coverage)
          )
      ),
    msg = stringr::str_c(
      "`data_slice_coverage` must be NULL or have slice_id, model_source,",
      " and selection_status_low_coverage columns."
    )
  )
  assertthat::assert_that(
    base::is.null(terminal_target_prefix_low_coverage) ||
      assertthat::is.string(terminal_target_prefix_low_coverage),
    msg = "`terminal_target_prefix_low_coverage` must be NULL or one string."
  )

  # Retired targets keep their metadata rows in the store until pruned;
  #   their old errors must not be read as errors of the current pipeline.
  data_target_errors_current <-
    if (
      base::is.null(data_target_errors) ||
        base::is.null(vec_current_target_names)
    ) {
      data_target_errors
    } else {
      data_target_errors |>
        dplyr::filter(.data[["name"]] %in% vec_current_target_names)
    }

  vec_built_targets <-
    if (
      base::is.null(data_target_errors_current)
    ) {
      base::character()
    } else {
      data_target_errors_current[["name"]][
        base::is.na(data_target_errors_current[["error"]]) |
          !base::nzchar(data_target_errors_current[["error"]])
      ]
    }

  data_errors <-
    if (
      base::is.null(data_target_errors_current)
    ) {
      tibble::tibble(name = base::character(), error = base::character())
    } else {
      data_target_errors_current |>
        dplyr::select("name", "error") |>
        dplyr::filter(
          !base::is.na(.data[["error"]]),
          base::nzchar(.data[["error"]])
        )
    }

  data_coverage_lookup <-
    if (
      base::is.null(data_slice_coverage)
    ) {
      tibble::tibble(
        slice_id = base::character(),
        model_source = base::character(),
        selection_status_low_coverage = base::character()
      )
    } else {
      data_slice_coverage |>
        dplyr::select(
          "slice_id",
          "model_source",
          "selection_status_low_coverage"
        )
    }

  pattern_main_fit_targets <-
    stringr::str_c(
      "^(data_cross_validation_|list_cross_validation_|data_sjsdm_|",
      "list_sjsdm_|mod_jsdm|list_jsdm_)"
    )

  data_slices <-
    base::unique(vec_slice_ids) |>
    purrr::map(
      .f = ~ {
        slice_id <- .x

        model_source <-
          data_coverage_lookup[["model_source"]][
            data_coverage_lookup[["slice_id"]] == slice_id
          ] |>
          dplyr::first(default = NA_character_)

        selection_status_low_coverage <-
          data_coverage_lookup[["selection_status_low_coverage"]][
            data_coverage_lookup[["slice_id"]] == slice_id
          ] |>
          dplyr::first(default = NA_character_)

        # A branch name carries a hash after the slice id.
        data_slice_errors <-
          data_errors |>
          dplyr::filter(
            stringr::str_detect(
              string = .data[["name"]],
              pattern = stringr::str_c("_", slice_id, "(?:_[0-9a-f]{8,})?$")
            )
          )

        data_slice_errors_low_coverage <-
          data_slice_errors |>
          dplyr::filter(
            stringr::str_detect(.data[["name"]], "low_coverage")
          )

        data_slice_errors_main <-
          data_slice_errors |>
          dplyr::filter(
            !stringr::str_detect(.data[["name"]], "low_coverage")
          )

        # Only the main fitting chain is replaced by the low-coverage model;
        #   the data and network targets are still used for the slice.
        data_slice_errors_main_fit <-
          data_slice_errors_main |>
          dplyr::filter(
            stringr::str_detect(.data[["name"]], pattern_main_fit_targets)
          )

        data_slice_errors_main_other <-
          data_slice_errors_main |>
          dplyr::filter(
            !stringr::str_detect(.data[["name"]], pattern_main_fit_targets)
          )

        target_terminal <-
          stringr::str_c(terminal_target_prefix, slice_id)

        target_terminal_low_coverage <-
          stringr::str_c(terminal_target_prefix_low_coverage, slice_id)

        flag_low_coverage <-
          base::isTRUE(model_source == "low_coverage")

        flag_no_model <-
          base::isTRUE(model_source == "none")

        # Each branch yields status, reason, root target, and root error.
        list_status <-
          if (
            !slice_id %in% vec_window_slice_ids
          ) {
            base::list(
              status = "outside_window",
              reason_code = "outside_modelled_window",
              root_target = NA_character_,
              root_error = NA_character_
            )
          } else if (
            slice_id %in% vec_excluded_slice_ids
          ) {
            base::list(
              status = "expected_infeasible",
              reason_code = "excluded_in_configuration",
              root_target = NA_character_,
              root_error = NA_character_
            )
          } else if (
            flag_low_coverage &&
              base::nrow(data_slice_errors_low_coverage) > 0L
          ) {
            classify_sjsdm_unit_pipeline_error(
              data_target_errors = data_slice_errors_low_coverage
            )
          } else if (
            flag_low_coverage &&
              !base::is.null(terminal_target_prefix_low_coverage) &&
              !target_terminal_low_coverage %in% vec_built_targets
          ) {
            base::list(
              status = "not_built",
              reason_code = "terminal_target_missing",
              root_target = target_terminal_low_coverage,
              root_error = NA_character_
            )
          } else if (
            flag_low_coverage &&
              base::nrow(data_slice_errors_main_other) > 0L
          ) {
            classify_sjsdm_unit_pipeline_error(
              data_target_errors = data_slice_errors_main_other
            )
          } else if (
            flag_low_coverage &&
              base::nrow(data_slice_errors_main_fit) > 0L
          ) {
            list_main_classification <-
              classify_sjsdm_unit_pipeline_error(
                data_target_errors = data_slice_errors_main_fit
              )
            base::list(
              status = "ok",
              reason_code = "covered_by_low_coverage_model",
              root_target = list_main_classification[["root_target"]],
              root_error = list_main_classification[["root_error"]]
            )
          } else if (
            flag_low_coverage
          ) {
            base::list(
              status = "ok",
              reason_code = NA_character_,
              root_target = NA_character_,
              root_error = NA_character_
            )
          } else if (
            base::nrow(data_slice_errors) > 0L
          ) {
            classify_sjsdm_unit_pipeline_error(
              data_target_errors = data_slice_errors
            )
          } else if (
            flag_no_model &&
              base::isTRUE(
                selection_status_low_coverage == "regularization_unavailable"
              )
          ) {
            base::list(
              status = "not_built",
              reason_code = "low_coverage_regularization_unavailable",
              root_target = NA_character_,
              root_error = NA_character_
            )
          } else if (
            flag_no_model
          ) {
            base::list(
              status = "no_model",
              reason_code = selection_status_low_coverage,
              root_target = NA_character_,
              root_error = NA_character_
            )
          } else if (
            !base::is.null(terminal_target_prefix) &&
              !target_terminal %in% vec_built_targets
          ) {
            base::list(
              status = "not_built",
              reason_code = "terminal_target_missing",
              root_target = target_terminal,
              root_error = NA_character_
            )
          } else {
            base::list(
              status = "ok",
              reason_code = NA_character_,
              root_target = NA_character_,
              root_error = NA_character_
            )
          }

        tibble::tibble(
          slice_id = slice_id,
          status = base::as.character(list_status[["status"]]),
          reason_code = base::as.character(list_status[["reason_code"]]),
          root_target = base::as.character(list_status[["root_target"]]),
          root_error = base::as.character(list_status[["root_error"]]),
          model_source = model_source
        )
      }
    ) |>
    purrr::list_rbind()

  data_shared_errors <-
    data_errors |>
    dplyr::filter(
      !stringr::str_detect(
        string = .data[["name"]],
        pattern = "_timeslice_[0-9]+(?:_[0-9a-f]{8,})?$"
      )
    )

  # Without any main-route model the main-route percentage table has no
  #   rows to summarise; its error is then an expected outcome.
  vec_main_summary_targets <-
    "data_anova_components_by_age_percentage"

  flag_no_main_models <-
    !base::is.null(data_slice_coverage) &&
    !base::any(
      data_coverage_lookup[["model_source"]] %in% "main"
    )

  data_shared_errors_main_summary <-
    data_shared_errors |>
    dplyr::filter(
      flag_no_main_models,
      .data[["name"]] %in% vec_main_summary_targets
    )

  data_shared_errors_remaining <-
    data_shared_errors |>
    dplyr::filter(
      !.data[["name"]] %in% data_shared_errors_main_summary[["name"]]
    )

  data_shared <-
    if (
      base::nrow(data_shared_errors_remaining) == 0L &&
        base::nrow(data_shared_errors_main_summary) > 0L
    ) {
      tibble::tibble(
        slice_id = NA_character_,
        status = "no_model",
        reason_code = "no_main_route_models",
        root_target = data_shared_errors_main_summary[["name"]][[1L]],
        root_error = data_shared_errors_main_summary[["error"]][[1L]],
        model_source = NA_character_
      )
    } else if (
      base::nrow(data_shared_errors_remaining) > 0L
    ) {
      list_classification_shared <-
        classify_sjsdm_unit_pipeline_error(
          data_target_errors = data_shared_errors_remaining
        )
      tibble::tibble(
        slice_id = NA_character_,
        status = list_classification_shared[["status"]],
        reason_code = base::as.character(
          list_classification_shared[["reason_code"]]
        ),
        root_target = base::as.character(
          list_classification_shared[["root_target"]]
        ),
        root_error = base::as.character(
          list_classification_shared[["root_error"]]
        ),
        model_source = NA_character_
      )
    } else {
      NULL
    }

  res <-
    dplyr::bind_rows(data_slices, data_shared) |>
    dplyr::mutate(
      age = stringr::str_extract(.data[["slice_id"]], "[0-9]+$") |>
        base::as.numeric(),
      .after = "slice_id"
    )

  return(res)
}
