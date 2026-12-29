#' @title Find the Taxa With Enough Presences and Absences per Slice
#' @description
#' Counts presences and absences of every taxon at selected sites, and
#' flags the taxa with enough of both in each slice.
#' @param list_slices
#' List with one element per slice, each a list with `mat_presence` (sites
#' of the slice x all taxa) and `vec_site_index` (the elements of
#' `vec_flag_sites` these sites belong to).
#' @param vec_flag_sites
#' Logical vector, one element per site: the sites to use.
#' @param min_n_minority
#' Positive number. The smallest number of presences and of absences
#' (default 5).
#' @return
#' A logical matrix, taxa x slices, as used by
#' [compute_presence_slice_matrix()].
#' @seealso [compute_presence_slice_matrix()]
#' @examples
#' \dontrun{
#' compute_presence_taxon_flags(
#'   list_slices = list_slices,
#'   vec_flag_sites = vec_flag_sites
#' )
#' }
#' @export
compute_presence_taxon_flags <- function(
  list_slices,
  vec_flag_sites,
  min_n_minority = 5
) {
  assertthat::assert_that(
    base::is.list(list_slices),
    base::length(list_slices) > 0L,
    msg = "`list_slices` must be a list with one element per slice."
  )

  assertthat::assert_that(
    base::is.logical(vec_flag_sites),
    !base::anyNA(vec_flag_sites),
    msg = "`vec_flag_sites` must be TRUE or FALSE for every site."
  )

  assertthat::assert_that(
    assertthat::is.number(min_n_minority) && min_n_minority > 0,
    msg = "`min_n_minority` must be one positive number."
  )

  res <-
    list_slices |>
    purrr::map(
      .f = ~ {
        mat_selected <-
          purrr::chuck(.x, "mat_presence")[
            vec_flag_sites[purrr::chuck(.x, "vec_site_index")], ,
            drop = FALSE
          ]

        vec_n_presences <-
          base::colSums(mat_selected)

        base::pmin(
          vec_n_presences,
          base::nrow(mat_selected) - vec_n_presences
        ) >=
          min_n_minority
      }
    ) |>
    base::do.call(what = base::cbind)

  return(res)
}
