#' @title Build sjSDM Tuning Branch Work Items for One Time Slice
#' @description
#' Converts the tuning work items of one time slice into a branchable table,
#' also when the slice's data stopped upstream. A slice whose data stop
#' before cross-validation (for example too few samples) reaches this step
#' with `NULL`, because the temporal pipeline stores errored targets as
#' `NULL`. Mapping over `NULL` would stop the whole `{targets}` build, so
#' `NULL` gives the same non-fitting sentinel row as an empty work-item
#' table.
#' @param data_work_items
#' Work-item table returned by [build_sjsdm_tuning_work_items()], or `NULL`
#' when the slice's data stopped upstream.
#' @return
#' Work-item tibble with additive `tuning_applicable`. A table is returned
#' exactly as [build_sjsdm_tuning_branch_work_items()] returns it. `NULL`
#' returns one typed sentinel row with `tuning_applicable` set to `FALSE`,
#' identical to the sentinel for an empty table.
#' @details
#' The temporal pipeline uses this function instead of
#' [build_sjsdm_tuning_branch_work_items()]. The spatial pipelines keep the
#' original function, so their stores stay current. A data frame with an
#' incomplete schema is rejected by
#' [build_sjsdm_tuning_branch_work_items()].
#' @seealso [build_sjsdm_tuning_branch_work_items()]
#' @examples
#' \dontrun{
#' build_sjsdm_tuning_branch_work_items_for_slice(
#'   data_work_items = NULL
#' )
#' }
#' @export
build_sjsdm_tuning_branch_work_items_for_slice <- function(
    data_work_items = NULL) {
  assertthat::assert_that(
    base::is.null(data_work_items) ||
      base::is.data.frame(data_work_items),
    msg = "`data_work_items` must be NULL or a data frame."
  )

  # A slice whose data stopped upstream arrives as NULL; it gets the
  #   sentinel of an empty table so the downstream map() has one branch.
  if (
    base::is.null(data_work_items)
  ) {
    data_work_items_empty <-
      tibble::tibble(
        work_item_id = base::character(),
        fold_key = base::character(),
        repeat_id = base::integer(),
        fold_id = base::integer(),
        candidate_id = base::character(),
        alpha_cov = base::numeric(),
        alpha_coef = base::numeric(),
        alpha_spatial = base::numeric(),
        lambda_cov = base::numeric(),
        lambda_coef = base::numeric(),
        lambda_spatial = base::numeric(),
        tuning_seed = base::integer()
      )

    res_sentinel <-
      build_sjsdm_tuning_branch_work_items(
        data_work_items = data_work_items_empty
      )

    return(res_sentinel)
  }

  res_work_items <-
    build_sjsdm_tuning_branch_work_items(
      data_work_items = data_work_items
    )

  return(res_work_items)
}
