#' @title Compute the Stand-In Associations of Several Slices
#' @description
#' Computes [compute_presence_residual_correlation()] for every slice on
#' selected sites and arranges the values as one matrix, with one row per
#' pair of taxa and one column per slice.
#' @param list_slices
#' List with one element per slice, each a list with `mat_presence` (sites
#' of the slice x all taxa) and `vec_site_index` (the rows of
#' `mat_position` these sites belong to).
#' @param mat_position
#' Numeric matrix with two columns, the position of all sites.
#' @param vec_flag_sites
#' Logical vector, one element per site: the sites to use.
#' @param mat_flag_taxa
#' Logical matrix, taxa x slices: the taxa to use in each slice.
#' @return
#' A numeric matrix, pairs of taxa x slices, `NA` where a taxon is not
#' used.
#' @seealso [build_association_slice_matrix()], which does the same for
#'   fitted models
#' @examples
#' \dontrun{
#' compute_presence_slice_matrix(
#'   list_slices = list_slices,
#'   mat_position = mat_position,
#'   vec_flag_sites = vec_flag_sites,
#'   mat_flag_taxa = mat_flag_taxa
#' )
#' }
#' @export
compute_presence_slice_matrix <- function(
  list_slices,
  mat_position,
  vec_flag_sites,
  mat_flag_taxa
) {
  assertthat::assert_that(
    base::is.list(list_slices),
    base::length(list_slices) > 0L,
    base::is.matrix(mat_flag_taxa),
    base::is.logical(mat_flag_taxa),
    base::ncol(mat_flag_taxa) == base::length(list_slices),
    msg = "`mat_flag_taxa` must be logical with one column per slice."
  )

  assertthat::assert_that(
    base::is.logical(vec_flag_sites),
    base::length(vec_flag_sites) == base::nrow(mat_position),
    !base::anyNA(vec_flag_sites),
    msg = "`vec_flag_sites` must be TRUE or FALSE for every site."
  )

  n_taxa <-
    base::nrow(mat_flag_taxa)

  mat_upper <-
    base::upper.tri(base::diag(n_taxa))

  res <-
    base::seq_along(list_slices) |>
    purrr::map(
      .f = ~ {
        list_slice <-
          purrr::chuck(list_slices, .x)

        vec_site_index <-
          purrr::chuck(list_slice, "vec_site_index")

        vec_rows <-
          vec_flag_sites[vec_site_index]

        vec_taxa <-
          base::which(mat_flag_taxa[, .x])

        mat_slice <-
          base::matrix(data = NA_real_, nrow = n_taxa, ncol = n_taxa)

        mat_slice[vec_taxa, vec_taxa] <-
          compute_presence_residual_correlation(
            mat_presence = purrr::chuck(list_slice, "mat_presence")[
              vec_rows,
              vec_taxa,
              drop = FALSE
            ],
            mat_position = mat_position[
              vec_site_index[vec_rows], ,
              drop = FALSE
            ]
          )

        mat_slice[mat_upper]
      }
    ) |>
    base::do.call(what = base::cbind)

  return(res)
}
