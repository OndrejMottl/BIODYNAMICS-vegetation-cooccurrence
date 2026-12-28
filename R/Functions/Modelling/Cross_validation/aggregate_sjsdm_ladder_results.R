#' @title Merge the Fits of Several Rounds of the Ladder Search
#' @description
#' Merges the results of the rounds of one unit into the fold metrics and
#' the prediction cache of the production cross-validation.
#' @param list_round_results
#' List with one element per round; each is the list of branch results of
#' [run_sjsdm_tuning_work_item()].
#' @return
#' Named list from [aggregate_sjsdm_tuning_work_items()].
#' @details
#' A round without fits still has one placeholder branch, so that dynamic
#' branching never meets an empty table. Placeholders are dropped here
#' unless the unit has nothing else.
#' @seealso [aggregate_sjsdm_tuning_work_items()]
#' @export
aggregate_sjsdm_ladder_results <- function(list_round_results) {
  assertthat::assert_that(
    base::is.list(list_round_results) &&
      base::all(purrr::map_lgl(list_round_results, base::is.list)),
    msg = "`list_round_results` must be a list of result lists."
  )

  list_results <-
    list_round_results |>
    base::unname() |>
    purrr::map(base::unname) |>
    purrr::list_flatten()

  list_results_fitted <-
    list_results |>
    purrr::discard(
      ~ base::is.data.frame(.x[["data_tuning"]]) &&
        base::nrow(.x[["data_tuning"]]) == 0L
    )

  res <-
    aggregate_sjsdm_tuning_work_items(
      list_work_item_results = list_results_fitted
    )

  return(res)
}
