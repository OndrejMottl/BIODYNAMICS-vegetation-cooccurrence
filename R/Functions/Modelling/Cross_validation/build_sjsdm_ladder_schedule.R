#' @title Describe the Rounds the Ladder Search of One Unit Ran
#' @description
#' Builds the tuning schedule of one unit from the fits its rounds listed.
#' @param list_work_items
#' List of the work-item tables of rounds 1 to 4, in order, from
#' [build_sjsdm_ladder_work_items()].
#' @param n_finalists
#' Number of settings that enter the third round.
#' @return
#' Tibble with the schedule columns of [build_sjsdm_tuning_schedule()], one
#' row per round and division with fits. A unit without fits gets one row
#' with zero settings.
#' @details
#' The rounds of the ladder search depend on the losses, so the schedule is
#' a record and not a plan. `n_candidates_entering` counts the settings
#' fitted in the round; settings already scored on a division are not
#' fitted again.
#' @seealso [summarise_sjsdm_ladder_execution()]
#' @export
build_sjsdm_ladder_schedule <- function(
  list_work_items,
  n_finalists = 2L
) {
  assertthat::assert_that(
    base::is.list(list_work_items) &&
      base::length(list_work_items) == 4L &&
      base::all(purrr::map_lgl(list_work_items, base::is.data.frame)),
    msg = "`list_work_items` must hold the tables of four rounds."
  )

  assertthat::assert_that(
    assertthat::is.count(n_finalists),
    msg = "`n_finalists` must be one positive integer."
  )

  strategy_version <- "sjsdm_ladder_tuning_v1"

  data_work_items <-
    list_work_items |>
    base::unname() |>
    purrr::list_rbind(names_to = "round_id")

  if (
    base::nrow(data_work_items) == 0L
  ) {
    res_empty <-
      tibble::tibble(
        tuning_strategy = "ladder",
        strategy_version = strategy_version,
        round_id = 1L,
        repeat_id = 1L,
        n_candidates_entering = 0L,
        n_candidates_surviving = 0L
      )

    return(res_empty)
  }

  # Round 1 passes one common strength on, round 2 the finalists
  vec_surviving <-
    base::c(1L, base::as.integer(n_finalists), 1L, 1L)

  res <-
    data_work_items |>
    dplyr::summarise(
      .by = dplyr::all_of(base::c("round_id", "repeat_id")),
      n_candidates_entering = dplyr::n_distinct(.data[["candidate_id"]])
    ) |>
    dplyr::arrange(.data[["round_id"]], .data[["repeat_id"]]) |>
    dplyr::mutate(
      tuning_strategy = "ladder",
      strategy_version = .env[["strategy_version"]],
      round_id = base::as.integer(.data[["round_id"]]),
      repeat_id = base::as.integer(.data[["repeat_id"]]),
      n_candidates_surviving = vec_surviving[.data[["round_id"]]]
    ) |>
    dplyr::select(
      "tuning_strategy",
      "strategy_version",
      "round_id",
      "repeat_id",
      "n_candidates_entering",
      "n_candidates_surviving"
    )

  return(res)
}
