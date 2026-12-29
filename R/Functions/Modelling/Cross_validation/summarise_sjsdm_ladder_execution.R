#' @title Summarise the Fits of the Ladder Search of One Unit
#' @description
#' Records how many fits the ladder search ran and how many a full
#' comparison of all reachable settings would have needed.
#' @param data_tuning
#' Fold metrics of all rounds.
#' @param data_schedule
#' Schedule from [build_sjsdm_ladder_schedule()].
#' @param data_work_items
#' Work items of all rounds.
#' @param n_candidates
#' Number of settings in the table of the search.
#' @return
#' One-row tibble with the columns of [summarise_sjsdm_tuning_execution()].
#' @details
#' Stops when the executed fits differ from the listed work items.
#' `n_fits_exhaustive` and `n_fits_historical` count every setting on every
#' fold; the second adds the refits of the selected setting that the
#' prediction cache saves.
#' @seealso [build_sjsdm_ladder_schedule()]
#' @export
summarise_sjsdm_ladder_execution <- function(
  data_tuning,
  data_schedule,
  data_work_items,
  n_candidates
) {
  vec_key_columns <-
    base::c("repeat_id", "fold_id", "candidate_id")

  assertthat::assert_that(
    base::is.data.frame(data_tuning) &&
      base::all(
        base::c(vec_key_columns, "fit_status") %in%
          base::colnames(data_tuning)
      ),
    base::is.data.frame(data_work_items) &&
      base::all(vec_key_columns %in% base::colnames(data_work_items)),
    base::is.data.frame(data_schedule) &&
      base::nrow(data_schedule) > 0L,
    assertthat::is.count(n_candidates),
    msg = "The execution inputs of the ladder search are incomplete."
  )

  data_unmatched <-
    dplyr::bind_rows(
      dplyr::anti_join(
        x = dplyr::select(data_work_items, dplyr::all_of(vec_key_columns)),
        y = data_tuning,
        by = dplyr::join_by("repeat_id", "fold_id", "candidate_id")
      ),
      dplyr::anti_join(
        x = dplyr::select(data_tuning, dplyr::all_of(vec_key_columns)),
        y = data_work_items,
        by = dplyr::join_by("repeat_id", "fold_id", "candidate_id")
      )
    )

  if (
    base::nrow(data_unmatched) > 0L ||
      base::nrow(data_tuning) != base::nrow(data_work_items)
  ) {
    cli::cli_abort("Executed fits do not match the listed work items.")
  }

  n_fold_partitions <-
    data_tuning |>
    dplyr::distinct(.data[["repeat_id"]], .data[["fold_id"]]) |>
    base::nrow()

  n_fits_executed <-
    base::nrow(data_tuning)

  n_fits_exhaustive <-
    base::as.integer(n_fold_partitions * n_candidates)

  n_fits_historical <-
    base::as.integer(n_fits_exhaustive + n_fold_partitions)

  res <-
    tibble::tibble(
      tuning_strategy = data_schedule[["tuning_strategy"]][[1L]],
      tuning_strategy_version = data_schedule[["strategy_version"]][[1L]],
      evaluation_prediction_source = "tuning_prediction_cache",
      work_item_identity_version = "sjsdm_cv_work_item_v1",
      restart_boundary = "repeat_fold_candidate",
      n_rounds = dplyr::n_distinct(data_schedule[["round_id"]]),
      n_work_items_materialized = base::nrow(data_work_items),
      n_fold_preparations = n_fold_partitions,
      n_fits_executed = n_fits_executed,
      n_successful_fits = base::sum(data_tuning[["fit_status"]] == "ok"),
      n_selected_refits_reused = n_fold_partitions,
      n_fits_exhaustive = n_fits_exhaustive,
      n_fits_historical = n_fits_historical,
      fit_reduction_fraction = dplyr::if_else(
        n_fits_historical > 0L,
        (n_fits_historical - n_fits_executed) / n_fits_historical,
        NA_real_
      )
    )

  return(res)
}
