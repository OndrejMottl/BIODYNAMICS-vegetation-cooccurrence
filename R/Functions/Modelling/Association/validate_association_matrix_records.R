#' @title Validate Association Matrix Records
#' @description
#' Enforces the contract of the association-matrix artifact before it is
#' saved: a known status for every record, unique record keys, and for
#' every fitted record a valid residual correlation matrix that is aligned
#' with its community matrix and sample IDs.
#' @param data_records
#' Data frame with one row per record, as assembled from
#' [build_association_record_index()] and
#' [load_model_association_record()], with at least the columns
#' `record_id`, `record_status`, `vec_taxon_names`,
#' `mat_residual_correlation`, `mat_community`, `data_sample_ids`,
#' `data_site_coords`, `n_sites`, `n_samples` and `n_taxa`.
#' @return
#' `data_records`, invisibly, when the contract holds. Aborts otherwise,
#' naming the offending records.
#' @details
#' The allowed statuses are `"fitted"`, `"infeasible_by_design"`,
#' `"model_null"`, `"model_target_error"`, `"model_target_missing"`,
#' `"store_missing"`, `"not_possible"` and `"outdated_awaiting_rebuild"`.
#' A fitted record must have:
#' \itemize{
#'   \item a square numeric correlation matrix without `NA`, exactly
#'     symmetric, with a unit diagonal and values in -1 to 1;
#'   \item row and column names equal to `vec_taxon_names`, and the same
#'     taxa in the same order as the columns of `mat_community`;
#'   \item a binary (0/1) community matrix whose rows match the sample IDs
#'     in order (row names `<dataset_name>__<age>` when present);
#'   \item `n_samples`, `n_taxa` and `n_sites` equal to the number of
#'     samples, taxa and unique sites, and one coordinate row per site.
#' }
#' Records with any other status must hold no matrices.
#' @seealso [load_model_association_record()]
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
      "n_taxa"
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
    purrr::pmap(
      .f = ~ {
        list_record <-
          base::list(...)

        record_id <-
          purrr::chuck(list_record, "record_id")

        vec_taxa <-
          purrr::pluck(list_record, "vec_taxon_names")
        mat_correlation <-
          purrr::pluck(list_record, "mat_residual_correlation")
        mat_community <-
          purrr::pluck(list_record, "mat_community")
        data_sample_ids <-
          purrr::pluck(list_record, "data_sample_ids")
        data_site_coords <-
          purrr::pluck(list_record, "data_site_coords")

        if (
          purrr::chuck(list_record, "record_status") != "fitted"
        ) {
          vec_problems_unfitted <-
            if (
              base::is.null(mat_correlation) &&
                base::is.null(mat_community)
            ) {
              base::character()
            } else {
              "a record that is not fitted holds matrices"
            }
          return(
            tibble::tibble(
              record_id = record_id,
              problem = vec_problems_unfitted
            )
          )
        }

        flag_correlation_valid <-
          base::is.matrix(mat_correlation) &&
          base::is.numeric(mat_correlation) &&
          base::nrow(mat_correlation) == base::ncol(mat_correlation) &&
          !base::anyNA(mat_correlation)

        flag_community_valid <-
          base::is.matrix(mat_community) &&
          !base::anyNA(mat_community) &&
          base::all(mat_community %in% base::c(0, 1))

        flag_samples_valid <-
          base::is.data.frame(data_sample_ids) &&
          base::all(
            base::c("dataset_name", "age") %in%
              base::colnames(data_sample_ids)
          )

        vec_checks <-
          base::c(
            "correlation matrix is not a square numeric matrix without NA" =
              flag_correlation_valid,
            "community matrix is not a binary matrix without NA" =
              flag_community_valid,
            "sample IDs lack dataset_name or age" = flag_samples_valid
          )

        if (
          !base::all(vec_checks)
        ) {
          return(
            tibble::tibble(
              record_id = record_id,
              problem = base::names(vec_checks)[!vec_checks]
            )
          )
        }

        vec_sample_keys <-
          stringr::str_c(
            dplyr::pull(data_sample_ids, "dataset_name"),
            "__",
            base::format(
              x = dplyr::pull(data_sample_ids, "age"),
              scientific = FALSE,
              trim = TRUE
            )
          )

        vec_site_names <-
          data_sample_ids |>
          dplyr::pull("dataset_name") |>
          base::unique()

        vec_alignment_checks <-
          base::c(
            "correlation matrix is not exactly symmetric" =
              base::isSymmetric(base::unname(mat_correlation), tol = 0),
            "correlation matrix diagonal is not 1" =
              base::isTRUE(
                base::all.equal(
                  base::unname(base::diag(mat_correlation)),
                  base::rep(1, base::nrow(mat_correlation)),
                  tolerance = 1e-8
                )
              ),
            "correlation values fall outside -1 to 1" =
              base::all(base::abs(mat_correlation) <= 1 + 1e-8),
            "correlation names differ from vec_taxon_names" =
              base::identical(base::rownames(mat_correlation), vec_taxa) &&
              base::identical(base::colnames(mat_correlation), vec_taxa),
            "community taxa differ from the correlation taxa" =
              base::identical(base::colnames(mat_community), vec_taxa),
            "community rows differ from the sample IDs" =
              base::nrow(mat_community) == base::nrow(data_sample_ids) &&
              (
                base::is.null(base::rownames(mat_community)) ||
                  base::identical(
                    base::rownames(mat_community),
                    vec_sample_keys
                  )
              ),
            "n_samples differs from the community rows" =
              base::isTRUE(
                purrr::chuck(list_record, "n_samples") ==
                  base::nrow(mat_community)
              ),
            "n_taxa differs from the number of taxa" =
              base::isTRUE(
                purrr::chuck(list_record, "n_taxa") == base::length(vec_taxa)
              ),
            "n_sites differs from the unique sites" =
              base::isTRUE(
                purrr::chuck(list_record, "n_sites") ==
                  base::length(vec_site_names)
              ),
            "site coordinates do not have one row per site" =
              base::is.data.frame(data_site_coords) &&
              base::identical(
                dplyr::pull(data_site_coords, "dataset_name"),
                vec_site_names
              )
          )

        tibble::tibble(
          record_id = record_id,
          problem = base::names(vec_alignment_checks)[!vec_alignment_checks]
        )
      }
    ) |>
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
