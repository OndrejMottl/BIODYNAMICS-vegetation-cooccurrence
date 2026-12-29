#' @title Divide Sites Into Two Groups That Cover the Same Area
#' @description
#' Pairs neighbouring sites (or neighbouring blocks of sites) and puts one
#' member of each pair, drawn at random, into each of two groups, so that
#' both groups cover the whole area. Datasets close together stay in one
#' group.
#' @param data_coords
#' A data frame with one row per dataset (core) and the columns
#' `dataset_name`, `coord_long` and `coord_lat` (degrees).
#' @param split_type
#' `"sites"` (default) pairs single sites; `"blocks"` pairs blocks of
#' neighbouring sites, so that the groups lie further apart.
#' @param seed
#' Integer scalar. The seed of the division.
#' @param n_blocks
#' Positive integer. The number of blocks for `split_type = "blocks"`
#' (default 60).
#' @param max_distance_km
#' Non-negative number. Datasets at most this far apart (in km) stay
#' together; see [build_association_site_locations()]. The default 0
#' joins only identical coordinates.
#' @return
#' A tibble with `dataset_name` and `site_group` (1 or 2), in the row
#' order of `data_coords`.
#' @details
#' Pairs are formed one after another: a random unpaired site is joined to
#' its nearest unpaired neighbour. With an odd number, the last site is
#' put into a random group. Longitude is multiplied by the cosine of the
#' mean latitude, so that distances are about equal in both directions.
#' Blocks are k-means clusters of the sites, paired by their centres. The
#' draw runs under [withr::with_seed()] and depends on the row order.
#' @seealso [build_association_site_locations()],
#'   [build_association_site_regions()]
#' @examples
#' \dontrun{
#' build_association_site_groups(
#'   data_coords = data_coords,
#'   split_type = "sites",
#'   seed = 901001L
#' )
#' }
#' @export
build_association_site_groups <- function(
  data_coords,
  split_type = base::c("sites", "blocks"),
  seed,
  n_blocks = 60L,
  max_distance_km = 0
) {
  split_type_selected <-
    base::match.arg(split_type)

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
    assertthat::is.number(seed) && !base::is.na(seed),
    msg = "`seed` must be one number."
  )

  data_site_locations <-
    build_association_site_locations(
      data_coords = data_coords,
      max_distance_km = max_distance_km
    )

  # One row per location, in the order of the location numbers.
  data_locations <-
    data_site_locations |>
    dplyr::distinct(
      .data[["site_location"]],
      .data[["location_long"]],
      .data[["location_lat"]]
    )

  assertthat::assert_that(
    base::nrow(data_locations) >= 2L,
    msg = "`data_coords` must hold two or more locations."
  )

  assertthat::assert_that(
    split_type_selected == "sites" ||
      (
        assertthat::is.number(n_blocks) &&
          n_blocks >= 2 &&
          n_blocks < base::nrow(data_locations)
      ),
    msg = "`n_blocks` must be at least 2 and below the number of sites."
  )

  vec_lat <-
    dplyr::pull(data_locations, "location_lat")

  mat_position <-
    base::cbind(
      dplyr::pull(data_locations, "location_long") *
        base::cos(base::mean(vec_lat) * base::pi / 180),
      vec_lat
    )

  vec_location_group <-
    withr::with_seed(
      seed = seed,
      code = {
        if (
          split_type_selected == "sites"
        ) {
          vec_unit_of_location <-
            base::seq_len(base::nrow(mat_position))

          mat_unit_position <- mat_position
        } else {
          mod_blocks <-
            stats::kmeans(
              x = mat_position,
              centers = n_blocks,
              iter.max = 50
            )

          vec_unit_of_location <-
            purrr::chuck(mod_blocks, "cluster")

          mat_unit_position <-
            purrr::chuck(mod_blocks, "centers")
        }

        mat_distance <-
          base::as.matrix(stats::dist(mat_unit_position))

        base::diag(mat_distance) <- Inf

        # Running record of the pair each unit belongs to; 0 is unpaired.
        vec_pair <-
          base::integer(base::nrow(mat_unit_position))

        while (
          base::sum(vec_pair == 0L) > 1L
        ) {
          vec_unpaired <-
            base::which(vec_pair == 0L)

          index_first <-
            vec_unpaired[[base::sample.int(base::length(vec_unpaired), 1L)]]

          index_second <-
            vec_unpaired[[
              base::which.min(mat_distance[index_first, vec_unpaired])
            ]]

          vec_pair[base::c(index_first, index_second)] <-
            base::max(vec_pair) + 1L
        }

        vec_pair[vec_pair == 0L] <-
          base::max(vec_pair) + 1L

        # One random order of the two groups per pair.
        data_unit_groups <-
          base::unique(vec_pair) |>
          purrr::map(
            .f = ~ tibble::tibble(
              index_unit = base::which(vec_pair == .x),
              site_group = base::sample(
                x = 1:2,
                size = base::length(index_unit)
              )
            )
          ) |>
          purrr::list_rbind() |>
          dplyr::arrange(.data[["index_unit"]])

        dplyr::pull(data_unit_groups, "site_group")[vec_unit_of_location]
      }
    )

  res <-
    tibble::tibble(
      dataset_name = dplyr::pull(data_coords, "dataset_name"),
      site_group = base::as.integer(
        vec_location_group[
          dplyr::pull(data_site_locations, "site_location")
        ]
      )
    )

  return(res)
}
