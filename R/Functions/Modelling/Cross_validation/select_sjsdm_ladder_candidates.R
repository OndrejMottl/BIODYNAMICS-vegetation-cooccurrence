#' @title Rank Settings by Their Mean Held-Out Loss
#' @description
#' Ranks the given settings of one unit by the mean held-out loss over the
#' given divisions into folds. A setting counts only when all its fits on
#' all these divisions succeeded.
#' @param data_tuning_summary
#' Table from [summarise_sjsdm_tuning_candidates()], one row per division
#' and setting.
#' @param vec_candidate_ids
#' Identifiers of the settings to compare.
#' @param vec_repeat_ids
#' Identifiers of the divisions to average over.
#' @return
#' Tibble with `candidate_id`, `loss_mean` and `n_repeats`, best setting
#' first. Zero rows when no setting is complete.
#' @details
#' The loss is the joint negative log-likelihood per observation. Exact ties
#' are resolved by the order of `vec_candidate_ids`, so that callers can
#' prefer weaker penalties.
#' @seealso [resolve_sjsdm_ladder_state()]
#' @export
select_sjsdm_ladder_candidates <- function(
  data_tuning_summary,
  vec_candidate_ids,
  vec_repeat_ids
) {
  vec_required_columns <-
    base::c(
      "repeat_id",
      "candidate_id",
      "summary_status",
      "negative_log_likelihood_per_response"
    )

  assertthat::assert_that(
    base::is.data.frame(data_tuning_summary) &&
      base::all(
        vec_required_columns %in% base::colnames(data_tuning_summary)
      ),
    msg = "`data_tuning_summary` is incomplete."
  )

  assertthat::assert_that(
    base::is.character(vec_candidate_ids) &&
      !base::any(base::duplicated(vec_candidate_ids)),
    base::is.numeric(vec_repeat_ids) &&
      base::length(vec_repeat_ids) > 0L,
    msg = "Settings and divisions must be unique, non-empty identifiers."
  )

  vec_repeats_unique <-
    base::unique(base::as.integer(vec_repeat_ids))

  res <-
    data_tuning_summary |>
    dplyr::filter(
      .data[["candidate_id"]] %in% .env[["vec_candidate_ids"]],
      .data[["repeat_id"]] %in% .env[["vec_repeats_unique"]],
      .data[["summary_status"]] == "ok",
      base::is.finite(.data[["negative_log_likelihood_per_response"]])
    ) |>
    dplyr::summarise(
      .by = "candidate_id",
      loss_mean = base::mean(
        .data[["negative_log_likelihood_per_response"]]
      ),
      n_repeats = dplyr::n_distinct(.data[["repeat_id"]])
    ) |>
    dplyr::filter(
      .data[["n_repeats"]] == base::length(.env[["vec_repeats_unique"]])
    ) |>
    dplyr::arrange(
      .data[["loss_mean"]],
      base::match(.data[["candidate_id"]], .env[["vec_candidate_ids"]])
    )

  return(res)
}
