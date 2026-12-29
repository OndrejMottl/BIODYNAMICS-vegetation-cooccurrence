#' @title Select the Fold Assignments Used by the Ladder Search
#' @description
#' Returns the fold assignments of a unit that can be cross-validated, and
#' an empty table for a unit with too few data. The latter takes its
#' penalties from the pooled choice and must not list any fit.
#' @param data_assignments
#' Data frame of cross-validation fold assignments.
#' @param data_feasibility
#' One-row data frame with the column `cv_strategy`; the value `"none"`
#' marks a unit without cross-validation.
#' @return
#' `data_assignments`, without any row when `cv_strategy` is `"none"`.
#' @seealso [build_sjsdm_ladder_work_items()]
#' @export
select_sjsdm_ladder_assignments <- function(
  data_assignments,
  data_feasibility
) {
  assertthat::assert_that(
    base::is.data.frame(data_assignments),
    msg = "`data_assignments` must be a data frame."
  )

  assertthat::assert_that(
    base::is.data.frame(data_feasibility) &&
      base::nrow(data_feasibility) == 1L &&
      "cv_strategy" %in% base::colnames(data_feasibility),
    msg = "`data_feasibility` must have one row and `cv_strategy`."
  )

  if (
    data_feasibility[["cv_strategy"]][[1L]] == "none"
  ) {
    return(dplyr::slice(data_assignments, 0L))
  }

  return(data_assignments)
}
