#' @title Build Invented Communities Whose Associations Never Change
#' @description
#' Draws presence/absence for all slices of one continent from latent
#' factors and responses to climate that are the same in every slice.
#' @param data_slice_inputs
#' Rows of [load_association_slice_inputs()] of one continent.
#' @param data_coords
#' A data frame with `dataset_name`, `coord_long` and `coord_lat` of all
#' sites.
#' @param seed
#' Integer scalar. The seed of the data set.
#' @param loading_strength,climate_effect
#' Positive numbers. The standard deviations of the loadings and of the
#' responses to climate.
#' @param n_factors
#' Positive integer. The number of latent factors.
#' @param persistence
#' Positive number, in years. The correlation of the values of a site in
#' two slices is `exp(-lag / persistence)`.
#' @param spatial_share
#' Number from 0 to 1. The share of the factor variance that is spatial.
#' @param spatial_range
#' Positive number. The range of the spatial correlation in km.
#' @return
#' A tibble with one row per slice: `continent_id`, `age` and the list
#' column `mat_community`, with the samples and taxa of the real slice.
#' @details
#' Every taxon has exactly as many presences in a slice as in the real
#' data: it is present at the sites with its highest values. The true
#' similarity of the associations of any two slices is 1, so a method that
#' finds change in these data creates it.
#' @seealso [summarise_association_unchanged_check()]
#' @examples
#' \dontrun{
#' build_association_unchanged_communities(
#'   data_slice_inputs = data_slice_inputs,
#'   data_coords = data_coords,
#'   seed = 5101L,
#'   loading_strength = 0.7,
#'   climate_effect = 0.5,
#'   n_factors = 6L,
#'   persistence = 15000,
#'   spatial_share = 0.3,
#'   spatial_range = 500
#' )
#' }
#' @export
build_association_unchanged_communities <- function(
  data_slice_inputs,
  data_coords,
  seed,
  loading_strength,
  climate_effect,
  n_factors,
  persistence,
  spatial_share,
  spatial_range
) {
  vec_required_columns <-
    base::c(
      "continent_id",
      "age",
      "mat_community",
      "mat_abiotic",
      "vec_sites"
    )

  assertthat::assert_that(
    base::is.data.frame(data_slice_inputs) &&
      base::all(
        vec_required_columns %in% base::names(data_slice_inputs)
      ),
    dplyr::n_distinct(dplyr::pull(data_slice_inputs, "continent_id")) == 1L,
    msg = stringr::str_c(
      "`data_slice_inputs` must hold one continent and the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    assertthat::is.number(loading_strength) && loading_strength > 0,
    assertthat::is.number(climate_effect) && climate_effect >= 0,
    assertthat::is.count(n_factors),
    assertthat::is.number(persistence) && persistence > 0,
    assertthat::is.number(spatial_share),
    spatial_share >= 0 && spatial_share <= 1,
    assertthat::is.number(spatial_range) && spatial_range > 0,
    assertthat::is.number(seed) && !base::is.na(seed),
    msg = "The settings of the invented data must be valid single numbers."
  )

  data_slices <-
    dplyr::arrange(data_slice_inputs, .data[["age"]])

  vec_ages <-
    dplyr::pull(data_slices, "age")

  vec_sites_all <-
    dplyr::pull(data_slices, "vec_sites") |>
    base::unlist() |>
    base::unique() |>
    base::sort()

  vec_taxa_all <-
    dplyr::pull(data_slices, "mat_community") |>
    purrr::map(.f = base::colnames) |>
    base::unlist() |>
    base::unique() |>
    base::sort()

  vec_predictors_all <-
    dplyr::pull(data_slices, "mat_abiotic") |>
    purrr::map(.f = base::colnames) |>
    base::unlist() |>
    base::unique() |>
    base::sort()

  n_sites <-
    base::length(vec_sites_all)

  n_slices <-
    base::length(vec_ages)

  data_coords_sites <-
    tibble::tibble(dataset_name = vec_sites_all) |>
    dplyr::left_join(
      data_coords,
      by = dplyr::join_by("dataset_name"),
      relationship = "one-to-one"
    )

  if (
    base::anyNA(dplyr::pull(data_coords_sites, "coord_long"))
  ) {
    cli::cli_abort("A site of a slice has no coordinates.")
  }

  vec_lat <-
    dplyr::pull(data_coords_sites, "coord_lat")

  mat_distance_km <-
    base::cbind(
      dplyr::pull(data_coords_sites, "coord_long") *
        base::cos(base::mean(vec_lat) * base::pi / 180),
      vec_lat
    ) |>
    stats::dist() |>
    base::as.matrix() *
    111

  mat_space_root <-
    base::t(
      base::chol(
        base::exp(-mat_distance_km / spatial_range) +
          base::diag(1e-6, nrow = n_sites)
      )
    )

  mat_time_root <-
    base::t(
      base::chol(
        base::exp(
          -base::abs(base::outer(vec_ages, vec_ages, FUN = "-")) /
            persistence
        )
      )
    )

  res <-
    withr::with_seed(
      seed = seed,
      code = {
        mat_loadings <-
          base::matrix(
            stats::rnorm(
              base::length(vec_taxa_all) * n_factors,
              sd = loading_strength
            ),
            nrow = base::length(vec_taxa_all)
          )

        mat_climate_effects <-
          base::matrix(
            stats::rnorm(
              base::length(vec_taxa_all) *
                base::length(vec_predictors_all),
              sd = climate_effect
            ),
            nrow = base::length(vec_taxa_all),
            dimnames = base::list(NULL, vec_predictors_all)
          )

        # One matrix (sites x slices) per factor and per taxon.
        list_factors <-
          base::seq_len(n_factors) |>
          purrr::map(
            .f = ~ {
              mat_spatial <-
                mat_space_root %*%
                base::matrix(
                  stats::rnorm(n_sites * n_slices),
                  nrow = n_sites
                )

              mat_independent <-
                base::matrix(
                  stats::rnorm(n_sites * n_slices),
                  nrow = n_sites
                )

              (
                base::sqrt(spatial_share) *
                  mat_spatial +
                  base::sqrt(1 - spatial_share) * mat_independent
              ) %*%
                base::t(mat_time_root)
            }
          )

        list_noise <-
          base::seq_along(vec_taxa_all) |>
          purrr::map(
            .f = ~ base::matrix(
              stats::rnorm(n_sites * n_slices),
              nrow = n_sites
            ) %*%
              base::t(mat_time_root)
          )

        data_slices |>
          dplyr::mutate(
            index_slice = dplyr::row_number(),
            mat_community = purrr::pmap(
              .l = base::list(
                .data[["index_slice"]],
                .data[["mat_community"]],
                .data[["mat_abiotic"]],
                .data[["vec_sites"]]
              ),
              .f = ~ {
                index_slice <- ..1

                vec_rows <-
                  base::match(..4, vec_sites_all)

                vec_taxa <-
                  base::match(base::colnames(..2), vec_taxa_all)

                mat_scores <-
                  list_factors |>
                  purrr::map(.f = ~ .x[vec_rows, index_slice]) |>
                  base::do.call(what = base::cbind)

                mat_noise <-
                  list_noise[vec_taxa] |>
                  purrr::map(.f = ~ .x[vec_rows, index_slice]) |>
                  base::do.call(what = base::cbind)

                mat_value <-
                  mat_scores %*%
                  base::t(mat_loadings[vec_taxa, , drop = FALSE]) +
                  ..3 %*%
                  base::t(
                    mat_climate_effects[
                      vec_taxa,
                      base::colnames(..3),
                      drop = FALSE
                    ]
                  ) +
                  mat_noise

                mat_rank <-
                  base::seq_len(base::ncol(mat_value)) |>
                  purrr::map(
                    .f = ~ base::rank(
                      -mat_value[, .x],
                      ties.method = "first"
                    )
                  ) |>
                  base::do.call(what = base::cbind)

                mat_presence <-
                  base::sweep(
                    x = mat_rank,
                    MARGIN = 2L,
                    STATS = base::colSums(..2 > 0),
                    FUN = "<="
                  ) *
                  1L

                base::dimnames(mat_presence) <-
                  base::dimnames(..2)

                mat_presence
              }
            )
          ) |>
          dplyr::select("continent_id", "age", "mat_community")
      }
    )

  return(res)
}
