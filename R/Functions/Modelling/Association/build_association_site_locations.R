#' @title Join Neighbouring Datasets Into Locations
#' @description
#' Gives one location to all datasets that lie at the same coordinates or
#' within a short distance of each other, such as several cores from one
#' lake or from neighbouring lakes.
#' @param data_coords
#' A data frame with one row per dataset and the columns `dataset_name`,
#' `coord_long` and `coord_lat` (degrees).
#' @param max_distance_km
#' Non-negative number. Datasets at most this far apart (in km) belong to
#' one location. The default 0 joins only identical coordinates.
#' @return
#' A tibble in the row order of `data_coords`: `dataset_name`,
#' `site_location` (integer, numbered by first occurrence),
#' `location_long` and `location_lat` (mean coordinates of the location).
#' @details
#' Distances are great-circle distances. Locations are chains: two
#' datasets further apart than `max_distance_km` share a location when
#' other datasets connect them (single linkage).
#' @seealso [build_association_site_groups()],
#'   [build_association_site_regions()]
#' @examples
#' \dontrun{
#' build_association_site_locations(
#'   data_coords = data_coords,
#'   max_distance_km = 1
#' )
#' }
#' @export
build_association_site_locations <- function(
  data_coords,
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
    base::nrow(data_coords) >= 2L,
    base::anyDuplicated(dplyr::pull(data_coords, "dataset_name")) == 0L,
    !base::anyNA(dplyr::pull(data_coords, "coord_long")),
    !base::anyNA(dplyr::pull(data_coords, "coord_lat")),
    msg = "`data_coords` must hold two or more unique sites with coordinates."
  )

  assertthat::assert_that(
    assertthat::is.number(max_distance_km),
    !base::is.na(max_distance_km) && max_distance_km >= 0,
    msg = "`max_distance_km` must be one non-negative number."
  )

  vec_long_radians <-
    dplyr::pull(data_coords, "coord_long") * base::pi / 180

  vec_lat_radians <-
    dplyr::pull(data_coords, "coord_lat") * base::pi / 180

  # Haversine formula with the mean radius of the Earth.
  mat_haversine <-
    base::sin(base::outer(vec_lat_radians, vec_lat_radians, "-") / 2)^2 +
    base::outer(base::cos(vec_lat_radians), base::cos(vec_lat_radians)) *
      base::sin(base::outer(vec_long_radians, vec_long_radians, "-") / 2)^2

  mat_distance_km <-
    2 * 6371 * base::asin(base::sqrt(base::pmin(mat_haversine, 1)))

  vec_site_location <-
    stats::as.dist(mat_distance_km) |>
    stats::hclust(method = "single") |>
    stats::cutree(h = max_distance_km)

  res <-
    data_coords |>
    dplyr::select("dataset_name", "coord_long", "coord_lat") |>
    tibble::as_tibble() |>
    dplyr::mutate(
      site_location = base::as.integer(vec_site_location)
    ) |>
    dplyr::mutate(
      location_long = base::mean(.data[["coord_long"]]),
      location_lat = base::mean(.data[["coord_lat"]]),
      .by = "site_location"
    ) |>
    dplyr::select(
      "dataset_name",
      "site_location",
      "location_long",
      "location_lat"
    )

  return(res)
}
