#' @title Compute the Relative Loss of the Common Strengths
#' @description
#' Expresses the first-round loss of every common strength relative to the
#' unit's own losses, so that units can be averaged.
#' @param data_tuning_summary
#' Tuning summaries of one or more units, with `source_id`.
#' @param common_lambda_max
#' Largest strength that is tried on all three parts together.
#' @return
#' First-round rows of the common strengths of all units in which every
#' common strength is complete, with the added column `loss_relative`: the
#' logarithm of the loss divided by the geometric mean loss of the unit.
#' @details
#' Later rounds are left out because units compare different settings there.
#' Units with an incomplete common strength are dropped, because their
#' geometric mean would refer to other settings.
#' @seealso [build_sjsdm_ladder_tier_artifacts()]
#' @export
compute_sjsdm_relative_ladder_loss <- function(
  data_tuning_summary,
  common_lambda_max
) {
  vec_required_columns <-
    base::c(
      "source_id",
      "repeat_id",
      "candidate_id",
      "lambda_cov",
      "lambda_coef",
      "lambda_spatial",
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

  data_common <-
    data_tuning_summary |>
    dplyr::filter(
      .by = "source_id",
      .data[["repeat_id"]] == base::min(.data[["repeat_id"]])
    ) |>
    select_sjsdm_ladder_common_candidates(
      common_lambda_max = common_lambda_max
    )

  n_common <-
    dplyr::n_distinct(data_common[["candidate_id"]])

  res <-
    data_common |>
    dplyr::filter(
      .by = "source_id",
      dplyr::n() == .env[["n_common"]],
      base::all(.data[["summary_status"]] == "ok")
    ) |>
    dplyr::mutate(
      .by = "source_id",
      loss_relative =
        base::log(.data[["negative_log_likelihood_per_response"]]) -
          base::mean(
            base::log(.data[["negative_log_likelihood_per_response"]])
          )
    )

  return(res)
}
