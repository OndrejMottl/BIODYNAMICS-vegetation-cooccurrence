#' @title Compute the Residual Correlation Matrix of an sjSDM Model
#' @description
#' Computes the taxon x taxon residual (biotic) correlation matrix of a
#' fitted `{sjSDM}` model from its stored `sigma` element and names its
#' rows and columns with the model taxa.
#' @param mod_sjsdm
#' A fitted model of class `sjSDM` with a numeric matrix `sigma` (taxa x
#' latent dimensions) and a character vector `species` with one unique
#' name per row of `sigma`.
#' @return
#' A symmetric numeric matrix with one row and one column per taxon, in
#' the order of `species`, with a unit diagonal and values in -1 to 1.
#' @details
#' The residual covariance of an sjSDM model is
#' `sigma \%*\% t(sigma) + I`, and the matrix returned is its correlation
#' form, `stats::cov2cor()`. This is the matrix [sjSDM::getCor()] returns,
#' up to the single-precision rounding of the Python back end (about
#' 1e-7), but it needs no Python session, because `getCor()` rebuilds the
#' torch model first. The result is made exactly symmetric with an exact
#' unit diagonal, so that rounding does not break downstream checks.
#' @seealso [sjSDM::getCor()]
#' @examples
#' \dontrun{
#' mod_sjsdm <-
#'   targets::tar_read_raw(
#'     name = "mod_jsdm_selected_genus",
#'     store = path_store
#'   )
#' compute_sjsdm_residual_correlation(mod_sjsdm = mod_sjsdm)
#' }
#' @export
compute_sjsdm_residual_correlation <- function(mod_sjsdm) {
  assertthat::assert_that(
    base::inherits(mod_sjsdm, "sjSDM"),
    msg = "`mod_sjsdm` must be a fitted model of class 'sjSDM'."
  )

  assertthat::assert_that(
    base::all(base::c("sigma", "species") %in% base::names(mod_sjsdm)),
    msg = "`mod_sjsdm` must contain the elements 'sigma' and 'species'."
  )

  mat_sigma <-
    purrr::chuck(mod_sjsdm, "sigma")

  vec_species <-
    purrr::chuck(mod_sjsdm, "species")

  assertthat::assert_that(
    base::is.matrix(mat_sigma) &&
      base::is.numeric(mat_sigma) &&
      base::nrow(mat_sigma) > 0L &&
      !base::anyNA(mat_sigma),
    msg = stringr::str_c(
      "The `sigma` of `mod_sjsdm` must be a non-empty numeric matrix ",
      "without NA."
    )
  )

  assertthat::assert_that(
    base::is.character(vec_species) &&
      !base::anyNA(vec_species) &&
      base::anyDuplicated(vec_species) == 0L,
    msg = stringr::str_c(
      "The `species` of `mod_sjsdm` must be unique character names ",
      "without NA."
    )
  )

  if (
    base::length(vec_species) != base::nrow(mat_sigma)
  ) {
    cli::cli_abort(
      c(
        "The model has {base::length(vec_species)} taxon names but
        {base::nrow(mat_sigma)} rows of `sigma`.",
        "i" = "Each row of `sigma` must belong to one named taxon."
      )
    )
  }

  mat_covariance <-
    mat_sigma %*% base::t(mat_sigma) +
    base::diag(base::nrow(mat_sigma))

  mat_correlation_raw <-
    stats::cov2cor(mat_covariance)

  # Average with the transpose and fix the diagonal so that floating-point
  #   rounding never breaks exact symmetry checks downstream.
  mat_correlation_symmetric <-
    (mat_correlation_raw + base::t(mat_correlation_raw)) / 2

  vec_diagonal_index <-
    base::seq_len(base::nrow(mat_correlation_symmetric))

  mat_correlation_unit_diagonal <-
    base::replace(
      x = mat_correlation_symmetric,
      list = base::cbind(vec_diagonal_index, vec_diagonal_index),
      values = 1
    )

  res <-
    base::matrix(
      data = mat_correlation_unit_diagonal,
      nrow = base::length(vec_species),
      ncol = base::length(vec_species),
      dimnames = base::list(vec_species, vec_species)
    )

  return(res)
}
