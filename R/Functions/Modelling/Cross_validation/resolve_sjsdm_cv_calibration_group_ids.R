#' @title Resolve the sjSDM CV Calibration Groups in Scope
#' @description
#' Resolves which analysis x resolution calibration groups a stage 02 run
#' inventories, calibrates and publishes, from an optional comma-separated
#' request.
#' @param group_ids_text
#' A single string with a comma-separated subset of the seven group IDs, or
#' an empty string for all seven. Defaults to the environment variable
#' `BIODYNAMICS_CALIBRATION_GROUP_IDS`.
#' @return
#' A character vector of group IDs in the fixed order `paleo_spatial_genus`,
#' `paleo_spatial_family`, `paleo_spatial_functional_type`,
#' `modern_spatial_genus`, `modern_spatial_family`,
#' `modern_spatial_functional_type`, `paleo_temporal_genus`.
#' @details
#' A group ID is `<analysis_id>_<resolution_id>`. The temporal group covers
#' all three continental profiles. Without the variable every group is in
#' scope, which is the unscoped stage 02 behaviour. Spaces around names are
#' ignored. Unknown, empty or duplicated names are errors, so a typing error
#' cannot silently drop a group.
#' @seealso [filter_sjsdm_cv_calibration_groups()]
#' @examples
#' \dontrun{
#' resolve_sjsdm_cv_calibration_group_ids(
#'   group_ids_text = "paleo_spatial_genus,paleo_temporal_genus"
#' )
#' }
#' @export
resolve_sjsdm_cv_calibration_group_ids <- function(
    group_ids_text = base::Sys.getenv(
      "BIODYNAMICS_CALIBRATION_GROUP_IDS"
    )) {
  vec_all_group_ids <-
    base::c(
      "paleo_spatial_genus",
      "paleo_spatial_family",
      "paleo_spatial_functional_type",
      "modern_spatial_genus",
      "modern_spatial_family",
      "modern_spatial_functional_type",
      "paleo_temporal_genus"
    )

  assertthat::assert_that(
    base::is.character(group_ids_text),
    base::length(group_ids_text) == 1L,
    !base::is.na(group_ids_text),
    msg = "group_ids_text must be one non-missing string."
  )

  if (
    !base::nzchar(stringr::str_trim(group_ids_text))
  ) {
    return(vec_all_group_ids)
  }

  vec_requested_ids <-
    group_ids_text |>
    stringr::str_split_1(pattern = ",") |>
    stringr::str_trim()

  assertthat::assert_that(
    base::all(base::nzchar(vec_requested_ids)),
    msg = "group_ids_text must not contain empty names."
  )

  vec_unknown_ids <-
    base::setdiff(vec_requested_ids, vec_all_group_ids)

  assertthat::assert_that(
    base::length(vec_unknown_ids) == 0L,
    msg = stringr::str_c(
      "Unknown calibration group: ",
      stringr::str_c(vec_unknown_ids, collapse = ", "),
      ". Use ",
      stringr::str_c(vec_all_group_ids, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    !base::anyDuplicated(vec_requested_ids),
    msg = "group_ids_text must not repeat a group."
  )

  res <-
    vec_all_group_ids[vec_all_group_ids %in% vec_requested_ids]

  return(res)
}
