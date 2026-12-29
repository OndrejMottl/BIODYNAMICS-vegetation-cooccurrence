#' @title Build Invented Presence Data for a Series of Slices
#' @description
#' Draws presence/absence of taxa at sites through time from latent
#' factors with given loadings, so that the associations between taxa are
#' known.
#' @param array_loadings
#' Numeric array, slices x taxa x factors: the loadings.
#' @param mat_prevalence
#' Numeric matrix, taxa x slices: the expected share of sites with the
#' taxon, between 0 and 1.
#' @param vec_ages
#' Numeric vector. The ages of the slices in years.
#' @param persistence
#' Positive number, in years. The correlation of the values of a site in
#' two slices is `exp(-lag / persistence)`.
#' @param n_sites
#' Positive integer. The number of sites.
#' @param mat_position
#' `NULL` (default) for sites without spatial structure, or a matrix with
#' the position of each site in degrees (longitude already multiplied by
#' the cosine of the latitude).
#' @param spatial_share
#' Number from 0 to 1. The share of the factor variance that is spatial.
#' Default 0; needs `mat_position` when above 0.
#' @param spatial_range
#' Positive number. The range of the spatial correlation in km (default
#' 500).
#' @return
#' A list with one presence/absence matrix (sites x taxa) per slice.
#' @details
#' A taxon is present where its value, factors plus independent noise of
#' variance 1, exceeds the threshold that gives its prevalence. The
#' function uses the current random-number state; the caller sets the
#' seed.
#' @seealso [build_association_interval_check_world()]
#' @examples
#' \dontrun{
#' withr::with_seed(
#'   900723,
#'   build_invented_presence_slices(
#'     array_loadings = array_loadings,
#'     mat_prevalence = mat_prevalence,
#'     vec_ages = c(1000, 2000),
#'     persistence = 15000,
#'     n_sites = 100
#'   )
#' )
#' }
#' @export
build_invented_presence_slices <- function(
  array_loadings,
  mat_prevalence,
  vec_ages,
  persistence,
  n_sites,
  mat_position = NULL,
  spatial_share = 0,
  spatial_range = 500
) {
  n_slices <-
    base::length(vec_ages)

  n_taxa <-
    base::nrow(mat_prevalence)

  assertthat::assert_that(
    base::length(base::dim(array_loadings)) == 3L,
    base::is.matrix(mat_prevalence),
    base::all(
      base::dim(array_loadings)[1:2] == base::c(n_slices, n_taxa)
    ),
    base::ncol(mat_prevalence) == n_slices,
    base::all(mat_prevalence >= 0 & mat_prevalence <= 1),
    msg = stringr::str_c(
      "`array_loadings` (slices x taxa x factors) and `mat_prevalence` ",
      "(taxa x slices) must fit `vec_ages`."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(persistence) && persistence > 0,
    assertthat::is.count(n_sites),
    assertthat::is.number(spatial_range) && spatial_range > 0,
    msg = "`persistence`, `n_sites` and `spatial_range` must be positive."
  )

  assertthat::assert_that(
    assertthat::is.number(spatial_share),
    spatial_share >= 0 && spatial_share <= 1,
    spatial_share == 0 ||
      (base::is.matrix(mat_position) &&
        base::nrow(mat_position) == n_sites),
    msg = stringr::str_c(
      "`spatial_share` must lie between 0 and 1 and needs one position ",
      "per site when above 0."
    )
  )

  n_factors <-
    base::dim(array_loadings)[[3L]]

  # The small values on the diagonals keep the factorisations stable.
  mat_time_factor <-
    base::exp(
      -base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) / persistence
    ) +
    base::diag(1e-8, nrow = n_slices)

  mat_time_root <-
    base::t(base::chol(mat_time_factor))

  mat_space_root <-
    if (
      spatial_share > 0
    ) {
      mat_distance_km <-
        base::as.matrix(stats::dist(mat_position)) * 111

      base::t(
        base::chol(
          base::exp(-mat_distance_km / spatial_range) +
            base::diag(1e-6, nrow = n_sites)
        )
      )
    } else {
      NULL
    }

  # One matrix (sites x slices) per factor.
  list_factors <-
    base::seq_len(n_factors) |>
    purrr::map(
      .f = ~ {
        mat_independent <-
          base::matrix(stats::rnorm(n_sites * n_slices), nrow = n_sites)

        mat_score <-
          if (
            base::is.null(mat_space_root)
          ) {
            mat_independent
          } else {
            mat_spatial <-
              mat_space_root %*%
              base::matrix(
                stats::rnorm(n_sites * n_slices),
                nrow = n_sites
              )

            base::sqrt(spatial_share) *
              mat_spatial +
              base::sqrt(1 - spatial_share) * mat_independent
          }

        mat_score %*% base::t(mat_time_root)
      }
    )

  array_noise <-
    base::array(
      data = stats::rnorm(n_sites * n_slices * n_taxa),
      dim = base::c(n_sites, n_slices, n_taxa)
    )

  # One matrix (sites x slices) per taxon.
  list_noise <-
    base::seq_len(n_taxa) |>
    purrr::map(
      .f = ~ base::matrix(array_noise[, , .x], nrow = n_sites) %*%
        base::t(mat_time_root)
    )

  res <-
    base::seq_len(n_slices) |>
    purrr::map(
      .f = ~ {
        index_slice <- .x

        mat_scores_slice <-
          list_factors |>
          purrr::map(.f = ~ .x[, index_slice]) |>
          base::do.call(what = base::cbind)

        mat_noise_slice <-
          list_noise |>
          purrr::map(.f = ~ .x[, index_slice]) |>
          base::do.call(what = base::cbind)

        mat_loadings_slice <-
          base::matrix(array_loadings[index_slice, , ], nrow = n_taxa)

        mat_value <-
          mat_scores_slice %*%
          base::t(mat_loadings_slice) +
          mat_noise_slice

        vec_threshold <-
          base::sqrt(base::rowSums(mat_loadings_slice^2) + 1) *
          stats::qnorm(1 - mat_prevalence[, index_slice])

        mat_presence <-
          base::sweep(
            x = mat_value,
            MARGIN = 2L,
            STATS = vec_threshold,
            FUN = ">"
          ) *
          1

        base::dimnames(mat_presence) <-
          base::list(NULL, base::rownames(mat_prevalence))

        mat_presence
      }
    )

  return(res)
}
