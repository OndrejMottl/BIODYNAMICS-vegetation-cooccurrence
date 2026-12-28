#' @title Build the Fits of One Round of the Ladder Search
#' @description
#' Lists the fits (setting by fold) that one round of the ladder search
#' still needs, given the losses of the earlier rounds.
#' @param data_assignments
#' Assignment of locations to folds, one row per division and location.
#' @param data_candidates
#' Table of settings from [build_sjsdm_ladder_candidates()].
#' @param data_tuning_summary
#' Losses of the earlier rounds from [summarise_sjsdm_tuning_candidates()],
#' or `NULL` for the first round.
#' @param round_id
#' Integer from 1 to 4. Rounds 1 to 3 compare settings; round 4 scores the
#' selected setting on every division where it is missing, because the
#' reported predictions need all divisions.
#' @param common_lambda_max,n_finalists
#' Rules of the search, see [resolve_sjsdm_ladder_state()].
#' @param seed
#' Base seed of the fits.
#' @return
#' Work items with the columns of [build_sjsdm_tuning_work_items()]. Zero
#' rows when the unit has no folds, when the round has nothing to add, or
#' when an earlier round left no usable setting.
#' @seealso [resolve_sjsdm_ladder_state()],
#'   [build_sjsdm_tuning_work_items()]
#' @export
build_sjsdm_ladder_work_items <- function(
  data_assignments,
  data_candidates,
  data_tuning_summary,
  round_id,
  common_lambda_max,
  n_finalists = 2L,
  seed = 900723L
) {
  assertthat::assert_that(
    base::is.data.frame(data_assignments),
    msg = "`data_assignments` must be a data frame."
  )

  assertthat::assert_that(
    assertthat::is.count(round_id) && round_id <= 4L,
    msg = "`round_id` must be an integer from 1 to 4."
  )

  data_work_items_empty <-
    build_sjsdm_tuning_work_items(
      data_assignments = dplyr::slice(data_assignments, 0L),
      data_candidates = data_candidates,
      seed = seed
    )

  if (
    base::nrow(data_assignments) == 0L
  ) {
    return(data_work_items_empty)
  }

  vec_repeat_ids <-
    base::unique(data_assignments[["repeat_id"]])

  list_state <-
    resolve_sjsdm_ladder_state(
      data_candidates = data_candidates,
      data_tuning_summary = data_tuning_summary,
      vec_repeat_ids = vec_repeat_ids,
      common_lambda_max = common_lambda_max,
      n_finalists = n_finalists
    )

  vec_candidate_ids <-
    base::switch(
      round_id,
      list_state[["vec_common"]],
      list_state[["vec_neighbours"]],
      list_state[["vec_finalists"]],
      list_state[["candidate_id_selected"]]
    )

  vec_round_repeats <-
    if (
      round_id == 4L
    ) {
      vec_repeat_ids
    } else {
      list_state[["vec_round_repeat_ids"]][[round_id]]
    }

  if (
    base::length(vec_candidate_ids) == 0L
  ) {
    return(data_work_items_empty)
  }

  data_work_items <-
    build_sjsdm_tuning_work_items(
      data_assignments = data_assignments |>
        dplyr::filter(
          .data[["repeat_id"]] %in% .env[["vec_round_repeats"]]
        ),
      data_candidates = data_candidates |>
        dplyr::filter(
          .data[["candidate_id"]] %in% .env[["vec_candidate_ids"]]
        ),
      seed = seed
    )

  if (
    base::is.null(data_tuning_summary) ||
      base::nrow(data_tuning_summary) == 0L
  ) {
    return(data_work_items)
  }

  # A setting is never fitted twice on the same division
  res <-
    data_work_items |>
    dplyr::anti_join(
      y = data_tuning_summary,
      by = dplyr::join_by("repeat_id", "candidate_id")
    )

  return(res)
}
