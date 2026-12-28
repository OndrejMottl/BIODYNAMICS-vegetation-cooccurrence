#' @title Summarise the Change of Associations for Each Continent
#' @description
#' Computes the measures of change of every continent from the refits on
#' groups of sites, with intervals from the regions left out, and the
#' difference between two continents.
#' @param data_records
#' Refit records of one split type from
#' [fit_association_site_group_model()], with the columns `continent_id`,
#' `age`, `division`, `site_group`, `region_left_out`,
#' `mat_residual_correlation` and `vec_n_minority`.
#' @param lag_retained,min_lag,age_boundary
#' Passed to [compute_association_change_measures()].
#' @param min_n_minority
#' Passed to [build_association_slice_matrix()] (default 5).
#' @param method
#' Passed to [compute_association_slice_similarity()].
#' @param vec_continents_difference
#' Two continents; the second is subtracted from the first. Default
#' Europe minus North America.
#' @return
#' A list with
#' - `change`: one row per continent (and `difference`) and measure, with
#'   intervals where regions were left out;
#' - `retained`: similarity retained by lag, with intervals;
#' - `pairs`: the similarity of every pair of slices between and within
#'   groups, with the numbers of shared taxa;
#' - `left_out`: the measures without each region.
#' @details
#' Without refits that leave a region out, the intervals are `NA`.
#' @seealso [compute_association_region_jackknife()],
#'   [compute_association_continent_difference()]
#' @examples
#' \dontrun{
#' summarise_association_change(
#'   data_records = data_records,
#'   lag_retained = 5000,
#'   min_lag = 2000,
#'   age_boundary = 6000
#' )
#' }
#' @export
summarise_association_change <- function(
  data_records,
  lag_retained,
  min_lag,
  age_boundary,
  min_n_minority = 5,
  method = "pearson",
  vec_continents_difference = base::c("europe", "america")
) {
  vec_required_columns <-
    base::c(
      "continent_id",
      "age",
      "division",
      "site_group",
      "region_left_out",
      "mat_residual_correlation",
      "vec_n_minority"
    )

  assertthat::assert_that(
    base::is.data.frame(data_records) &&
      base::all(vec_required_columns %in% base::names(data_records)),
    msg = stringr::str_c(
      "`data_records` must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  vec_continents <-
    base::unique(dplyr::pull(data_records, "continent_id"))

  assertthat::assert_that(
    base::length(vec_continents_difference) == 2L,
    base::all(vec_continents_difference %in% vec_continents),
    msg = "`vec_continents_difference` must name two continents of the data."
  )

  vec_ages <-
    base::sort(base::unique(dplyr::pull(data_records, "age")))

  vec_regions <-
    dplyr::pull(data_records, "region_left_out") |>
    base::unique() |>
    base::sort()

  # One matrix of pairs of taxa x slices per continent, division, group
  #   and region left out (0: none). The taxa are those of the whole group.
  data_slice_matrices <-
    data_records |>
    dplyr::mutate(
      region_id = dplyr::coalesce(.data[["region_left_out"]], 0L)
    ) |>
    dplyr::select(-"region_left_out") |>
    tidyr::nest(
      data_slices = -base::c(
        "continent_id",
        "division",
        "site_group",
        "region_id"
      )
    ) |>
    dplyr::arrange(
      .data[["continent_id"]],
      .data[["region_id"]],
      .data[["division"]],
      .data[["site_group"]]
    ) |>
    dplyr::mutate(
      data_reference = .data[["data_slices"]][
        base::match(0L, .data[["region_id"]])
      ],
      .by = base::c("continent_id", "division", "site_group")
    ) |>
    dplyr::mutate(
      vec_taxon_names = base::list(
        .data[["data_reference"]] |>
          purrr::map(
            .f = ~ dplyr::pull(.x, "vec_n_minority") |>
              purrr::map(.f = base::names)
          ) |>
          base::unlist() |>
          base::unique() |>
          base::sort(method = "radix")
      ),
      .by = "continent_id"
    ) |>
    dplyr::mutate(
      mat_slices = purrr::pmap(
        .l = base::list(
          .data[["data_slices"]],
          .data[["data_reference"]],
          .data[["vec_taxon_names"]]
        ),
        .f = ~ build_association_slice_matrix(
          data_records = ..1,
          data_records_reference = ..2,
          vec_taxon_names = ..3,
          min_n_minority = min_n_minority
        )
      )
    ) |>
    dplyr::select(
      "continent_id",
      "region_id",
      "division",
      "site_group",
      "mat_slices"
    )

  data_similarity <-
    data_slice_matrices |>
    dplyr::summarise(
      list_group_1 = base::list(
        .data[["mat_slices"]][.data[["site_group"]] == 1L]
      ),
      list_group_2 = base::list(
        .data[["mat_slices"]][.data[["site_group"]] == 2L]
      ),
      .by = base::c("continent_id", "region_id")
    ) |>
    dplyr::mutate(
      mat_similarity = purrr::map2(
        .x = .data[["list_group_1"]],
        .y = .data[["list_group_2"]],
        .f = ~ compute_association_slice_similarity(
          list_group_1 = .x,
          list_group_2 = .y,
          method = method
        )
      ),
      vec_measures = .data[["mat_similarity"]] |>
        purrr::map(
          .f = ~ compute_association_change_measures(
            mat_similarity = .x,
            vec_ages = vec_ages,
            lag_retained = lag_retained,
            min_lag = min_lag,
            age_boundary = age_boundary
          )
        ),
      vec_retained = .data[["mat_similarity"]] |>
        purrr::map(
          .f = ~ compute_association_similarity_retained(
            mat_similarity = .x,
            vec_ages = vec_ages
          )
        )
    )

  data_intervals <-
    data_similarity |>
    dplyr::summarise(
      dplyr::across(
        .cols = base::c("vec_measures", "vec_retained"),
        .fns = ~ base::list(
          if (
            base::length(vec_regions) >= 2L
          ) {
            compute_association_region_jackknife(
              vec_estimate = .x[[base::which(.data[["region_id"]] == 0L)]],
              mat_left_out = base::do.call(
                what = base::cbind,
                args = .x[.data[["region_id"]] > 0L]
              )
            )
          } else {
            tibble::enframe(
              x = .x[[base::which(.data[["region_id"]] == 0L)]],
              name = "measure",
              value = "estimate"
            ) |>
              dplyr::mutate(
                standard_error = NA_real_,
                df = NA_real_,
                lwr_95 = NA_real_,
                upr_95 = NA_real_,
                n_regions = 0
              )
          }
        )
      ),
      .by = "continent_id"
    )

  data_change_continents <-
    data_intervals |>
    dplyr::select("continent_id", "vec_measures") |>
    tidyr::unnest("vec_measures")

  data_difference <-
    compute_association_continent_difference(
      data_first = dplyr::filter(
        data_change_continents,
        .data[["continent_id"]] == vec_continents_difference[[1L]]
      ),
      data_second = dplyr::filter(
        data_change_continents,
        .data[["continent_id"]] == vec_continents_difference[[2L]]
      )
    ) |>
    dplyr::mutate(continent_id = "difference")

  data_retained <-
    data_intervals |>
    dplyr::select("continent_id", "vec_retained") |>
    tidyr::unnest("vec_retained") |>
    dplyr::mutate(
      lag_years = base::as.numeric(.data[["measure"]]),
      .after = "continent_id"
    ) |>
    dplyr::select(-"measure")

  data_pairs <-
    data_similarity |>
    dplyr::filter(.data[["region_id"]] == 0L) |>
    dplyr::mutate(
      data_pairs = purrr::pmap(
        .l = base::list(
          .data[["list_group_1"]],
          .data[["list_group_2"]],
          .data[["mat_similarity"]]
        ),
        .f = ~ {
          mat_within <-
            compute_association_slice_similarity(
              list_group_1 = ..1,
              list_group_2 = ..2,
              comparison = "within_groups",
              method = method
            )

          # Pairs of taxa used in both slices, smallest over divisions.
          mat_n_pairs <-
            purrr::map2(
              .x = ..1,
              .y = ..2,
              .f = ~ base::crossprod(!base::is.na(.x), !base::is.na(.y))
            ) |>
            base::do.call(what = base::pmin)

          tidyr::expand_grid(
            index_younger = base::seq_along(vec_ages),
            index_older = base::seq_along(vec_ages)
          ) |>
            dplyr::filter(
              .data[["index_younger"]] <= .data[["index_older"]]
            ) |>
            dplyr::mutate(
              age_younger = vec_ages[.data[["index_younger"]]],
              age_older = vec_ages[.data[["index_older"]]],
              lag_years = .data[["age_older"]] - .data[["age_younger"]],
              similarity_between_groups = ..3[
                base::cbind(
                  .data[["index_younger"]],
                  .data[["index_older"]]
                )
              ],
              similarity_within_groups = dplyr::if_else(
                condition = .data[["lag_years"]] > 0,
                true = mat_within[
                  base::cbind(
                    .data[["index_younger"]],
                    .data[["index_older"]]
                  )
                ],
                false = NA_real_
              ),
              n_taxa_shared_min = (
                1 +
                  base::sqrt(
                    1 +
                      8 *
                        base::pmin(
                          mat_n_pairs[
                            base::cbind(
                              .data[["index_younger"]],
                              .data[["index_older"]]
                            )
                          ],
                          mat_n_pairs[
                            base::cbind(
                              .data[["index_older"]],
                              .data[["index_younger"]]
                            )
                          ]
                        )
                  )
              ) /
                2
            ) |>
            dplyr::select(-"index_younger", -"index_older")
        }
      )
    ) |>
    dplyr::select("continent_id", "data_pairs") |>
    tidyr::unnest("data_pairs")

  # The empty prototype keeps the columns when no region was left out.
  data_left_out <-
    data_similarity |>
    dplyr::filter(.data[["region_id"]] > 0L) |>
    dplyr::mutate(
      data_measures = .data[["vec_measures"]] |>
        purrr::map(
          .f = ~ tibble::enframe(
            x = .x,
            name = "measure",
            value = "estimate"
          )
        )
    ) |>
    dplyr::select(
      "continent_id",
      region_left_out = "region_id",
      "data_measures"
    ) |>
    tidyr::unnest(
      "data_measures",
      ptype = tibble::tibble(
        measure = base::character(),
        estimate = base::double()
      )
    )

  res <-
    base::list(
      change = dplyr::bind_rows(data_change_continents, data_difference),
      retained = data_retained,
      pairs = data_pairs,
      left_out = data_left_out
    )

  return(res)
}
