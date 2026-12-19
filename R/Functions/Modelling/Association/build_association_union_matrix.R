#' @title Place an Association Matrix on a Union of Taxa
#' @description
#' Places a taxon x taxon residual correlation matrix on a larger set of
#' taxa (the union of the taxa of two models), in the given order. Every
#' pair that involves a taxon absent from the model is set to 0, because a
#' taxon absent from a model has no association structure there.
#' @param mat_correlation
#' A square numeric matrix without NA, with identical, unique row and
#' column names (the taxa of one model).
#' @param vec_taxon_names_union
#' A character vector of unique taxon names that contains every taxon of
#' `mat_correlation`. Its order sets the order of the result.
#' @return
#' A symmetric numeric matrix with one row and one column per element of
#' `vec_taxon_names_union`, named in that order. Pairs of taxa present in
#' `mat_correlation` keep their value; every other off-diagonal element is
#' 0; the diagonal is 1.
#' @details
#' This is the matrix used by the `union_zero` similarity of
#' [compute_association_similarity()]: the zeros carry the turnover of
#' taxa between two models into the comparison.
#' @seealso [compute_association_similarity()]
#' @examples
#' \dontrun{
#' build_association_union_matrix(
#'   mat_correlation = mat_europe_500,
#'   vec_taxon_names_union = base::c("Abies", "Alnus", "Betula")
#' )
#' }
#' @export
build_association_union_matrix <- function(
  mat_correlation,
  vec_taxon_names_union
) {
  validate_association_correlation_matrix(
    mat_correlation = mat_correlation,
    arg_name = "mat_correlation"
  )

  assertthat::assert_that(
    base::is.character(vec_taxon_names_union) &&
      !base::anyNA(vec_taxon_names_union),
    msg = "`vec_taxon_names_union` must be a character vector without NA."
  )

  assertthat::assert_that(
    base::anyDuplicated(vec_taxon_names_union) == 0L,
    msg = "`vec_taxon_names_union` must hold unique taxon names."
  )

  vec_taxon_names_model <-
    base::rownames(mat_correlation)

  assertthat::assert_that(
    base::all(vec_taxon_names_model %in% vec_taxon_names_union),
    msg = stringr::str_c(
      "`vec_taxon_names_union` must contain every taxon of ",
      "`mat_correlation`."
    )
  )

  n_taxa_union <-
    base::length(vec_taxon_names_union)

  mat_union_empty <-
    base::matrix(
      data = 0,
      nrow = n_taxa_union,
      ncol = n_taxa_union,
      dimnames = base::list(vec_taxon_names_union, vec_taxon_names_union)
    )

  mat_union_filled <-
    base::replace(
      x = mat_union_empty,
      list = base::cbind(
        base::rep(
          base::match(vec_taxon_names_model, vec_taxon_names_union),
          times = base::length(vec_taxon_names_model)
        ),
        base::rep(
          base::match(vec_taxon_names_model, vec_taxon_names_union),
          each = base::length(vec_taxon_names_model)
        )
      ),
      values = base::as.vector(mat_correlation)
    )

  vec_diagonal_index <-
    base::seq_len(n_taxa_union)

  res <-
    base::replace(
      x = mat_union_filled,
      list = base::cbind(vec_diagonal_index, vec_diagonal_index),
      values = 1
    )

  return(res)
}
