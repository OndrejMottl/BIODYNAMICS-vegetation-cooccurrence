#' @title Build One Invented Data Set Without Change
#' @description
#' Selects the slices and sites of one continent and draws the invented
#' communities of one data set.
#' @param data_data_set
#' One row with `continent_id`, `data_set` and `seed_data_set`.
#' @param data_slice_inputs
#' The table from [load_association_slice_inputs()], all continents.
#' @param data_site_groups
#' The table from [build_association_site_group_table()].
#' @param list_settings
#' Named list with the other arguments of
#' [build_association_unchanged_communities()].
#' @return
#' The table of [build_association_unchanged_communities()] with the
#' column `data_set`.
#' @seealso [build_association_unchanged_check_design()]
#' @examples
#' \dontrun{
#' build_association_unchanged_data_set(
#'   data_data_set = data_data_sets[1, ],
#'   data_slice_inputs = data_slice_inputs,
#'   data_site_groups = data_site_groups,
#'   list_settings = list_settings
#' )
#' }
#' @export
build_association_unchanged_data_set <- function(
  data_data_set,
  data_slice_inputs,
  data_site_groups,
  list_settings
) {
  assertthat::assert_that(
    base::is.data.frame(data_data_set) &&
      base::nrow(data_data_set) == 1L &&
      base::all(
        base::c("continent_id", "data_set", "seed_data_set") %in%
          base::names(data_data_set)
      ),
    msg = stringr::str_c(
      "`data_data_set` must be one row with `continent_id`, `data_set` ",
      "and `seed_data_set`."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_slice_inputs),
    base::is.data.frame(data_site_groups),
    base::is.list(list_settings),
    msg = stringr::str_c(
      "`data_slice_inputs` and `data_site_groups` must be data frames ",
      "and `list_settings` a list."
    )
  )

  data_slice_inputs_continent <-
    data_slice_inputs |>
    dplyr::semi_join(
      data_data_set,
      by = dplyr::join_by("continent_id")
    )

  data_coords <-
    data_site_groups |>
    dplyr::semi_join(
      data_data_set,
      by = dplyr::join_by("continent_id")
    ) |>
    dplyr::distinct(
      .data[["dataset_name"]],
      .data[["coord_long"]],
      .data[["coord_lat"]]
    )

  res <-
    rlang::exec(
      .fn = build_association_unchanged_communities,
      data_slice_inputs = data_slice_inputs_continent,
      data_coords = data_coords,
      seed = dplyr::pull(data_data_set, "seed_data_set"),
      !!!list_settings
    ) |>
    dplyr::mutate(data_set = dplyr::pull(data_data_set, "data_set"))

  return(res)
}
