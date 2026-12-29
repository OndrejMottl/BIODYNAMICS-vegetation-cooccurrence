#' @title Select the Penalties of One Unit from the Ladder Search
#' @description
#' Returns the setting selected by the unit's own cross-validation, after
#' checking that it was scored on every division into folds.
#' @param data_candidates
#' Table of settings from [build_sjsdm_ladder_candidates()].
#' @param data_tuning_summary
#' Losses of all rounds from [summarise_sjsdm_tuning_candidates()].
#' @param vec_repeat_ids
#' Identifiers of the available divisions into folds.
#' @param common_lambda_max,n_finalists
#' Rules of the search, see [resolve_sjsdm_ladder_state()].
#' @return
#' One-row tibble with the columns of [select_sjsdm_regularization()]. When
#' a round had no usable setting, the empty selection of
#' [build_sjsdm_empty_unit_regularization_selection()], so that the unit
#' takes the pooled choice.
#' @details
#' Stops when the selected setting lacks a complete score on any division:
#' the reported predictions would otherwise be incomplete, and the pipeline
#' continues after errors in single targets.
#' @seealso [resolve_sjsdm_ladder_state()]
#' @export
select_sjsdm_ladder_regularization <- function(
  data_candidates,
  data_tuning_summary,
  vec_repeat_ids,
  common_lambda_max,
  n_finalists = 2L
) {
  list_state <-
    resolve_sjsdm_ladder_state(
      data_candidates = data_candidates,
      data_tuning_summary = data_tuning_summary,
      vec_repeat_ids = vec_repeat_ids,
      common_lambda_max = common_lambda_max,
      n_finalists = n_finalists
    )

  candidate_id_selected <-
    list_state[["candidate_id_selected"]]

  if (
    base::length(candidate_id_selected) == 0L
  ) {
    return(build_sjsdm_empty_unit_regularization_selection())
  }

  data_all_divisions <-
    select_sjsdm_ladder_candidates(
      data_tuning_summary = data_tuning_summary,
      vec_candidate_ids = candidate_id_selected,
      vec_repeat_ids = vec_repeat_ids
    )

  if (
    base::nrow(data_all_divisions) != 1L
  ) {
    cli::cli_abort(
      c(
        "The selected setting is not scored on every division.",
        "x" = "Setting: {candidate_id_selected}",
        "i" = "Expected divisions: {vec_repeat_ids}"
      )
    )
  }

  vec_compared_repeats <-
    base::unique(list_state[["vec_round_repeat_ids"]][2:3])

  data_ranking <-
    select_sjsdm_ladder_candidates(
      data_tuning_summary = data_tuning_summary,
      vec_candidate_ids = list_state[["vec_finalists"]],
      vec_repeat_ids = vec_compared_repeats
    )

  data_provenance <-
    data_tuning_summary |>
    dplyr::filter(
      .data[["candidate_id"]] == .env[["candidate_id_selected"]]
    ) |>
    dplyr::distinct(
      .data[["candidate_id"]],
      .data[["cv_strategy"]],
      .data[["regularization_source"]]
    )

  assertthat::assert_that(
    base::nrow(data_provenance) == 1L,
    msg = "The selected setting must have one provenance."
  )

  res <-
    data_candidates |>
    dplyr::filter(
      .data[["candidate_id"]] == .env[["candidate_id_selected"]]
    ) |>
    dplyr::mutate(
      selection_metric = "negative_log_likelihood_per_response",
      selection_metric_value = data_ranking[["loss_mean"]][[1L]],
      n_repeats = base::length(vec_compared_repeats),
      candidate_rank = 1L
    ) |>
    dplyr::left_join(
      y = data_provenance,
      by = dplyr::join_by("candidate_id")
    ) |>
    dplyr::select(
      dplyr::all_of(
        base::colnames(build_sjsdm_empty_unit_regularization_selection())
      )
    )

  return(res)
}
