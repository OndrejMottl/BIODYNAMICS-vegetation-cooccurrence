#' @title Evaluate an sjSDM CV Confirmation Switch
#' @description
#' Determines whether a calibration rung can be accepted with the
#' confirmation winner instead of the screening winner: the same runner-up
#' wins both confirmation repeats at this rung and at the largest earlier
#' complete confirmation that contains it, with a stable loss between the two
#' rungs.
#' @param data_confirmation_benchmark
#' Fold-level confirmation rows of the current rung and of earlier stored
#' confirmations, with `budget_order`, `repeat_id`, `fold_id`,
#' `candidate_id`, `converged`, and `normalized_loss`.
#' @param budget_order
#' Integer scalar. Ladder order of the rung being evaluated.
#' @param screening_candidate_id
#' Character scalar. Screening winner that repeat two did not confirm.
#' @param n_folds_expected
#' Positive integer scalar. Number of confirmation folds each candidate and
#' repeat must have.
#' @param relative_loss_tolerance
#' Non-negative relative change of the switch candidate's mean loss allowed
#' between the reference rung and the evaluated rung, in each repeat.
#' @return
#' One-row tibble with `confirmation_switch_candidate_id`,
#' `confirmation_switch_reference_budget_order`,
#' `confirmation_switch_loss_change_repeat_one`,
#' `confirmation_switch_loss_change_repeat_two`,
#' `confirmation_switch_loss_tolerance`, and
#' `confirmation_switch_confirmed`. Fields that cannot be computed are `NA`.
#' @details
#' A rung is complete when every candidate has all expected folds in repeats
#' one and two, all converged with finite losses. The candidate with the
#' lowest mean loss wins a repeat; ties are broken by `candidate_id`. The
#' switch candidate is the winner of both repeats at `budget_order` and must
#' differ from `screening_candidate_id`. The reference rung is the largest
#' earlier `budget_order` with a complete confirmation that contains the
#' switch candidate; the switch candidate must win both repeats there too.
#' The loss change is `abs(loss_current - loss_reference) /
#' max(abs(loss_reference), .Machine$double.eps)` in each repeat, and both
#' changes must be at most `relative_loss_tolerance`.
#' @seealso [evaluate_sjsdm_cv_repeat_confirmation()],
#' [run_sjsdm_cv_calibration_benchmark()]
#' @examples
#' \dontrun{
#' evaluate_sjsdm_cv_confirmation_switch(
#'   data_confirmation_benchmark = data_confirmation_benchmark,
#'   budget_order = 2L,
#'   screening_candidate_id = "candidate_001"
#' )
#' }
#' @export
evaluate_sjsdm_cv_confirmation_switch <- function(
    data_confirmation_benchmark = NULL,
    budget_order = NULL,
    screening_candidate_id = NULL,
    n_folds_expected = 5L,
    relative_loss_tolerance = 0.02) {
  vec_required_columns <-
    base::c(
      "budget_order",
      "repeat_id",
      "fold_id",
      "candidate_id",
      "converged",
      "normalized_loss"
    )

  assertthat::assert_that(
    base::is.data.frame(data_confirmation_benchmark),
    base::all(
      vec_required_columns %in% base::colnames(data_confirmation_benchmark)
    ),
    base::is.numeric(budget_order),
    base::length(budget_order) == 1L,
    !base::is.na(budget_order),
    budget_order == base::round(budget_order),
    base::is.character(screening_candidate_id),
    base::length(screening_candidate_id) == 1L,
    !base::is.na(screening_candidate_id),
    base::nzchar(screening_candidate_id),
    base::is.numeric(n_folds_expected),
    base::length(n_folds_expected) == 1L,
    base::is.finite(n_folds_expected),
    n_folds_expected >= 1L,
    n_folds_expected == base::round(n_folds_expected),
    base::is.numeric(relative_loss_tolerance),
    base::length(relative_loss_tolerance) == 1L,
    base::is.finite(relative_loss_tolerance),
    relative_loss_tolerance >= 0,
    msg = "Confirmation-switch inputs are incomplete."
  )

  budget_order_current <-
    base::as.integer(budget_order)

  # Only the evaluated rung and earlier stored confirmations count, so a
  #   resumed checkpoint is judged with the evidence available at the time.
  data_candidate_summary <-
    data_confirmation_benchmark |>
    dplyr::filter(
      .data[["budget_order"]] <= budget_order_current,
      .data[["repeat_id"]] %in% 1:2
    ) |>
    dplyr::group_by(
      .data[["budget_order"]],
      .data[["repeat_id"]],
      .data[["candidate_id"]]
    ) |>
    dplyr::summarise(
      n_folds = dplyr::n_distinct(.data[["fold_id"]]),
      all_converged = base::all(.data[["converged"]] %in% TRUE),
      all_losses_finite = base::all(
        base::is.finite(.data[["normalized_loss"]])
      ),
      candidate_loss = base::mean(.data[["normalized_loss"]]),
      .groups = "drop"
    ) |>
    dplyr::mutate(
      candidate_complete =
        .data[["n_folds"]] == n_folds_expected &
        .data[["all_converged"]] &
        .data[["all_losses_finite"]]
    )

  # A rung counts only when every candidate is complete in both repeats.
  data_rung_summary <-
    data_candidate_summary |>
    dplyr::group_by(.data[["budget_order"]]) |>
    dplyr::mutate(
      rung_complete =
        base::all(.data[["candidate_complete"]]) &
        dplyr::n_distinct(.data[["repeat_id"]]) == 2L &
        dplyr::n() == 2L * dplyr::n_distinct(.data[["candidate_id"]])
    ) |>
    dplyr::ungroup() |>
    dplyr::filter(.data[["rung_complete"]])

  data_rung_winners <-
    data_rung_summary |>
    dplyr::group_by(
      .data[["budget_order"]],
      .data[["repeat_id"]]
    ) |>
    dplyr::arrange(
      .data[["candidate_loss"]],
      .data[["candidate_id"]],
      .by_group = TRUE
    ) |>
    dplyr::slice_head(n = 1L) |>
    dplyr::ungroup() |>
    dplyr::group_by(.data[["budget_order"]]) |>
    dplyr::summarise(
      flag_same_winner = dplyr::n_distinct(.data[["candidate_id"]]) == 1L,
      winner_candidate_id = dplyr::first(.data[["candidate_id"]]),
      .groups = "drop"
    )

  data_current_winner <-
    data_rung_winners |>
    dplyr::filter(
      .data[["budget_order"]] == budget_order_current,
      .data[["flag_same_winner"]],
      .data[["winner_candidate_id"]] != screening_candidate_id
    )

  switch_candidate_id <-
    if (
      base::nrow(data_current_winner) == 1L
    ) {
      data_current_winner[["winner_candidate_id"]][[1L]]
    } else {
      NA_character_
    }

  vec_reference_orders <-
    data_rung_summary |>
    dplyr::filter(
      .data[["budget_order"]] < budget_order_current,
      .data[["candidate_id"]] %in% switch_candidate_id
    ) |>
    dplyr::pull("budget_order")

  if (
    base::is.na(switch_candidate_id) ||
      base::length(vec_reference_orders) == 0L
  ) {
    res_not_confirmed <-
      tibble::tibble(
        confirmation_switch_candidate_id = switch_candidate_id,
        confirmation_switch_reference_budget_order = NA_integer_,
        confirmation_switch_loss_change_repeat_one = NA_real_,
        confirmation_switch_loss_change_repeat_two = NA_real_,
        confirmation_switch_loss_tolerance = relative_loss_tolerance,
        confirmation_switch_confirmed = FALSE
      )

    return(res_not_confirmed)
  }

  reference_budget_order <-
    base::as.integer(base::max(vec_reference_orders))

  # The reference rung must prefer the same candidate in both repeats;
  #   earlier rungs are not searched when it does not.
  flag_reference_winner <-
    data_rung_winners |>
    dplyr::filter(
      .data[["budget_order"]] == reference_budget_order,
      .data[["flag_same_winner"]],
      .data[["winner_candidate_id"]] == switch_candidate_id
    ) |>
    base::nrow() == 1L

  data_switch_losses <-
    data_rung_summary |>
    dplyr::filter(
      .data[["candidate_id"]] == switch_candidate_id,
      .data[["budget_order"]] %in%
        base::c(reference_budget_order, budget_order_current)
    ) |>
    dplyr::mutate(
      rung_role = dplyr::if_else(
        .data[["budget_order"]] == budget_order_current,
        "current",
        "reference"
      )
    ) |>
    dplyr::select("repeat_id", "rung_role", "candidate_loss") |>
    tidyr::pivot_wider(
      names_from = "rung_role",
      values_from = "candidate_loss"
    ) |>
    dplyr::mutate(
      loss_change = base::abs(
        .data[["current"]] - .data[["reference"]]
      ) /
        base::pmax(
          base::abs(.data[["reference"]]),
          .Machine[["double.eps"]]
        )
    ) |>
    dplyr::arrange(.data[["repeat_id"]])

  vec_loss_change <-
    data_switch_losses |>
    dplyr::pull("loss_change")

  res <-
    tibble::tibble(
      confirmation_switch_candidate_id = switch_candidate_id,
      confirmation_switch_reference_budget_order = reference_budget_order,
      confirmation_switch_loss_change_repeat_one = vec_loss_change[[1L]],
      confirmation_switch_loss_change_repeat_two = vec_loss_change[[2L]],
      confirmation_switch_loss_tolerance = relative_loss_tolerance,
      confirmation_switch_confirmed = flag_reference_winner &&
        base::all(vec_loss_change <= relative_loss_tolerance)
    )

  return(res)
}
