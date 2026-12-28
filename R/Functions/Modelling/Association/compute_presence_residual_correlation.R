#' @title Compute Fast Stand-In Associations From Presence Data
#' @description
#' Correlates the presence/absence of taxa after removing a quadratic
#' spatial trend. It stands in for the residual correlation of a fitted
#' sjSDM model where thousands of matrices are needed.
#' @param mat_presence
#' Presence/absence matrix, sites x taxa, with named taxa.
#' @param mat_position
#' Numeric matrix with two columns, the position of each site.
#' @return
#' A taxa x taxa correlation matrix. A taxon without variation gives `NA`.
#' @details
#' The stand-in follows the similarity between slices of the fitted
#' models closely, but not the single associations. It must not be used
#' to report associations.
#' @seealso [compute_association_interval_check()]
#' @examples
#' \dontrun{
#' compute_presence_residual_correlation(
#'   mat_presence = mat_presence,
#'   mat_position = mat_position
#' )
#' }
#' @export
compute_presence_residual_correlation <- function(
  mat_presence,
  mat_position
) {
  assertthat::assert_that(
    base::is.matrix(mat_presence),
    !base::is.null(base::colnames(mat_presence)),
    base::all(mat_presence %in% base::c(0, 1)),
    msg = "`mat_presence` must be a presence/absence matrix with taxon names."
  )

  assertthat::assert_that(
    base::is.matrix(mat_position),
    base::is.numeric(mat_position),
    base::ncol(mat_position) == 2L,
    base::nrow(mat_position) == base::nrow(mat_presence),
    base::nrow(mat_position) > 6L,
    msg = stringr::str_c(
      "`mat_position` must have two columns and one row per site, for ",
      "more than 6 sites."
    )
  )

  mat_position_scaled <-
    base::scale(mat_position)

  mat_trend <-
    base::cbind(
      1,
      mat_position_scaled,
      mat_position_scaled^2,
      mat_position_scaled[, 1L] * mat_position_scaled[, 2L]
    )

  mat_residual <-
    base::qr.resid(
      qr = base::qr(mat_trend),
      y = mat_presence * 1
    )

  vec_length <-
    base::sqrt(base::colSums(mat_residual^2))

  vec_length_valid <-
    dplyr::if_else(
      condition = vec_length < 1e-8,
      true = NA_real_,
      false = vec_length
    )

  res <-
    base::crossprod(
      base::sweep(
        x = mat_residual,
        MARGIN = 2L,
        STATS = vec_length_valid,
        FUN = "/"
      )
    )

  base::dimnames(res) <-
    base::list(base::colnames(mat_presence), base::colnames(mat_presence))

  return(res)
}
