#' @title Arrange the Associations of Several Slices as One Matrix
#' @description
#' Puts the associations of the refits of several slices into one matrix
#' with one row per pair of taxa and one column per slice.
#' @param data_records
#' Refit records with one row per slice and the columns `age`,
#' `mat_residual_correlation` and `vec_n_minority` (see
#' [fit_association_site_group_model()]).
#' @param data_records_reference
#' Records with the same slices that decide which taxa are used. Default
#' `data_records`. For refits with a region left out, this is the refit
#' of the whole group, so that the taxa stay the same.
#' @param vec_taxon_names
#' Character vector. All taxa, in the order of the pairs.
#' @param min_n_minority
#' Positive number. A taxon is used in a slice when it has at least this
#' many presences and this many absences in the reference (default 5).
#' @return
#' A numeric matrix with the ages as column names. Pairs with a taxon that
#' is not used, or not fitted, in a slice are `NA` in that column.
#' @seealso [compute_association_slice_similarity()]
#' @examples
#' \dontrun{
#' build_association_slice_matrix(
#'   data_records = data_records,
#'   vec_taxon_names = vec_taxon_names
#' )
#' }
#' @export
build_association_slice_matrix <- function(
  data_records,
  data_records_reference = data_records,
  vec_taxon_names,
  min_n_minority = 5
) {
  vec_required_columns <-
    base::c("age", "mat_residual_correlation", "vec_n_minority")

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_required_columns %in% base::names(data_records)),
    base::is.data.frame(data_records_reference) &&
      base::all(
        vec_required_columns %in% base::names(data_records_reference)
      ),
    msg = stringr::str_c(
      "Both record tables must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  vec_ages <-
    dplyr::pull(data_records_reference, "age")

  assertthat::assert_that(
    base::anyDuplicated(vec_ages) == 0L,
    base::setequal(vec_ages, dplyr::pull(data_records, "age")),
    base::nrow(data_records) == base::length(vec_ages),
    msg = "Both record tables must hold the same slices, one row each."
  )

  assertthat::assert_that(
    base::is.character(vec_taxon_names),
    base::length(vec_taxon_names) >= 2L,
    base::anyDuplicated(vec_taxon_names) == 0L,
    msg = "`vec_taxon_names` must hold two or more unique names."
  )

  assertthat::assert_that(
    assertthat::is.number(min_n_minority) && min_n_minority >= 1,
    msg = "`min_n_minority` must be one number of at least 1."
  )

  n_taxa <-
    base::length(vec_taxon_names)

  mat_upper <-
    base::upper.tri(base::diag(n_taxa))

  data_joined <-
    data_records_reference |>
    dplyr::select("age", "vec_n_minority") |>
    dplyr::left_join(
      dplyr::select(data_records, "age", "mat_residual_correlation"),
      by = dplyr::join_by("age"),
      relationship = "one-to-one"
    ) |>
    dplyr::arrange(.data[["age"]])

  res <-
    purrr::map2(
      .x = dplyr::pull(data_joined, "vec_n_minority"),
      .y = dplyr::pull(data_joined, "mat_residual_correlation"),
      .f = ~ {
        vec_taxa_used <-
          base::names(.x)[.x >= min_n_minority] |>
          base::intersect(base::rownames(.y))

        vec_taxa_unknown <-
          base::setdiff(vec_taxa_used, vec_taxon_names)

        if (
          base::length(vec_taxa_unknown) > 0L
        ) {
          cli::cli_abort(
            c(
              "{.arg vec_taxon_names} lacks taxa of the records.",
              "x" = "{vec_taxa_unknown}"
            )
          )
        }

        mat_slice <-
          base::matrix(
            data = NA_real_,
            nrow = n_taxa,
            ncol = n_taxa,
            dimnames = base::list(vec_taxon_names, vec_taxon_names)
          )

        mat_slice[vec_taxa_used, vec_taxa_used] <-
          .y[vec_taxa_used, vec_taxa_used]

        mat_slice[mat_upper]
      }
    ) |>
    rlang::set_names(dplyr::pull(data_joined, "age")) |>
    base::do.call(what = base::cbind)

  return(res)
}
