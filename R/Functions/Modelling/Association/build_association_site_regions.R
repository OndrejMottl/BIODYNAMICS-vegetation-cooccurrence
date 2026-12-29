#' @title Divide Sites Into Contiguous Regions of Equal Size
#' @description
#' Cuts the sites into strips from west to east and each strip into parts
#' from south to north, with about the same number of sites in each region.
#' Datasets close together stay in one region.
#' @param data_coords
#' A data frame with one row per dataset (core) and the columns
#' `dataset_name`, `coord_long` and `coord_lat` (degrees).
#' @param n_strips
#' Positive integer. The number of strips from west to east (default 5).
#' @param n_regions_per_strip
#' Positive integer. The number of regions in each strip (default 2).
#' @param max_distance_km
#' Non-negative number. Datasets at most this far apart (in km) stay
#' together; see [build_association_site_locations()]. The default 0
#' joins only identical coordinates.
#' @return
#' A tibble with `dataset_name` and `site_region` (1 to `n_strips` times
#' `n_regions_per_strip`), in the row order of `data_coords`.
#' @details
#' The regions are left out in turn to measure how much a result depends
#' on the sites (see [compute_association_region_jackknife()]). A site
#' whose cores would fall on both sides of a border belongs to the first
#' region, so sizes differ by a few datasets. Different sites with the
#' same longitude or latitude are separated by the order of their names,
#' so the result does not depend on the row order.
#' @seealso [build_association_site_locations()],
#'   [build_association_site_groups()]
#' @examples
#' \dontrun{
#' build_association_site_regions(data_coords = data_coords)
#' }
#' @export
build_association_site_regions <- function(
  data_coords,
  n_strips = 5L,
  n_regions_per_strip = 2L,
  max_distance_km = 0
) {
  assertthat::assert_that(
    base::is.data.frame(data_coords) &&
      base::all(
        base::c("dataset_name", "coord_long", "coord_lat") %in%
          base::names(data_coords)
      ),
    msg = stringr::str_c(
      "`data_coords` must hold `dataset_name`, `coord_long` and ",
      "`coord_lat`."
    )
  )

  assertthat::assert_that(
    assertthat::is.count(n_strips),
    assertthat::is.count(n_regions_per_strip),
    msg = "`n_strips` and `n_regions_per_strip` must be positive integers."
  )

  assertthat::assert_that(
    base::anyDuplicated(dplyr::pull(data_coords, "dataset_name")) == 0L,
    !base::anyNA(dplyr::pull(data_coords, "coord_long")),
    !base::anyNA(dplyr::pull(data_coords, "coord_lat")),
    base::nrow(data_coords) >= n_strips * n_regions_per_strip,
    msg = stringr::str_c(
      "`data_coords` must hold unique sites with coordinates, at least ",
      "one per region."
    )
  )

  # Datasets are counted, and all datasets of a location take the lowest
  #   strip and part among them.
  data_regions <-
    data_coords |>
    dplyr::arrange(.data[["dataset_name"]]) |>
    build_association_site_locations(max_distance_km = max_distance_km) |>
    dplyr::mutate(
      index_strip = base::ceiling(
        base::rank(.data[["location_long"]], ties.method = "first") /
          dplyr::n() *
          n_strips
      )
    ) |>
    dplyr::mutate(
      index_strip = base::min(.data[["index_strip"]]),
      .by = "site_location"
    ) |>
    dplyr::mutate(
      index_part = base::ceiling(
        base::rank(.data[["location_lat"]], ties.method = "first") /
          dplyr::n() *
          n_regions_per_strip
      ),
      .by = "index_strip"
    ) |>
    dplyr::mutate(
      index_part = base::min(.data[["index_part"]]),
      .by = "site_location"
    ) |>
    dplyr::mutate(
      site_region = base::as.integer(
        (.data[["index_strip"]] - 1) * n_regions_per_strip +
          .data[["index_part"]]
      )
    )

  res <-
    data_coords |>
    dplyr::select("dataset_name") |>
    dplyr::left_join(
      dplyr::select(data_regions, "dataset_name", "site_region"),
      by = dplyr::join_by("dataset_name"),
      relationship = "one-to-one"
    ) |>
    tibble::as_tibble()

  return(res)
}
