#' @title Check the Intervals of Change on One Invented World
#' @description
#' Builds one invented world with a known speed of change, analyses it as
#' the real data are analysed (two groups of sites, regions left out in
#' turn), and returns the estimates beside the truth.
#' @param list_presence_slices
#' The list from [prepare_association_presence_slices()].
#' @param seed
#' Integer scalar. The seed of the world.
#' @param list_world
#' Named list with the other arguments of
#' [build_association_interval_check_world()].
#' @param list_measures
#' Named list with `lag_retained`, `min_lag` and `age_boundary`, passed to
#' [compute_association_change_measures()].
#' @param min_n_minority
#' Positive number. A taxon is used in a slice and group with at least
#' this many presences and absences (default 5).
#' @return
#' The table of [compute_association_region_jackknife()] with the columns
#' `truth` and `seed`.
#' @details
#' The associations are the fast stand-in
#' [compute_presence_residual_correlation()], not fitted models. The truth
#' is the same measure from two very large sets of sites, for the taxa
#' that the analysis uses.
#' @seealso [summarise_association_interval_coverage()]
#' @examples
#' \dontrun{
#' compute_association_interval_check(
#'   list_presence_slices = list_presence_slices,
#'   seed = 1001L,
#'   list_world = list_world,
#'   list_measures = list_measures
#' )
#' }
#' @export
compute_association_interval_check <- function(
  list_presence_slices,
  seed,
  list_world,
  list_measures,
  min_n_minority = 5
) {
  assertthat::assert_that(
    base::is.list(list_presence_slices),
    base::all(
      base::c("mat_site_group", "vec_site_region", "vec_ages") %in%
        base::names(list_presence_slices)
    ),
    msg = "`list_presence_slices` must hold the site groups and regions."
  )

  assertthat::assert_that(
    base::is.list(list_measures),
    base::all(
      base::c("lag_retained", "min_lag", "age_boundary") %in%
        base::names(list_measures)
    ),
    msg = stringr::str_c(
      "`list_measures` must hold `lag_retained`, `min_lag` and ",
      "`age_boundary`."
    )
  )

  vec_ages <-
    purrr::chuck(list_presence_slices, "vec_ages")

  mat_site_group <-
    purrr::chuck(list_presence_slices, "mat_site_group")

  vec_site_region <-
    purrr::chuck(list_presence_slices, "vec_site_region")

  mat_position <-
    purrr::chuck(list_presence_slices, "mat_position")

  list_world_invented <-
    rlang::exec(
      .fn = build_association_interval_check_world,
      list_presence_slices = list_presence_slices,
      seed = seed,
      !!!list_world
    )

  list_slices <-
    purrr::chuck(list_world_invented, "list_slices")

  # Every combination of region left out (0: none), division and group,
  #   with the taxa of the whole group.
  data_combinations <-
    tidyr::expand_grid(
      region_id = base::c(0L, base::sort(base::unique(vec_site_region))),
      division = base::seq_len(base::ncol(mat_site_group)),
      site_group = 1:2
    ) |>
    dplyr::mutate(
      mat_flag_taxa = purrr::map2(
        .x = .data[["division"]],
        .y = .data[["site_group"]],
        .f = ~ {
          vec_flag_group <-
            mat_site_group[, .x] == .y

          list_slices |>
            purrr::map(
              .f = ~ {
                mat_group <-
                  purrr::chuck(.x, "mat_presence")[
                    vec_flag_group[purrr::chuck(.x, "vec_site_index")], ,
                    drop = FALSE
                  ]

                vec_n_presences <-
                  base::colSums(mat_group)

                base::pmin(
                  vec_n_presences,
                  base::nrow(mat_group) - vec_n_presences
                ) >=
                  min_n_minority
              }
            ) |>
            base::do.call(what = base::cbind)
        }
      ),
      mat_slices = purrr::pmap(
        .l = base::list(
          .data[["region_id"]],
          .data[["division"]],
          .data[["site_group"]],
          .data[["mat_flag_taxa"]]
        ),
        .f = ~ compute_presence_slice_matrix(
          list_slices = list_slices,
          mat_position = mat_position,
          vec_flag_sites = mat_site_group[, ..2] == ..3 &
            vec_site_region != ..1,
          mat_flag_taxa = ..4
        )
      )
    )

  data_measures <-
    data_combinations |>
    dplyr::summarise(
      vec_measures = base::list(
        rlang::exec(
          .fn = compute_association_change_measures,
          mat_similarity = compute_association_slice_similarity(
            list_group_1 = .data[["mat_slices"]][
              .data[["site_group"]] == 1L
            ],
            list_group_2 = .data[["mat_slices"]][
              .data[["site_group"]] == 2L
            ]
          ),
          vec_ages = vec_ages,
          !!!list_measures
        )
      ),
      .by = "region_id"
    )

  # The truth uses the taxa of the analysis: pairs outside them are set to
  #   NA, separately for each division and group.
  data_truth <-
    data_combinations |>
    dplyr::filter(.data[["region_id"]] == 0L) |>
    dplyr::mutate(
      mat_truth = purrr::map2(
        .x = .data[["mat_slices"]],
        .y = .data[["site_group"]],
        .f = ~ {
          mat_truth <-
            purrr::chuck(
              list_world_invented,
              stringr::str_c("mat_truth_", .y)
            )

          mat_truth[base::is.na(.x)] <- NA_real_

          mat_truth
        }
      )
    )

  vec_truth <-
    rlang::exec(
      .fn = compute_association_change_measures,
      mat_similarity = compute_association_slice_similarity(
        list_group_1 = data_truth |>
          dplyr::filter(.data[["site_group"]] == 1L) |>
          dplyr::pull("mat_truth"),
        list_group_2 = data_truth |>
          dplyr::filter(.data[["site_group"]] == 2L) |>
          dplyr::pull("mat_truth")
      ),
      vec_ages = vec_ages,
      !!!list_measures
    )

  res <-
    compute_association_region_jackknife(
      vec_estimate = data_measures |>
        dplyr::filter(.data[["region_id"]] == 0L) |>
        dplyr::pull("vec_measures") |>
        purrr::chuck(1L),
      mat_left_out = data_measures |>
        dplyr::filter(.data[["region_id"]] > 0L) |>
        dplyr::pull("vec_measures") |>
        base::do.call(what = base::cbind)
    ) |>
    dplyr::mutate(
      truth = base::unname(vec_truth[.data[["measure"]]]),
      seed = seed
    )

  return(res)
}
