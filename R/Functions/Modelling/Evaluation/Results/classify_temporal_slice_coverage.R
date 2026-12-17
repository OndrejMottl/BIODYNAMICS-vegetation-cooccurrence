#' @title Classify the Data Coverage of Temporal Slices
#' @description
#' Assigns each time slice one of four data-coverage categories from the
#' route that gives it a model and the size of its data.
#' @param data_slice_coverage
#' Data frame with one row per slice, as built by
#' [summarise_temporal_slice_coverage()], with at least `model_source`,
#' `cv_feasibility_status`, `n_locations`, and `n_taxa_informative`.
#' @param excellent_min_locations
#' Positive number. Minimum locations (sites) of an excellent slice.
#' @param excellent_min_informative_taxa
#' Positive number. Minimum taxa passing the main informative-taxon rule
#' in an excellent slice.
#' @return
#' `data_slice_coverage` with an added character column
#' `coverage_category`, one of `"excellent"`, `"good"`, `"low"`, or
#' `"not_possible"`.
#' @details
#' The categories are:
#' \describe{
#'   \item{`"not_possible"`}{No model (`model_source` is `"none"`).}
#'   \item{`"low"`}{A model without the slice's own cross-validation: a
#'     low-coverage model, or a main-route model whose regularization was
#'     pooled from other slices.}
#'   \item{`"excellent"`}{A main-route model with its own
#'     cross-validation (`grouped_kfold_feasible` or
#'     `leave_one_location_out_required`) and at least
#'     `excellent_min_locations` locations and
#'     `excellent_min_informative_taxa` informative taxa.}
#'   \item{`"good"`}{Any other main-route model with its own
#'     cross-validation.}
#' }
#' @seealso [summarise_temporal_slice_coverage()]
#' @examples
#' classify_temporal_slice_coverage(
#'   data_slice_coverage = tibble::tibble(
#'     model_source = c("main", "main", "low_coverage", "none"),
#'     cv_feasibility_status = c(
#'       "grouped_kfold_feasible",
#'       "grouped_kfold_feasible",
#'       "full_model_infeasible",
#'       "full_model_infeasible"
#'     ),
#'     n_locations = c(500L, 40L, 20L, 16L),
#'     n_taxa_informative = c(30L, 10L, 3L, 2L)
#'   ),
#'   excellent_min_locations = 200,
#'   excellent_min_informative_taxa = 20
#' )
#' @export
classify_temporal_slice_coverage <- function(
    data_slice_coverage = NULL,
    excellent_min_locations = NULL,
    excellent_min_informative_taxa = NULL) {
  vec_required_columns <-
    base::c(
      "model_source",
      "cv_feasibility_status",
      "n_locations",
      "n_taxa_informative"
    )

  assertthat::assert_that(
    base::is.data.frame(data_slice_coverage),
    base::all(
      vec_required_columns %in% base::colnames(data_slice_coverage)
    ),
    msg = stringr::str_c(
      "data_slice_coverage must be a data frame with model_source,",
      " cv_feasibility_status, n_locations, and n_taxa_informative."
    )
  )

  assertthat::assert_that(
    base::all(
      data_slice_coverage[["model_source"]] %in%
        base::c("main", "low_coverage", "none")
    ),
    msg = "model_source must be one of main, low_coverage, or none."
  )

  assertthat::assert_that(
    assertthat::is.number(excellent_min_locations),
    base::is.finite(excellent_min_locations),
    excellent_min_locations > 0,
    msg = "excellent_min_locations must be one positive number."
  )

  assertthat::assert_that(
    assertthat::is.number(excellent_min_informative_taxa),
    base::is.finite(excellent_min_informative_taxa),
    excellent_min_informative_taxa > 0,
    msg = "excellent_min_informative_taxa must be one positive number."
  )

  vec_own_cv_statuses <-
    base::c(
      "grouped_kfold_feasible",
      "leave_one_location_out_required"
    )

  res <-
    data_slice_coverage |>
    dplyr::mutate(
      coverage_category = dplyr::case_when(
        .data[["model_source"]] == "none" ~ "not_possible",
        .data[["model_source"]] == "low_coverage" ~ "low",
        !.data[["cv_feasibility_status"]] %in% vec_own_cv_statuses ~ "low",
        .data[["n_locations"]] >= excellent_min_locations &
          .data[["n_taxa_informative"]] >= excellent_min_informative_taxa ~
          "excellent",
        .default = "good"
      )
    )

  return(res)
}
