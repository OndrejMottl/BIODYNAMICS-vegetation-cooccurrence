#' @title Build the Table of Site Groups and Regions
#' @description
#' Divides the sites of every continent into two groups, once per division
#' and split type of the design, and adds the region of each site.
#' @param data_source_records
#' Association records with one row per model and the columns
#' `model_family`, `continent_id`, `resolution_id`, `age` and the list
#' column `data_site_coords`.
#' @param list_config
#' The design block of the profile, with `model_family`, `resolution_id`,
#' `continents`, `ages`, `split_types` (per split type `seeds`, and
#' `n_blocks` for blocks) and `regions` (`n_strips`,
#' `n_regions_per_strip`).
#' @return
#' A tibble with one row per continent, split type, division and site:
#' `continent_id`, `split_type`, `division`, `dataset_name`, `coord_long`,
#' `coord_lat`, `site_group` and `site_region`.
#' @details
#' All slices of a continent share one division, so that a site stays in
#' its group through time. The sites are taken in the order in which they
#' first appear from the youngest slice on; the random draw of
#' [build_association_site_groups()] depends on that order.
#' @seealso [build_association_site_group_design()]
#' @examples
#' \dontrun{
#' build_association_site_group_table(
#'   data_source_records = data_source_records,
#'   list_config = list_config
#' )
#' }
#' @export
build_association_site_group_table <- function(
  data_source_records,
  list_config
) {
  vec_required_columns <-
    base::c(
      "model_family",
      "continent_id",
      "resolution_id",
      "age",
      "data_site_coords"
    )

  assertthat::assert_that(
    base::is.data.frame(data_source_records) &&
      base::all(
        vec_required_columns %in% base::names(data_source_records)
      ),
    msg = stringr::str_c(
      "`data_source_records` must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  vec_required_keys <-
    base::c(
      "model_family",
      "resolution_id",
      "continents",
      "ages",
      "split_types",
      "regions",
      "max_site_distance_km"
    )

  assertthat::assert_that(
    base::is.list(list_config) &&
      base::all(vec_required_keys %in% base::names(list_config)),
    msg = stringr::str_c(
      "`list_config` must hold ",
      stringr::str_c(vec_required_keys, collapse = ", "),
      "."
    )
  )

  vec_continents <-
    purrr::chuck(list_config, "continents")

  vec_ages <-
    purrr::chuck(list_config, "ages")

  max_site_distance_km <-
    purrr::chuck(list_config, "max_site_distance_km")

  data_records_selected <-
    data_source_records |>
    dplyr::filter(
      .data[["model_family"]] ==
        purrr::chuck(list_config, "model_family"),
      .data[["resolution_id"]] ==
        purrr::chuck(list_config, "resolution_id"),
      .data[["continent_id"]] %in% vec_continents,
      .data[["age"]] %in% vec_ages
    ) |>
    dplyr::arrange(.data[["age"]])

  n_slices_expected <-
    base::length(vec_continents) * base::length(vec_ages)

  if (
    base::nrow(data_records_selected) != n_slices_expected
  ) {
    cli::cli_abort(
      c(
        "The source records do not hold one model per slice of the
        design.",
        "x" = "{base::nrow(data_records_selected)} records for
        {n_slices_expected} slices."
      )
    )
  }

  data_sites <-
    data_records_selected |>
    dplyr::select("continent_id", "data_site_coords") |>
    tidyr::unnest("data_site_coords") |>
    dplyr::distinct(
      .data[["continent_id"]],
      .data[["dataset_name"]],
      .keep_all = TRUE
    ) |>
    dplyr::select("continent_id", "dataset_name", "coord_long", "coord_lat")

  data_regions <-
    vec_continents |>
    rlang::set_names() |>
    purrr::map(
      .f = ~ build_association_site_regions(
        data_coords = dplyr::filter(
          data_sites,
          .data[["continent_id"]] == .x
        ),
        n_strips = purrr::chuck(list_config, "regions", "n_strips"),
        n_regions_per_strip = purrr::chuck(
          list_config,
          "regions",
          "n_regions_per_strip"
        ),
        max_distance_km = max_site_distance_km
      )
    ) |>
    purrr::list_rbind(names_to = "continent_id")

  data_divisions <-
    purrr::chuck(list_config, "split_types") |>
    purrr::map(
      .f = ~ tibble::tibble(
        seed = purrr::chuck(.x, "seeds"),
        n_blocks = purrr::pluck(.x, "n_blocks", .default = NA_integer_)
      ) |>
        tibble::rowid_to_column(var = "division")
    ) |>
    purrr::list_rbind(names_to = "split_type")

  res <-
    tidyr::expand_grid(
      continent_id = vec_continents,
      data_divisions
    ) |>
    dplyr::mutate(
      data_groups = purrr::pmap(
        .l = base::list(
          .data[["continent_id"]],
          .data[["split_type"]],
          .data[["seed"]],
          .data[["n_blocks"]]
        ),
        .f = ~ build_association_site_groups(
          data_coords = dplyr::filter(
            data_sites,
            .data[["continent_id"]] == ..1
          ),
          split_type = ..2,
          seed = ..3,
          n_blocks = ..4,
          max_distance_km = max_site_distance_km
        )
      )
    ) |>
    dplyr::select("continent_id", "split_type", "division", "data_groups") |>
    tidyr::unnest("data_groups") |>
    dplyr::left_join(
      data_sites,
      by = dplyr::join_by("continent_id", "dataset_name"),
      relationship = "many-to-one"
    ) |>
    dplyr::left_join(
      data_regions,
      by = dplyr::join_by("continent_id", "dataset_name"),
      relationship = "many-to-one"
    ) |>
    dplyr::relocate(
      "site_group",
      "site_region",
      .after = dplyr::last_col()
    )

  return(res)
}
