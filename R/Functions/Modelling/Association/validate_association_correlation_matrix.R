#' @title Validate a Named Association Correlation Matrix
#' @description
#' Checks that an object is a taxon x taxon correlation matrix that the
#' association-similarity functions can compare, and aborts otherwise.
#' @param mat_correlation
#' The object to check.
#' @param arg_name
#' Character scalar. The argument name used in the error message.
#' @return
#' `mat_correlation`, invisibly, when it is a square numeric matrix
#' without NA, with at least two rows, unique non-missing row names, and
#' column names identical to its row names.
#' @details
#' Symmetry is not checked, because the stored matrices are symmetric by
#' construction ([compute_sjsdm_residual_correlation()]); only the
#' upper triangle is used by the similarity functions.
#' @seealso [compute_association_similarity()]
#' @examples
#' \dontrun{
#' validate_association_correlation_matrix(
#'   mat_correlation = mat_europe_500,
#'   arg_name = "mat_correlation_1"
#' )
#' }
#' @export
validate_association_correlation_matrix <- function(
  mat_correlation,
  arg_name = "mat_correlation"
) {
  assertthat::assert_that(
    base::is.character(arg_name) &&
      base::length(arg_name) == 1L &&
      !base::is.na(arg_name),
    msg = "`arg_name` must be one character string."
  )

  assertthat::assert_that(
    base::is.matrix(mat_correlation) && base::is.numeric(mat_correlation),
    msg = stringr::str_glue("`{arg_name}` must be a numeric matrix.")
  )

  assertthat::assert_that(
    base::nrow(mat_correlation) == base::ncol(mat_correlation),
    msg = stringr::str_glue("`{arg_name}` must be a square matrix.")
  )

  assertthat::assert_that(
    base::nrow(mat_correlation) >= 2L,
    msg = stringr::str_glue("`{arg_name}` must hold at least two taxa.")
  )

  vec_row_names <-
    base::rownames(mat_correlation)

  assertthat::assert_that(
    !base::is.null(vec_row_names) &&
      !base::anyNA(vec_row_names) &&
      base::identical(vec_row_names, base::colnames(mat_correlation)),
    msg = stringr::str_glue(
      "`{arg_name}` must have row names, identical to its column names."
    )
  )

  assertthat::assert_that(
    base::anyDuplicated(vec_row_names) == 0L,
    msg = stringr::str_glue("The taxon names of `{arg_name}` must be unique.")
  )

  assertthat::assert_that(
    !base::anyNA(mat_correlation),
    msg = stringr::str_glue("`{arg_name}` must not contain NA.")
  )

  res <- mat_correlation

  return(invisible(res))
}
