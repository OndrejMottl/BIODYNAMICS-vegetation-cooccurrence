#' @title Fit the Mixed Models to One Invented World
#' @description
#' Builds one invented world with a known speed of change, compares the
#' slices between two groups of sites as in the main analysis, and fits
#' the models of [fit_association_change_mixed_models()].
#' @param list_presence_slices
#' The list from [prepare_association_presence_slices()].
#' @param seed
#' Integer scalar. The seed of the world.
#' @param list_world
#' Named list with the other arguments of
#' [build_association_interval_check_world()].
#' @param min_lag
#' Non-negative number. The shortest lag used, in years (default 2000).
#' @param min_n_minority
#' Positive number. A taxon is used in a slice and group with at least
#' this many presences and absences (default 5).
#' @return
#' The table of [fit_association_change_mixed_models()] with the column
#' `seed`.
#' @details
#' With the same seed and settings, the world and the similarities are
#' those of [compute_association_interval_check()], so that the truth can
#' be taken from its results. The world does not depend on the number of
#' sites that define the truth.
#' @seealso [compute_association_interval_check()]
#' @examples
#' \dontrun{
#' compute_association_mixed_model_check(
#'   list_presence_slices = list_presence_slices,
#'   seed = 1001L,
#'   list_world = list_world
#' )
#' }
#' @export
compute_association_mixed_model_check <- function(
  list_presence_slices,
  seed,
  list_world,
  min_lag = 2000,
  min_n_minority = 5
) {
  assertthat::assert_that(
    base::is.list(list_presence_slices),
    base::all(
      base::c("mat_site_group", "mat_position", "vec_ages") %in%
        base::names(list_presence_slices)
    ),
    msg = "`list_presence_slices` must hold the site groups."
  )

  assertthat::assert_that(
    assertthat::is.number(min_n_minority) && min_n_minority > 0,
    msg = "`min_n_minority` must be one positive number."
  )

  mat_site_group <-
    purrr::chuck(list_presence_slices, "mat_site_group")

  list_slices <-
    rlang::exec(
      .fn = build_association_interval_check_world,
      list_presence_slices = list_presence_slices,
      seed = seed,
      !!!list_world
    ) |>
    purrr::chuck("list_slices")

  data_slices <-
    tidyr::expand_grid(
      site_group = 1:2,
      division = base::seq_len(base::ncol(mat_site_group))
    ) |>
    dplyr::mutate(
      mat_slices = purrr::map2(
        .x = .data[["site_group"]],
        .y = .data[["division"]],
        .f = ~ {
          vec_flag_group <-
            mat_site_group[, .y] == .x

          mat_flag_taxa <-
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

          compute_presence_slice_matrix(
            list_slices = list_slices,
            mat_position = purrr::chuck(
              list_presence_slices,
              "mat_position"
            ),
            vec_flag_sites = vec_flag_group,
            mat_flag_taxa = mat_flag_taxa
          )
        }
      )
    )

  res <-
    compute_association_slice_similarity(
      list_group_1 = data_slices |>
        dplyr::filter(.data[["site_group"]] == 1L) |>
        dplyr::pull("mat_slices"),
      list_group_2 = data_slices |>
        dplyr::filter(.data[["site_group"]] == 2L) |>
        dplyr::pull("mat_slices")
    ) |>
    fit_association_change_mixed_models(
      vec_ages = purrr::chuck(list_presence_slices, "vec_ages"),
      min_lag = min_lag
    ) |>
    dplyr::mutate(seed = seed)

  return(res)
}
