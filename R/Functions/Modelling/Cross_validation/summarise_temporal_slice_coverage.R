#' @title Summarise the Data Coverage of One Temporal Slice
#' @description
#' Builds one row describing the data behind a time slice and the route
#' that gives it a model: the main route (main informative-taxon rule), the
#' low-coverage route (relaxed rule with pooled or borrowed
#' regularization), or no model.
#' @param slice_id
#' Character scalar slice identifier, for example `"timeslice_500"`.
#' @param age
#' Numeric scalar age of the slice (cal yr BP).
#' @param data_feasibility
#' One-row main-route feasibility table returned by
#' [resolve_cross_validation_strategy()], with `n_locations`, `n_samples`,
#' `n_taxa`, and `cv_feasibility_status`. Its `n_taxa` counts the taxa
#' that pass the main informative-taxon rule.
#' @param data_feasibility_low_coverage
#' One-row feasibility table of the same slice under the relaxed rule, with
#' `n_taxa` and `cv_feasibility_status`.
#' @param data_regularization_low_coverage
#' One-row table returned by [resolve_sjsdm_low_coverage_regularization()],
#' with `selection_status`, `regularization_source`, `source_tier`, and
#' `candidate_id`.
#' @param data_community_matrix
#' Community matrix of the slice with one column per taxon; its column
#' count is reported as `n_taxa_total`.
#' @return
#' One-row tibble with columns `slice_id`, `age`, `n_locations`,
#' `n_samples`, `n_taxa_total`, `n_taxa_informative`,
#' `n_taxa_informative_low_coverage`, `cv_feasibility_status`,
#' `cv_feasibility_status_low_coverage`, `selection_status_low_coverage`,
#' `model_source`, `regularization_source_low_coverage`,
#' `source_tier_low_coverage`, and `candidate_id_low_coverage`.
#' `model_source` is `"main"` when the low-coverage selection status is
#' `"main_route"`, `"low_coverage"` when it is `"selected"`, and `"none"`
#' otherwise.
#' @seealso [resolve_sjsdm_low_coverage_regularization()],
#'   [classify_temporal_slice_coverage()]
#' @examples
#' \dontrun{
#' summarise_temporal_slice_coverage(
#'   slice_id = "timeslice_500",
#'   age = 500,
#'   data_feasibility = data_cross_validation_feasibility,
#'   data_feasibility_low_coverage = data_low_coverage_feasibility,
#'   data_regularization_low_coverage =
#'     data_low_coverage_regularization_selection,
#'   data_community_matrix = data_community_prepared
#' )
#' }
#' @export
summarise_temporal_slice_coverage <- function(
    slice_id = NULL,
    age = NULL,
    data_feasibility = NULL,
    data_feasibility_low_coverage = NULL,
    data_regularization_low_coverage = NULL,
    data_community_matrix = NULL) {
  assertthat::assert_that(
    assertthat::is.string(slice_id),
    !base::is.na(slice_id),
    msg = "slice_id must be one slice identifier."
  )

  assertthat::assert_that(
    assertthat::is.number(age),
    base::is.finite(age),
    msg = "age must be one finite number."
  )

  assertthat::assert_that(
    base::is.data.frame(data_feasibility),
    base::nrow(data_feasibility) == 1L,
    base::all(
      base::c(
        "n_locations",
        "n_samples",
        "n_taxa",
        "cv_feasibility_status"
      ) %in% base::colnames(data_feasibility)
    ),
    msg = "data_feasibility must contain one complete feasibility row."
  )

  assertthat::assert_that(
    base::is.data.frame(data_feasibility_low_coverage),
    base::nrow(data_feasibility_low_coverage) == 1L,
    base::all(
      base::c("n_taxa", "cv_feasibility_status") %in%
        base::colnames(data_feasibility_low_coverage)
    ),
    msg = stringr::str_c(
      "data_feasibility_low_coverage must contain one complete",
      " feasibility row."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_regularization_low_coverage),
    base::nrow(data_regularization_low_coverage) == 1L,
    base::all(
      base::c(
        "selection_status",
        "regularization_source",
        "source_tier",
        "candidate_id"
      ) %in% base::colnames(data_regularization_low_coverage)
    ),
    msg = stringr::str_c(
      "data_regularization_low_coverage must contain one complete",
      " selection row."
    )
  )

  assertthat::assert_that(
    base::is.matrix(data_community_matrix),
    msg = "data_community_matrix must be a matrix."
  )

  selection_status_low_coverage <-
    data_regularization_low_coverage[["selection_status"]][[1L]]

  model_source <-
    dplyr::case_when(
      selection_status_low_coverage == "main_route" ~ "main",
      selection_status_low_coverage == "selected" ~ "low_coverage",
      .default = "none"
    )

  res <-
    tibble::tibble(
      slice_id = slice_id,
      age = age,
      n_locations = data_feasibility[["n_locations"]][[1L]],
      n_samples = data_feasibility[["n_samples"]][[1L]],
      n_taxa_total = base::ncol(data_community_matrix),
      n_taxa_informative = data_feasibility[["n_taxa"]][[1L]],
      n_taxa_informative_low_coverage =
        data_feasibility_low_coverage[["n_taxa"]][[1L]],
      cv_feasibility_status =
        data_feasibility[["cv_feasibility_status"]][[1L]],
      cv_feasibility_status_low_coverage =
        data_feasibility_low_coverage[["cv_feasibility_status"]][[1L]],
      selection_status_low_coverage = selection_status_low_coverage,
      model_source = model_source,
      regularization_source_low_coverage =
        data_regularization_low_coverage[["regularization_source"]][[1L]],
      source_tier_low_coverage =
        data_regularization_low_coverage[["source_tier"]][[1L]],
      candidate_id_low_coverage =
        data_regularization_low_coverage[["candidate_id"]][[1L]]
    )

  return(res)
}
