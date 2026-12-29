#' @title Resolve How Far the Ladder Search of One Unit Has Come
#' @description
#' Derives from the losses scored so far which settings each round of the
#' ladder search compares, and which setting wins. The rules are applied in
#' one place, so that the work items of a round and the final choice cannot
#' disagree.
#' @param data_candidates
#' Table of settings from [build_sjsdm_ladder_candidates()].
#' @param data_tuning_summary
#' Losses scored so far, from [summarise_sjsdm_tuning_candidates()], or
#' `NULL` before the first round.
#' @param vec_repeat_ids
#' Identifiers of the available divisions into folds.
#' @param common_lambda_max
#' Largest strength that is tried on all three parts together.
#' @param n_finalists
#' Number of settings that enter the third round. Default 2.
#' @return
#' Named list with `vec_round_repeat_ids` (the division used by rounds one
#' to three) and the identifiers `vec_common`, `candidate_id_common`,
#' `vec_neighbours`, `vec_finalists` and `candidate_id_selected`. Parts that
#' cannot be resolved yet are empty character vectors.
#' @details
#' - Round 1 compares the common strengths on the first division.
#' - Round 2 compares the best of them and its neighbours on the second.
#' - Round 3 compares the best `n_finalists` on the third. The setting with
#'   the lowest mean loss over rounds 2 and 3 is selected.
#'
#' With fewer than three divisions the later rounds use the last one. With
#' one division the best setting of round 2 is therefore selected. A round
#' is resolved only when all its settings were run; settings with a failed
#' fit are not selectable. If every setting of a round failed, nothing is
#' selected.
#' @seealso [build_sjsdm_ladder_work_items()],
#'   [select_sjsdm_ladder_regularization()]
#' @export
resolve_sjsdm_ladder_state <- function(
  data_candidates,
  data_tuning_summary,
  vec_repeat_ids,
  common_lambda_max,
  n_finalists = 2L
) {
  assertthat::assert_that(
    base::is.numeric(vec_repeat_ids) &&
      base::length(vec_repeat_ids) > 0L &&
      !base::any(base::duplicated(vec_repeat_ids)),
    msg = "`vec_repeat_ids` must hold unique identifiers."
  )

  assertthat::assert_that(
    assertthat::is.count(n_finalists),
    msg = "`n_finalists` must be one positive integer."
  )

  vec_repeats_sorted <-
    base::sort(base::as.integer(vec_repeat_ids))

  vec_round_repeat_ids <-
    vec_repeats_sorted[
      base::pmin(1:3, base::length(vec_repeats_sorted))
    ]

  vec_common <-
    data_candidates |>
    select_sjsdm_ladder_common_candidates(
      common_lambda_max = common_lambda_max
    ) |>
    dplyr::pull("candidate_id")

  res <-
    base::list(
      vec_round_repeat_ids = vec_round_repeat_ids,
      vec_common = vec_common,
      candidate_id_common = base::character(0),
      vec_neighbours = base::character(0),
      vec_finalists = base::character(0),
      candidate_id_selected = base::character(0)
    )

  if (
    base::is.null(data_tuning_summary) ||
      base::nrow(data_tuning_summary) == 0L
  ) {
    return(res)
  }

  vec_scored_round_1 <-
    data_tuning_summary |>
    dplyr::filter(
      .data[["repeat_id"]] == .env[["vec_round_repeat_ids"]][[1L]]
    ) |>
    dplyr::pull("candidate_id")

  data_ranking_common <-
    select_sjsdm_ladder_candidates(
      data_tuning_summary = data_tuning_summary,
      vec_candidate_ids = vec_common,
      vec_repeat_ids = vec_round_repeat_ids[[1L]]
    )

  if (
    !base::all(vec_common %in% vec_scored_round_1) ||
      base::nrow(data_ranking_common) == 0L
  ) {
    return(res)
  }

  res[["candidate_id_common"]] <-
    data_ranking_common[["candidate_id"]][[1L]]

  res[["vec_neighbours"]] <-
    data_candidates |>
    build_sjsdm_ladder_neighbours(
      candidate_id = res[["candidate_id_common"]]
    ) |>
    dplyr::pull("candidate_id")

  vec_scored_round_2 <-
    data_tuning_summary |>
    dplyr::filter(
      .data[["repeat_id"]] == .env[["vec_round_repeat_ids"]][[2L]]
    ) |>
    dplyr::pull("candidate_id")

  data_ranking_neighbours <-
    select_sjsdm_ladder_candidates(
      data_tuning_summary = data_tuning_summary,
      vec_candidate_ids = res[["vec_neighbours"]],
      vec_repeat_ids = vec_round_repeat_ids[[2L]]
    )

  if (
    !base::all(res[["vec_neighbours"]] %in% vec_scored_round_2) ||
      base::nrow(data_ranking_neighbours) == 0L
  ) {
    return(res)
  }

  res[["vec_finalists"]] <-
    data_ranking_neighbours |>
    dplyr::slice_head(n = n_finalists) |>
    dplyr::pull("candidate_id")

  vec_scored_round_3 <-
    data_tuning_summary |>
    dplyr::filter(
      .data[["repeat_id"]] == .env[["vec_round_repeat_ids"]][[3L]]
    ) |>
    dplyr::pull("candidate_id")

  data_ranking_finalists <-
    select_sjsdm_ladder_candidates(
      data_tuning_summary = data_tuning_summary,
      vec_candidate_ids = res[["vec_finalists"]],
      vec_repeat_ids = vec_round_repeat_ids[2:3]
    )

  if (
    !base::all(res[["vec_finalists"]] %in% vec_scored_round_3) ||
      base::nrow(data_ranking_finalists) == 0L
  ) {
    return(res)
  }

  res[["candidate_id_selected"]] <-
    data_ranking_finalists[["candidate_id"]][[1L]]

  return(res)
}
