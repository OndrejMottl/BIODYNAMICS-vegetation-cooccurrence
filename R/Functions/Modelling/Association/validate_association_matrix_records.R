#' @title Validate Association Matrix Records
#' @description
#' Checks the association-matrix artefact against its specification before
#' it is saved: a known status for every record, unique record keys, and
#' for every fitted record a valid residual correlation matrix that is
#' aligned with its community matrix, sample IDs, site coordinates and
#' regularisation.
#' @param data_records
#' Data frame with one row per record, as assembled from
#' [build_association_record_index()] and
#' [load_model_association_record()], with at least the columns
#' `record_id`, `record_status`, `vec_taxon_names`,
#' `mat_residual_correlation`, `mat_community`, `data_sample_ids`,
#' `data_site_coords`, `n_sites`, `n_samples`, `n_taxa`,
#' `regularization_target_name` and `lambda_cov`.
#' @return
#' `data_records`, invisibly, when every check holds. Aborts otherwise,
#' naming the offending records.
#' @details
#' The allowed statuses are `"fitted"`, `"infeasible_by_design"`,
#' `"model_null"`, `"model_target_error"`, `"model_target_missing"`,
#' `"store_missing"`, `"not_possible"` and `"outdated_awaiting_rebuild"`.
#' Each record is checked by [diagnose_association_matrix_record()], whose
#' details list what a fitted record must hold; records with any other
#' status must hold no matrices. A fitted record whose named
#' regularisation-selection target could not be read (regularisation source
#' `"selection_unavailable"`) therefore stops the build.
#' @seealso [diagnose_association_matrix_record()],
#' [load_model_association_record()]
#' @examples
#' \dontrun{
#' data_records <-
#'   RUtilpol::get_latest_file(
#'     file_name = "data_association_matrix_records",
#'     dir = here::here("Outputs/Data")
#'   )
#' validate_association_matrix_records(data_records = data_records)
#' }
#' @export
validate_association_matrix_records <- function(data_records) {
  vec_required_columns <-
    base::c(
      "record_id",
      "record_status",
      "vec_taxon_names",
      "mat_residual_correlation",
      "mat_community",
      "data_sample_ids",
      "data_site_coords",
      "n_sites",
      "n_samples",
      "n_taxa",
      "regularization_target_name",
      "lambda_cov"
    )

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_required_columns %in% base::colnames(data_records)),
    msg = stringr::str_c(
      "`data_records` must be a data frame with columns: ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  vec_allowed_statuses <-
    base::c(
      "fitted",
      "infeasible_by_design",
      "model_null",
      "model_target_error",
      "model_target_missing",
      "store_missing",
      "not_possible",
      "outdated_awaiting_rebuild"
    )

  vec_unknown_statuses <-
    data_records |>
    dplyr::filter(
      !.data[["record_status"]] %in% .env[["vec_allowed_statuses"]]
    ) |>
    dplyr::pull("record_status") |>
    base::unique()

  if (
    base::length(vec_unknown_statuses) > 0L
  ) {
    cli::cli_abort(
      c(
        "Association records have unknown statuses.",
        "x" = "Unknown: {vec_unknown_statuses}.",
        "i" = "Allowed: {vec_allowed_statuses}."
      )
    )
  }

  vec_duplicated_ids <-
    data_records |>
    dplyr::filter(base::duplicated(.data[["record_id"]])) |>
    dplyr::pull("record_id")

  if (
    base::length(vec_duplicated_ids) > 0L
  ) {
    cli::cli_abort(
      c(
        "Association records have duplicated record IDs.",
        "x" = "Duplicated: {vec_duplicated_ids}."
      )
    )
  }

  data_problems <-
    data_records |>
    dplyr::select(dplyr::all_of(vec_required_columns)) |>
    purrr::pmap(.f = diagnose_association_matrix_record) |>
    purrr::list_rbind()

  if (
    base::nrow(data_problems) > 0L
  ) {
    vec_problem_lines <-
      stringr::str_c(
        dplyr::pull(data_problems, "record_id"),
        ": ",
        dplyr::pull(data_problems, "problem")
      )
    cli::cli_abort(
      c(
        "{base::nrow(data_problems)} association record problem{?s} found.",
        rlang::set_names(
          x = utils::head(vec_problem_lines, n = 20L),
          nm = base::rep("x", base::min(20L, base::length(vec_problem_lines)))
        )
      )
    )
  }

  return(base::invisible(data_records))
}
