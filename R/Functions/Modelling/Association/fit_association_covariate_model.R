#' @title Fit the Covariate Model of Association Similarity
#' @description
#' Fits a linear regression of the similarity of model pairs on
#' log(separation), log(site count of the sparser model) and log(shared
#' taxa), optionally with the turnover share and further pair covariates.
#' @param data_pairs
#' A data frame with the columns `similarity`, `separation`,
#' `n_sites_min` and `n_shared_taxa`, `turnover_share` when
#' `flag_turnover_share = TRUE`, and every column in `vec_extra_terms`.
#' Rows with a missing similarity are ignored.
#' @param flag_turnover_share
#' Logical scalar. If `TRUE`, `turnover_share` is added as a covariate
#' (used for the `union_zero` similarity, which includes turnover).
#' @param vec_extra_terms
#' Character vector of further column names added as covariates (for
#' example `covariance_penalty_class`). An extra term that takes a single
#' value in the data is left out of the model and reported as
#' `"constant_in_data"`.
#' @param min_separation
#' Non-negative numeric scalar. Only pairs with
#' `separation >= min_separation` enter the model. Separations must be
#' positive.
#' @return
#' A tibble with one row per model coefficient and per left-out term and
#' the columns `term`, `estimate`, `std_error`, `p_value`, `lwr_95` and
#' `upr_95` (ordinary least-squares 95 % interval), `term_status`
#' (`"estimated"` or `"constant_in_data"`), `r_squared` and `n_pairs`.
#' @details
#' Pairs that share a model are not independent, so the ordinary
#' least-squares standard errors, intervals and p-values are too narrow;
#' use [compute_association_bootstrap()] over models for intervals.
#' @seealso [compute_association_bootstrap()]
#' @examples
#' \dontrun{
#' fit_association_covariate_model(
#'   data_pairs = data_pairs_union_zero,
#'   flag_turnover_share = TRUE
#' )
#' }
#' @export
fit_association_covariate_model <- function(
  data_pairs,
  flag_turnover_share = FALSE,
  vec_extra_terms = base::character(),
  min_separation = 0
) {
  assertthat::assert_that(
    base::is.data.frame(data_pairs),
    msg = "`data_pairs` must be a data frame."
  )

  assertthat::assert_that(
    base::is.logical(flag_turnover_share) &&
      base::length(flag_turnover_share) == 1L &&
      !base::is.na(flag_turnover_share),
    msg = "`flag_turnover_share` must be TRUE or FALSE."
  )

  assertthat::assert_that(
    base::is.character(vec_extra_terms),
    msg = "`vec_extra_terms` must be a character vector."
  )

  assertthat::assert_that(
    base::is.numeric(min_separation) &&
      base::length(min_separation) == 1L &&
      !base::is.na(min_separation) &&
      min_separation >= 0,
    msg = "`min_separation` must be one non-negative number."
  )

  vec_base_terms <-
    base::c("log(separation)", "log(n_sites_min)", "log(n_shared_taxa)")

  vec_required_columns <-
    base::c(
      "similarity",
      "separation",
      "n_sites_min",
      "n_shared_taxa",
      if (
        flag_turnover_share
      ) {
        "turnover_share"
      },
      vec_extra_terms
    )

  vec_missing_columns <-
    base::setdiff(vec_required_columns, base::colnames(data_pairs))

  assertthat::assert_that(
    base::length(vec_missing_columns) == 0L,
    msg = stringr::str_glue(
      "`data_pairs` lacks the columns: ",
      "{stringr::str_c(vec_missing_columns, collapse = ', ')}."
    )
  )

  data_model <-
    data_pairs |>
    dplyr::filter(
      !base::is.na(.data[["similarity"]]),
      .data[["separation"]] >= min_separation
    )

  assertthat::assert_that(
    base::all(dplyr::pull(data_model, "separation") > 0),
    base::all(dplyr::pull(data_model, "n_sites_min") > 0),
    base::all(dplyr::pull(data_model, "n_shared_taxa") > 0),
    msg = stringr::str_c(
      "Separations, site counts and shared taxa must be positive, because ",
      "they enter the model on the log scale."
    )
  )

  # An extra term with one value only would make the design matrix
  #   singular (or a factor with one level), so it is left out and reported.
  vec_extra_terms_constant <-
    vec_extra_terms |>
    purrr::keep(
      .p = ~ dplyr::n_distinct(dplyr::pull(data_model, .x)) < 2L
    )

  vec_terms_model <-
    base::c(
      vec_base_terms,
      if (
        flag_turnover_share
      ) {
        "turnover_share"
      },
      base::setdiff(vec_extra_terms, vec_extra_terms_constant)
    )

  formula_model <-
    stats::reformulate(
      termlabels = vec_terms_model,
      response = "similarity"
    )

  mod_covariates <-
    stats::lm(
      formula = formula_model,
      data = data_model
    )

  mat_coefficients <-
    stats::coef(base::summary(mod_covariates))

  mat_interval <-
    stats::confint(mod_covariates, level = 0.95)

  value_r_squared <-
    base::summary(mod_covariates)[["r.squared"]]

  data_estimated <-
    tibble::tibble(
      term = base::rownames(mat_coefficients),
      estimate = base::unname(mat_coefficients[, "Estimate"]),
      std_error = base::unname(mat_coefficients[, "Std. Error"]),
      p_value = base::unname(mat_coefficients[, "Pr(>|t|)"]),
      lwr_95 = base::unname(mat_interval[base::rownames(mat_coefficients), 1]),
      upr_95 = base::unname(mat_interval[base::rownames(mat_coefficients), 2]),
      term_status = "estimated"
    )

  data_constant <-
    tibble::tibble(
      term = vec_extra_terms_constant,
      estimate = NA_real_,
      std_error = NA_real_,
      p_value = NA_real_,
      lwr_95 = NA_real_,
      upr_95 = NA_real_,
      term_status = base::rep(
        "constant_in_data",
        base::length(vec_extra_terms_constant)
      )
    )

  res <-
    dplyr::bind_rows(data_estimated, data_constant) |>
    dplyr::mutate(
      r_squared = value_r_squared,
      n_pairs = base::nrow(data_model)
    )

  return(res)
}
