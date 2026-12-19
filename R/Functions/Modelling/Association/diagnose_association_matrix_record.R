#' @title Diagnose One Association Matrix Record
#' @description
#' Lists the problems of one association record: matrices held by a record
#' that is not fitted, or, for a fitted record, a residual correlation
#' matrix that is not valid or not aligned with its community matrix,
#' samples, sites, coordinates and regularisation.
#' @param record_id
#' A single character string, the key of the record.
#' @param record_status
#' A single character string, the status of the record.
#' @param vec_taxon_names
#' Character vector of taxon names, or `NULL`.
#' @param mat_residual_correlation
#' The taxon x taxon residual correlation matrix, or `NULL`.
#' @param mat_community
#' The binary samples x taxa community matrix, or `NULL`.
#' @param data_sample_ids
#' Data frame with `dataset_name` and `age`, one row per sample, or `NULL`.
#' @param data_site_coords
#' Data frame with `dataset_name`, `coord_long` and `coord_lat`, one row
#' per site, or `NULL`.
#' @param n_sites,n_samples,n_taxa
#' Single numbers, the recorded counts of sites, samples and taxa.
#' @param regularization_target_name
#' A single character string, the name of the regularisation-selection
#' target, or `NA` when the store has none.
#' @param lambda_cov
#' A single number, the selected `lambda_cov`, or `NA`.
#' @return
#' A tibble with the columns `record_id` and `problem`, one row per
#' problem found; zero rows when the record is valid.
#' @details
#' A record that is not fitted must hold no matrices. A fitted record must
#' have:
#' \itemize{
#'   \item a square numeric correlation matrix without `NA`, exactly
#'     symmetric, with a unit diagonal and values in -1 to 1;
#'   \item row and column names equal to `vec_taxon_names`, and the same
#'     taxa in the same order as the columns of `mat_community`;
#'   \item a binary (0/1) community matrix whose rows match the sample IDs
#'     in order (row names `<dataset_name>__<age>` when present);
#'   \item `n_samples`, `n_taxa` and `n_sites` equal to the number of
#'     samples, taxa and unique sites;
#'   \item one coordinate row per site, without missing coordinates;
#'   \item a `lambda_cov` whenever a regularisation-selection target is
#'     named.
#' }
#' The structural checks come first; the alignment checks run only when
#' the matrices and sample IDs have the expected structure.
#' @seealso [validate_association_matrix_records()]
#' @examples
#' diagnose_association_matrix_record(
#'   record_id = "paleo_temporal__europe__genus__timeslice_500",
#'   record_status = "not_possible",
#'   vec_taxon_names = NULL,
#'   mat_residual_correlation = NULL,
#'   mat_community = NULL,
#'   data_sample_ids = NULL,
#'   data_site_coords = NULL,
#'   n_sites = NA_integer_,
#'   n_samples = NA_integer_,
#'   n_taxa = NA_integer_,
#'   regularization_target_name = NA_character_,
#'   lambda_cov = NA_real_
#' )
#' @export
diagnose_association_matrix_record <- function(
    record_id,
    record_status,
    vec_taxon_names,
    mat_residual_correlation,
    mat_community,
    data_sample_ids,
    data_site_coords,
    n_sites,
    n_samples,
    n_taxa,
    regularization_target_name,
    lambda_cov) {
  assertthat::assert_that(
    assertthat::is.string(record_id),
    msg = "`record_id` must be a single character string."
  )

  assertthat::assert_that(
    assertthat::is.string(record_status),
    msg = "`record_status` must be a single character string."
  )

  assertthat::assert_that(
    base::is.null(vec_taxon_names) || base::is.character(vec_taxon_names),
    msg = "`vec_taxon_names` must be a character vector or NULL."
  )

  assertthat::assert_that(
    base::is.null(data_sample_ids) || base::is.data.frame(data_sample_ids),
    msg = "`data_sample_ids` must be a data frame or NULL."
  )

  assertthat::assert_that(
    base::is.null(data_site_coords) || base::is.data.frame(data_site_coords),
    msg = "`data_site_coords` must be a data frame or NULL."
  )

  assertthat::assert_that(
    base::is.numeric(n_sites) && base::length(n_sites) == 1L,
    base::is.numeric(n_samples) && base::length(n_samples) == 1L,
    base::is.numeric(n_taxa) && base::length(n_taxa) == 1L,
    msg = stringr::str_c(
      "`n_sites`, `n_samples` and `n_taxa` must each be a single number",
      " (NA allowed)."
    )
  )

  assertthat::assert_that(
    base::is.character(regularization_target_name) &&
      base::length(regularization_target_name) == 1L,
    msg = stringr::str_c(
      "`regularization_target_name` must be a single character string",
      " (NA allowed)."
    )
  )

  assertthat::assert_that(
    base::is.numeric(lambda_cov) && base::length(lambda_cov) == 1L,
    msg = "`lambda_cov` must be a single number (NA allowed)."
  )

  if (
    record_status != "fitted"
  ) {
    vec_problems_unfitted <-
      if (
        base::is.null(mat_residual_correlation) &&
          base::is.null(mat_community)
      ) {
        base::character()
      } else {
        "a record that is not fitted holds matrices"
      }

    res_unfitted <-
      tibble::tibble(
        record_id = record_id,
        problem = vec_problems_unfitted
      )

    return(res_unfitted)
  }

  vec_structure_checks <-
    base::c(
      "correlation matrix is not a square numeric matrix without NA" =
        base::is.matrix(mat_residual_correlation) &&
        base::is.numeric(mat_residual_correlation) &&
        base::nrow(mat_residual_correlation) ==
          base::ncol(mat_residual_correlation) &&
        !base::anyNA(mat_residual_correlation),
      "community matrix is not a binary matrix without NA" =
        base::is.matrix(mat_community) &&
        !base::anyNA(mat_community) &&
        base::all(mat_community %in% base::c(0, 1)),
      "sample IDs lack dataset_name or age" =
        base::is.data.frame(data_sample_ids) &&
        base::all(
          base::c("dataset_name", "age") %in%
            base::colnames(data_sample_ids)
        )
    )

  if (
    !base::all(vec_structure_checks)
  ) {
    res_structure <-
      tibble::tibble(
        record_id = record_id,
        problem = base::names(vec_structure_checks)[!vec_structure_checks]
      )

    return(res_structure)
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

  flag_coords_structured <-
    base::is.data.frame(data_site_coords) &&
    base::all(
      base::c("dataset_name", "coord_long", "coord_lat") %in%
        base::colnames(data_site_coords)
    )

  vec_alignment_checks <-
    base::c(
      "correlation matrix is not exactly symmetric" =
        base::isSymmetric(base::unname(mat_residual_correlation), tol = 0),
      "correlation matrix diagonal is not 1" =
        base::isTRUE(
          base::all.equal(
            base::unname(base::diag(mat_residual_correlation)),
            base::rep(1, base::nrow(mat_residual_correlation)),
            tolerance = 1e-8
          )
        ),
      "correlation values fall outside -1 to 1" =
        base::all(base::abs(mat_residual_correlation) <= 1 + 1e-8),
      "correlation names differ from vec_taxon_names" =
        base::identical(
          base::rownames(mat_residual_correlation),
          vec_taxon_names
        ) &&
        base::identical(
          base::colnames(mat_residual_correlation),
          vec_taxon_names
        ),
      "community taxa differ from the correlation taxa" =
        base::identical(base::colnames(mat_community), vec_taxon_names),
      "community rows differ from the sample IDs" =
        base::nrow(mat_community) == base::nrow(data_sample_ids) &&
        (
          base::is.null(base::rownames(mat_community)) ||
            base::identical(base::rownames(mat_community), vec_sample_keys)
        ),
      "n_samples differs from the community rows" =
        base::isTRUE(n_samples == base::nrow(mat_community)),
      "n_taxa differs from the number of taxa" =
        base::isTRUE(n_taxa == base::length(vec_taxon_names)),
      "n_sites differs from the unique sites" =
        base::isTRUE(n_sites == base::length(vec_site_names)),
      "site coordinates do not have one row per site" =
        flag_coords_structured &&
        base::identical(
          dplyr::pull(data_site_coords, "dataset_name"),
          vec_site_names
        ),
      "site coordinates are missing" =
        flag_coords_structured &&
        !base::anyNA(dplyr::pull(data_site_coords, "coord_long")) &&
        !base::anyNA(dplyr::pull(data_site_coords, "coord_lat")),
      "regularisation is missing although a selection target is named" =
        base::is.na(regularization_target_name) ||
        !base::is.na(lambda_cov)
    )

  res <-
    tibble::tibble(
      record_id = record_id,
      problem = base::names(vec_alignment_checks)[!vec_alignment_checks]
    )

  return(res)
}
