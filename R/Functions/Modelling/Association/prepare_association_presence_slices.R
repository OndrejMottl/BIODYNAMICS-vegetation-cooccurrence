#' @title Prepare the Presence Data and Site Groups of One Continent
#' @description
#' Brings the presence data of all slices of a continent to one set of
#' taxa and sites, with the group and the region of every site.
#' @param data_source_records
#' Association records with the columns `continent_id`, `age`,
#' `mat_community` and `data_sample_ids`, restricted to the slices to use.
#' @param data_site_groups
#' The table from [build_association_site_group_table()].
#' @param continent_id
#' Character scalar. The continent.
#' @param split_type
#' Character scalar. The split type of the site groups (default
#' `"sites"`).
#' @return
#' A list with `vec_ages`; `list_slices` (per slice `mat_presence`, sites
#' x all taxa, and `vec_site_index`); `mat_position` (degrees) and
#' `mat_position_flat` (longitude multiplied by the cosine of the mean
#' latitude); `mat_site_group` (sites x divisions); and
#' `vec_site_region`.
#' @details
#' Sites and taxa are in alphabetical order. A taxon that a slice does not
#' hold has no presence there.
#' @seealso [compute_association_interval_check()]
#' @examples
#' \dontrun{
#' prepare_association_presence_slices(
#'   data_source_records = data_source_records,
#'   data_site_groups = data_site_groups,
#'   continent_id = "europe"
#' )
#' }
#' @export
prepare_association_presence_slices <- function(
  data_source_records,
  data_site_groups,
  continent_id,
  split_type = "sites"
) {
  vec_required_columns <-
    base::c("continent_id", "age", "mat_community", "data_sample_ids")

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

  assertthat::assert_that(
    assertthat::is.string(continent_id),
    assertthat::is.string(split_type),
    msg = "`continent_id` and `split_type` must be single strings."
  )

  sel_continent_id <- continent_id
  sel_split_type <- split_type

  data_records_continent <-
    data_source_records |>
    dplyr::filter(.data[["continent_id"]] == sel_continent_id) |>
    dplyr::arrange(.data[["age"]])

  data_sites <-
    data_site_groups |>
    dplyr::filter(
      .data[["continent_id"]] == sel_continent_id,
      .data[["split_type"]] == sel_split_type
    ) |>
    dplyr::select(
      "dataset_name",
      "coord_long",
      "coord_lat",
      "site_region",
      "division",
      "site_group"
    ) |>
    tidyr::pivot_wider(
      names_from = "division",
      names_prefix = "division_",
      values_from = "site_group"
    ) |>
    dplyr::arrange(.data[["dataset_name"]])

  if (
    base::nrow(data_records_continent) == 0L ||
      base::nrow(data_sites) == 0L
  ) {
    cli::cli_abort(
      "No slices or no site groups for {.val {sel_continent_id}} and
      {.val {sel_split_type}}."
    )
  }

  vec_taxon_names <-
    dplyr::pull(data_records_continent, "mat_community") |>
    purrr::map(.f = base::colnames) |>
    base::unlist() |>
    base::unique() |>
    base::sort()

  list_slices <-
    purrr::map2(
      .x = dplyr::pull(data_records_continent, "mat_community"),
      .y = dplyr::pull(data_records_continent, "data_sample_ids"),
      .f = ~ {
        vec_site_index <-
          base::match(
            x = dplyr::pull(.y, "dataset_name"),
            table = dplyr::pull(data_sites, "dataset_name")
          )

        if (
          base::anyNA(vec_site_index)
        ) {
          cli::cli_abort("A site of a slice has no group.")
        }

        mat_presence <-
          base::matrix(
            data = 0,
            nrow = base::nrow(.x),
            ncol = base::length(vec_taxon_names),
            dimnames = base::list(NULL, vec_taxon_names)
          )

        mat_presence[, base::colnames(.x)] <-
          (.x > 0) * 1

        base::list(
          mat_presence = mat_presence,
          vec_site_index = vec_site_index
        )
      }
    )

  mat_position <-
    data_sites |>
    dplyr::select("coord_long", "coord_lat") |>
    base::as.matrix()

  mat_position_flat <-
    base::cbind(
      mat_position[, "coord_long"] *
        base::cos(base::mean(mat_position[, "coord_lat"]) * base::pi / 180),
      mat_position[, "coord_lat"]
    )

  mat_site_group <-
    data_sites |>
    dplyr::select(dplyr::starts_with("division_")) |>
    base::as.matrix()

  res <-
    base::list(
      vec_ages = dplyr::pull(data_records_continent, "age"),
      list_slices = list_slices,
      mat_position = mat_position,
      mat_position_flat = mat_position_flat,
      mat_site_group = mat_site_group,
      vec_site_region = dplyr::pull(data_sites, "site_region")
    )

  return(res)
}
