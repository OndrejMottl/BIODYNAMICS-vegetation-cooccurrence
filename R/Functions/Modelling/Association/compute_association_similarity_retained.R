#' @title Compute the Similarity of Associations Retained With Lag
#' @description
#' Divides the similarity of each pair of slices by the agreement of the
#' two groups of sites about these slices, and averages it by lag.
#' @param mat_similarity
#' Symmetric matrix, slices x slices, between groups, from
#' [compute_association_slice_similarity()].
#' @param vec_ages
#' Numeric vector. The ages of the slices in years, in matrix order.
#' @return
#' A named numeric vector: the mean retained similarity, with the lags in
#' years (above 0) as names.
#' @details
#' Two groups of sites do not agree fully even about the same slice. The
#' similarity of slices t and u is therefore divided by the square root of
#' the product of their agreements (the diagonal of `mat_similarity`). A
#' value of 1 means no change; chance can give values above 1. An
#' agreement of 0 or below gives `NA` for the pairs of that slice.
#' @seealso [compute_association_change_measures()]
#' @examples
#' \dontrun{
#' compute_association_similarity_retained(
#'   mat_similarity = mat_similarity,
#'   vec_ages = seq(1000, 11000, 1000)
#' )
#' }
#' @export
compute_association_similarity_retained <- function(
  mat_similarity,
  vec_ages
) {
  assertthat::assert_that(
    base::is.matrix(mat_similarity),
    base::is.numeric(mat_similarity),
    base::nrow(mat_similarity) == base::ncol(mat_similarity),
    base::nrow(mat_similarity) >= 2L,
    base::is.numeric(vec_ages),
    base::length(vec_ages) == base::nrow(mat_similarity),
    !base::is.unsorted(vec_ages, strictly = TRUE),
    msg = stringr::str_c(
      "`mat_similarity` must be a square matrix and `vec_ages` its ",
      "increasing ages."
    )
  )

  vec_agreement <-
    base::diag(mat_similarity)

  vec_agreement_valid <-
    dplyr::if_else(
      condition = vec_agreement > 0,
      true = vec_agreement,
      false = NA_real_
    )

  mat_retained <-
    mat_similarity /
    base::sqrt(base::outer(vec_agreement_valid, vec_agreement_valid))

  mat_lag <-
    base::abs(base::outer(vec_ages, vec_ages, FUN = "-"))

  mat_upper <-
    base::upper.tri(mat_retained)

  data_retained <-
    tibble::tibble(
      lag_years = mat_lag[mat_upper],
      retained = mat_retained[mat_upper]
    ) |>
    dplyr::summarise(
      retained = base::mean(.data[["retained"]]),
      .by = "lag_years"
    ) |>
    dplyr::arrange(.data[["lag_years"]])

  res <-
    rlang::set_names(
      dplyr::pull(data_retained, "retained"),
      base::as.character(dplyr::pull(data_retained, "lag_years"))
    )

  return(res)
}
