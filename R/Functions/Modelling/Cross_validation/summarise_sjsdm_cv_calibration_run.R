#' @title Summarise One sjSDM CV Calibration Run
#' @description
#' Builds the run summary of a stage 02 calibration run: one row per
#' representative with its wall time, its new accepted budget, and the
#' budget of the evidence it replaced.
#' @param data_representatives
#' Representatives of the run, with `analysis_id`, `resolution_id`,
#' `profile_id`, `scale_id` and `component_id`.
#' @param data_component_status
#' Component status rows of the stage run, with `component_id`,
#' `component_status`, `started_at` and `finished_at` (UTC, formatted as
#' `YYYY-MM-DD HH:MM:SS UTC`). Representatives without a row were not run.
#' @param data_archive
#' Evidence check of the run, as returned by
#' [save_sjsdm_cv_calibration_evidence_archive()].
#' @param data_new_budgets
#' Accepted budgets saved after the run, with `profile_id`, `scale_id`,
#' `resolution_id`, `budget_order`, `n_iter_initial`, `n_iter_max` and
#' `n_sampling`. Representatives without an accepted budget have no row.
#' @return
#' A tibble with one row per representative and the columns `group_id`,
#' `profile_id`, `scale_id`, `resolution_id`, `component_status`
#' (`not_run` when absent), `wall_time_hours`, `previous_evidence_status`,
#' `path_archive`, `budget_order`, `n_iter_initial`, `n_iter_max`,
#' `n_sampling`, `previous_budget_order`, `previous_n_iter_initial`,
#' `previous_n_iter_max`, `previous_n_sampling` and `budget_order_change`
#' (new minus previous order; `NA` when either is missing).
#' @details
#' A positive `budget_order_change` means the representative climbed the
#' ladder further than the evidence it replaced. Missing budgets stay `NA`.
#' @seealso [save_sjsdm_cv_calibration_evidence_archive()]
#' @examples
#' \dontrun{
#' summarise_sjsdm_cv_calibration_run(
#'   data_representatives = data_representatives,
#'   data_component_status = data_component_status,
#'   data_archive = data_archive,
#'   data_new_budgets = data_new_budgets
#' )
#' }
#' @export
summarise_sjsdm_cv_calibration_run <- function(
    data_representatives,
    data_component_status,
    data_archive,
    data_new_budgets) {
  vec_unit_keys <-
    base::c("profile_id", "scale_id", "resolution_id")
  vec_budget_columns <-
    base::c("budget_order", "n_iter_initial", "n_iter_max", "n_sampling")
  vec_previous_columns <-
    stringr::str_c("previous_", vec_budget_columns)

  assertthat::assert_that(
    base::is.data.frame(data_representatives),
    base::all(
      base::c(vec_unit_keys, "analysis_id", "component_id") %in%
        base::colnames(data_representatives)
    ),
    msg = stringr::str_c(
      "data_representatives must hold analysis_id, profile_id, scale_id, ",
      "resolution_id and component_id."
    )
  )
  assertthat::assert_that(
    base::is.data.frame(data_component_status),
    base::all(
      base::c(
        "component_id", "component_status", "started_at", "finished_at"
      ) %in% base::colnames(data_component_status)
    ),
    msg = stringr::str_c(
      "data_component_status must hold component_id, component_status, ",
      "started_at and finished_at."
    )
  )
  assertthat::assert_that(
    base::is.data.frame(data_archive),
    base::all(
      base::c(
        vec_unit_keys, "evidence_status", "path_archive", vec_previous_columns
      ) %in% base::colnames(data_archive)
    ),
    msg = "data_archive must be the evidence-archive result."
  )
  assertthat::assert_that(
    base::is.data.frame(data_new_budgets),
    base::all(
      base::c(vec_unit_keys, vec_budget_columns) %in%
        base::colnames(data_new_budgets)
    ),
    msg = stringr::str_c(
      "data_new_budgets must hold profile_id, scale_id, resolution_id, ",
      "budget_order, n_iter_initial, n_iter_max and n_sampling."
    )
  )

  data_wall_time <-
    data_component_status |>
    dplyr::mutate(
      wall_time_hours = base::as.numeric(
        base::difftime(
          time1 = base::as.POSIXct(
            x = .data[["finished_at"]],
            format = "%Y-%m-%d %H:%M:%S",
            tz = "UTC"
          ),
          time2 = base::as.POSIXct(
            x = .data[["started_at"]],
            format = "%Y-%m-%d %H:%M:%S",
            tz = "UTC"
          ),
          units = "hours"
        )
      )
    ) |>
    dplyr::select("component_id", "component_status", "wall_time_hours")

  res <-
    data_representatives |>
    dplyr::mutate(
      group_id = stringr::str_c(
        .data[["analysis_id"]],
        "_",
        .data[["resolution_id"]]
      )
    ) |>
    dplyr::select("group_id", dplyr::all_of(vec_unit_keys), "component_id") |>
    dplyr::left_join(
      data_wall_time,
      by = dplyr::join_by(component_id),
      relationship = "many-to-one"
    ) |>
    dplyr::left_join(
      data_archive |>
        dplyr::select(
          dplyr::all_of(vec_unit_keys),
          previous_evidence_status = "evidence_status",
          "path_archive",
          dplyr::all_of(vec_previous_columns)
        ),
      by = dplyr::join_by(profile_id, scale_id, resolution_id),
      relationship = "one-to-one"
    ) |>
    dplyr::left_join(
      data_new_budgets |>
        dplyr::select(
          dplyr::all_of(vec_unit_keys),
          dplyr::all_of(vec_budget_columns)
        ),
      by = dplyr::join_by(profile_id, scale_id, resolution_id),
      relationship = "one-to-one"
    ) |>
    dplyr::mutate(
      component_status = dplyr::coalesce(
        .data[["component_status"]],
        "not_run"
      ),
      dplyr::across(
        dplyr::all_of(base::c(vec_budget_columns, vec_previous_columns)),
        base::as.integer
      ),
      budget_order_change =
        .data[["budget_order"]] - .data[["previous_budget_order"]]
    ) |>
    dplyr::select(
      "group_id",
      dplyr::all_of(vec_unit_keys),
      "component_status",
      "wall_time_hours",
      "previous_evidence_status",
      "path_archive",
      dplyr::all_of(vec_budget_columns),
      dplyr::all_of(vec_previous_columns),
      "budget_order_change"
    )

  return(res)
}
