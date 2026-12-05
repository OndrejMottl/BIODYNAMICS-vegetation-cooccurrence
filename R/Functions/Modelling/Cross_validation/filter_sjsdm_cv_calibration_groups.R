#' @title Filter Rows to sjSDM CV Calibration Groups in Scope
#' @description
#' Keeps the rows of a calibration table whose analysis x resolution group
#' is in scope.
#' @param data_source
#' Data frame with character columns `analysis_id` and `resolution_id`, such
#' as the unit inventory, representatives or assigned budgets.
#' @param vec_group_ids
#' Non-empty character vector of known group IDs, as returned by
#' [resolve_sjsdm_cv_calibration_group_ids()].
#' @return
#' `data_source` restricted to rows whose `<analysis_id>_<resolution_id>`
#' is in `vec_group_ids`, with columns and row order unchanged.
#' @details
#' With all seven groups in scope every row is kept, so unscoped callers see
#' their input unchanged. Unknown group IDs are errors.
#' @seealso [resolve_sjsdm_cv_calibration_group_ids()]
#' @examples
#' \dontrun{
#' filter_sjsdm_cv_calibration_groups(
#'   data_source = data_inventory,
#'   vec_group_ids = "paleo_spatial_genus"
#' )
#' }
#' @export
filter_sjsdm_cv_calibration_groups <- function(
    data_source,
    vec_group_ids) {
  assertthat::assert_that(
    base::is.data.frame(data_source),
    base::all(
      base::c("analysis_id", "resolution_id") %in%
        base::colnames(data_source)
    ),
    msg = "data_source must be a data frame with analysis_id, resolution_id."
  )

  vec_known_group_ids <-
    resolve_sjsdm_cv_calibration_group_ids(group_ids_text = "")

  assertthat::assert_that(
    base::is.character(vec_group_ids),
    base::length(vec_group_ids) > 0L,
    base::all(vec_group_ids %in% vec_known_group_ids),
    msg = "vec_group_ids must hold at least one known calibration group."
  )

  vec_row_group_ids <-
    stringr::str_c(
      data_source[["analysis_id"]],
      "_",
      data_source[["resolution_id"]]
    )

  res <-
    data_source[vec_row_group_ids %in% vec_group_ids, , drop = FALSE]

  return(res)
}
