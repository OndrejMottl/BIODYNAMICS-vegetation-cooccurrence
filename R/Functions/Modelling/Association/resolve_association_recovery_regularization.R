#' @title Resolve the Regularisation of an Association Recovery Refit
#' @description
#' Returns the regularisation selection a recovery refit uses: the
#' production selection with the covariance penalty (`lambda_cov`) and its
#' elastic-net mixing (`alpha_cov`) replaced by those of a recovery
#' variant, or the production selection unchanged for a pass-through
#' control.
#' @param data_selection
#' The one-row regularisation selection of the production model, with at
#' least `candidate_id`, `alpha_cov`, `lambda_cov` and
#' `regularization_source`.
#' @param regularization_variant
#' Character scalar, the name of the recovery variant (for example
#' `"ridge"`).
#' @param lambda_cov
#' Numeric scalar, the covariance penalty of the variant (at least 0), or
#' `NA` to keep the production selection. Default `NA_real_`.
#' @param alpha_cov
#' Numeric scalar between 0 and 1, the elastic-net mixing of the
#' covariance penalty of the variant, or `NA` to keep the production
#' selection. Default `NA_real_`.
#' @return
#' A one-row tibble with the columns of `data_selection`. When
#' `lambda_cov` and `alpha_cov` are given, they replace the production
#' values, `candidate_id` becomes `recovery_<regularization_variant>` and
#' `regularization_source` becomes `"recovery_override"`; every other
#' column is kept. When both are `NA`, `data_selection` is returned
#' unchanged.
#' @details
#' In `sjSDM::bioticStruct()` the L1 weight of the covariance penalty is
#' `(1 - alpha_cov) * lambda_cov` and the L2 weight is
#' `alpha_cov * lambda_cov`, so `alpha_cov = 1` is a pure ridge penalty
#' and `alpha_cov = 0` a pure lasso penalty. Giving only one of
#' `lambda_cov` and `alpha_cov` aborts, because a variant must state both.
#' @seealso [fit_association_recovery_model()],
#'   [build_association_recovery_design()]
#' @examples
#' resolve_association_recovery_regularization(
#'   data_selection = tibble::tibble(
#'     candidate_id = "candidate_008",
#'     alpha_cov = 0.5,
#'     lambda_cov = 0.1,
#'     regularization_source = "unit_cv"
#'   ),
#'   regularization_variant = "ridge",
#'   lambda_cov = 0.1,
#'   alpha_cov = 1
#' )
#' @export
resolve_association_recovery_regularization <- function(
  data_selection,
  regularization_variant,
  lambda_cov = NA_real_,
  alpha_cov = NA_real_
) {
  vec_selection_columns <-
    base::c("candidate_id", "alpha_cov", "lambda_cov", "regularization_source")

  assertthat::assert_that(
    base::is.data.frame(data_selection) &&
      base::nrow(data_selection) == 1L &&
      base::all(vec_selection_columns %in% base::names(data_selection)),
    msg = stringr::str_c(
      "`data_selection` must be one row with the columns ",
      stringr::str_c(vec_selection_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.character(regularization_variant) &&
      base::length(regularization_variant) == 1L &&
      !base::is.na(regularization_variant) &&
      base::nzchar(regularization_variant),
    msg = "`regularization_variant` must be one non-empty string."
  )

  assertthat::assert_that(
    base::is.numeric(lambda_cov) || base::all(base::is.na(lambda_cov)),
    base::is.numeric(alpha_cov) || base::all(base::is.na(alpha_cov)),
    base::length(lambda_cov) == 1L,
    base::length(alpha_cov) == 1L,
    msg = "`lambda_cov` and `alpha_cov` must each be one number or NA."
  )

  if (
    base::is.na(lambda_cov) && base::is.na(alpha_cov)
  ) {
    return(data_selection)
  }

  assertthat::assert_that(
    !base::is.na(lambda_cov) && !base::is.na(alpha_cov),
    msg = stringr::str_c(
      "A recovery variant must give both `lambda_cov` and `alpha_cov`, ",
      "or neither for a pass-through control."
    )
  )

  assertthat::assert_that(
    base::is.finite(lambda_cov) && lambda_cov >= 0,
    msg = "`lambda_cov` must be a finite number of at least 0."
  )

  assertthat::assert_that(
    base::is.finite(alpha_cov) && alpha_cov >= 0 && alpha_cov <= 1,
    msg = "`alpha_cov` must be a number between 0 and 1."
  )

  # Scalars named apart from the columns they replace, because inside
  #   dplyr::mutate() a column name would mask the argument of the same
  #   name.
  candidate_id_variant <-
    stringr::str_c("recovery_", regularization_variant)

  alpha_cov_variant <-
    base::as.numeric(alpha_cov)

  lambda_cov_variant <-
    base::as.numeric(lambda_cov)

  res <-
    data_selection |>
    tibble::as_tibble() |>
    dplyr::mutate(
      candidate_id = candidate_id_variant,
      alpha_cov = alpha_cov_variant,
      lambda_cov = lambda_cov_variant,
      regularization_source = "recovery_override"
    )

  return(res)
}
