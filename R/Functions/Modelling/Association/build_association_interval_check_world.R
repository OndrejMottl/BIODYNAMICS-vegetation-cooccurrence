#' @title Build One Invented World With a Known Speed of Change
#' @description
#' Draws associations that change at a known rate, presence data at the
#' real sites and slices, and the true associations from two very large
#' independent sets of sites.
#' @param list_presence_slices
#' The list from [prepare_association_presence_slices()].
#' @param seed
#' Integer scalar. The seed of the world.
#' @param change_rate
#' Non-negative number. The programmed loss of similarity per kyr.
#' @param loading_floor
#' Number from 0 to below 1. The share of the loadings that never
#' changes, so that the similarity levels off (default 0).
#' @param spatial_share,spatial_range,persistence
#' Passed to [build_invented_presence_slices()] for the real sites.
#' @param loading_strength
#' Positive number. The standard deviation of the loadings.
#' @param n_factors
#' Positive integer. The number of latent factors.
#' @param n_sites_truth
#' Positive integer. The number of sites of each large set.
#' @return
#' A list with `list_slices` (as in `list_presence_slices`, with invented
#' presences) and `mat_truth_1` and `mat_truth_2` (associations of the two
#' large sets, pairs of taxa x slices).
#' @details
#' The large sets have no spatial structure and random positions, so that
#' their associations reflect the loadings only.
#' @seealso [compute_association_interval_check()]
#' @examples
#' \dontrun{
#' build_association_interval_check_world(
#'   list_presence_slices = list_presence_slices,
#'   seed = 1001L,
#'   change_rate = 0.07,
#'   spatial_share = 0.3,
#'   spatial_range = 500,
#'   persistence = 15000,
#'   loading_strength = 0.7,
#'   n_factors = 6L,
#'   n_sites_truth = 6000L
#' )
#' }
#' @export
build_association_interval_check_world <- function(
  list_presence_slices,
  seed,
  change_rate,
  loading_floor = 0,
  spatial_share,
  spatial_range,
  persistence,
  loading_strength,
  n_factors,
  n_sites_truth
) {
  vec_required_elements <-
    base::c("vec_ages", "list_slices", "mat_position", "mat_position_flat")

  assertthat::assert_that(
    base::is.list(list_presence_slices) &&
      base::all(
        vec_required_elements %in% base::names(list_presence_slices)
      ),
    msg = stringr::str_c(
      "`list_presence_slices` must hold ",
      stringr::str_c(vec_required_elements, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(change_rate) && change_rate >= 0,
    assertthat::is.number(loading_floor),
    loading_floor >= 0 && loading_floor < 1,
    assertthat::is.number(loading_strength) && loading_strength > 0,
    assertthat::is.count(n_factors),
    assertthat::is.count(n_sites_truth),
    assertthat::is.number(seed) && !base::is.na(seed),
    msg = stringr::str_c(
      "`change_rate`, `loading_floor`, `loading_strength`, `n_factors`, ",
      "`n_sites_truth` and `seed` must be valid single numbers."
    )
  )

  vec_ages <-
    purrr::chuck(list_presence_slices, "vec_ages")

  list_slices <-
    purrr::chuck(list_presence_slices, "list_slices")

  mat_prevalence <-
    list_slices |>
    purrr::map(
      .f = ~ base::colMeans(purrr::chuck(.x, "mat_presence"))
    ) |>
    base::do.call(what = base::cbind)

  n_slices <-
    base::length(vec_ages)

  n_taxa <-
    base::nrow(mat_prevalence)

  # Products of two loadings change at twice the rate of one loading, so
  #   each loading gets half of the rate.
  mat_loading_correlation <-
    loading_floor +
    (1 - loading_floor) *
      base::exp(
        -change_rate *
          base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) /
          1000 /
          2
      ) +
    base::diag(1e-8, nrow = n_slices)

  mat_loading_root <-
    base::t(base::chol(mat_loading_correlation))

  mat_flag_taxa_truth <-
    mat_prevalence > 0 & mat_prevalence < 1

  res <-
    withr::with_seed(
      seed = seed,
      code = {
        array_loadings <-
          base::seq_len(n_factors) |>
          purrr::map(
            .f = ~ loading_strength *
              (mat_loading_root %*%
                base::matrix(
                  stats::rnorm(n_slices * n_taxa),
                  nrow = n_slices
                ))
          ) |>
          base::unlist() |>
          base::array(dim = base::c(n_slices, n_taxa, n_factors))

        list_presence_all_sites <-
          build_invented_presence_slices(
            array_loadings = array_loadings,
            mat_prevalence = mat_prevalence,
            vec_ages = vec_ages,
            persistence = persistence,
            n_sites = base::nrow(
              purrr::chuck(list_presence_slices, "mat_position")
            ),
            mat_position = purrr::chuck(
              list_presence_slices,
              "mat_position_flat"
            ),
            spatial_share = spatial_share,
            spatial_range = spatial_range
          )

        list_truth <-
          base::c(mat_truth_1 = 1L, mat_truth_2 = 2L) |>
          purrr::map(
            .f = ~ {
              mat_position_truth <-
                base::cbind(
                  stats::rnorm(n_sites_truth),
                  stats::rnorm(n_sites_truth)
                )

              list_slices_truth <-
                build_invented_presence_slices(
                  array_loadings = array_loadings,
                  mat_prevalence = mat_prevalence,
                  vec_ages = vec_ages,
                  persistence = persistence,
                  n_sites = n_sites_truth
                ) |>
                purrr::map(
                  .f = ~ base::list(
                    mat_presence = .x,
                    vec_site_index = base::seq_len(n_sites_truth)
                  )
                )

              compute_presence_slice_matrix(
                list_slices = list_slices_truth,
                mat_position = mat_position_truth,
                vec_flag_sites = base::rep(TRUE, times = n_sites_truth),
                mat_flag_taxa = mat_flag_taxa_truth
              )
            }
          )

        list_slices_invented <-
          purrr::map2(
            .x = list_slices,
            .y = list_presence_all_sites,
            .f = ~ {
              vec_site_index <-
                purrr::chuck(.x, "vec_site_index")

              base::list(
                mat_presence = .y[vec_site_index, , drop = FALSE],
                vec_site_index = vec_site_index
              )
            }
          )

        base::c(
          base::list(list_slices = list_slices_invented),
          list_truth
        )
      }
    )

  return(res)
}
