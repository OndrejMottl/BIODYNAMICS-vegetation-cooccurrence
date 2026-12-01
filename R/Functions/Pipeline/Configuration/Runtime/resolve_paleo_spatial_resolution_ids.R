#' @title Resolve the Fossil Spatial Resolutions to Run
#' @description
#' Resolves which resolutions of the fossil spatial pipeline a preparation
#' or fitting component runs, from an optional comma-separated request.
#' @param resolution_ids_text
#' A single string with a comma-separated subset of `genus`, `family` and
#' `functional_type`, or an empty string for all three. Defaults to the
#' environment variable `BIODYNAMICS_PALEO_RESOLUTION_IDS`.
#' @return
#' A character vector of resolution IDs in the pipeline order `genus`,
#' `family`, `functional_type`.
#' @details
#' A staged rebuild can fit the genus and family branches before the
#' functional-type classification is ready, by setting
#' `BIODYNAMICS_PALEO_RESOLUTION_IDS=genus,family` for the components of
#' the fossil spatial pipeline. Without the variable, every resolution runs.
#' Spaces around names are ignored. Unknown or duplicated names are errors,
#' so a typing error cannot silently drop a resolution.
#' @export
resolve_paleo_spatial_resolution_ids <- function(
    resolution_ids_text = base::Sys.getenv(
      "BIODYNAMICS_PALEO_RESOLUTION_IDS"
    )) {
  vec_all_resolution_ids <-
    base::c("genus", "family", "functional_type")

  assertthat::assert_that(
    base::is.character(resolution_ids_text),
    base::length(resolution_ids_text) == 1L,
    !base::is.na(resolution_ids_text),
    msg = "resolution_ids_text must be one non-missing string."
  )

  if (
    !base::nzchar(stringr::str_trim(resolution_ids_text))
  ) {
    return(vec_all_resolution_ids)
  }

  vec_requested_ids <-
    resolution_ids_text |>
    stringr::str_split_1(pattern = ",") |>
    stringr::str_trim()

  assertthat::assert_that(
    base::all(base::nzchar(vec_requested_ids)),
    msg = "resolution_ids_text must not contain empty names."
  )

  vec_unknown_ids <-
    base::setdiff(vec_requested_ids, vec_all_resolution_ids)

  assertthat::assert_that(
    base::length(vec_unknown_ids) == 0L,
    msg = stringr::str_c(
      "Unknown fossil spatial resolution: ",
      stringr::str_c(vec_unknown_ids, collapse = ", "),
      ". Use genus, family or functional_type."
    )
  )

  assertthat::assert_that(
    !base::anyDuplicated(vec_requested_ids),
    msg = "resolution_ids_text must not repeat a resolution."
  )

  res <-
    vec_all_resolution_ids[vec_all_resolution_ids %in% vec_requested_ids]

  return(res)
}
