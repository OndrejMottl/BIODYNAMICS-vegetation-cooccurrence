# Association records of two continents and three slices with 40 sites
#   each (the two youngest slices hold all sites, the oldest 30), and the
#   design block of a profile with both split types
build_association_site_group_fixture <- function() {
  data_sites <-
    withr::with_seed(
      seed = 900723L,
      code = tidyr::expand_grid(
        continent_id = base::c("europe", "america"),
        index_site = 1:40
      ) |>
        dplyr::mutate(
          dataset_name = stringr::str_c(
            .data[["continent_id"]],
            "_",
            base::sprintf("%02d", .data[["index_site"]])
          ),
          coord_long = stats::runif(n = dplyr::n(), min = 0, max = 30),
          coord_lat = stats::runif(n = dplyr::n(), min = 40, max = 60)
        )
    )

  vec_taxon_names <-
    stringr::str_c("taxon_", base::letters[1:8])

  data_source_records <-
    tidyr::expand_grid(
      continent_id = base::c("europe", "america"),
      age = base::c(3000, 1000, 2000)
    ) |>
    dplyr::mutate(
      model_family = "paleo_temporal",
      resolution_id = "genus",
      record_status = "fitted",
      lambda_cov = 0,
      related_target_suffix = stringr::str_c("timeslice_", .data[["age"]]),
      record_id = stringr::str_c(
        .data[["continent_id"]],
        "__",
        .data[["related_target_suffix"]]
      ),
      store_path = stringr::str_c("Data/targets/", .data[["continent_id"]]),
      regularization_target_name = stringr::str_c(
        "data_sjsdm_regularization_selection_for_fit_",
        .data[["related_target_suffix"]]
      ),
      data_site_coords = purrr::map2(
        .x = .data[["continent_id"]],
        .y = .data[["age"]],
        .f = ~ data_sites |>
          dplyr::filter(
            .data[["continent_id"]] == .x,
            .data[["index_site"]] <= dplyr::if_else(.y == 3000, 30, 40)
          ) |>
          dplyr::select("dataset_name", "coord_long", "coord_lat")
      ),
      data_sample_ids = purrr::map2(
        .x = .data[["data_site_coords"]],
        .y = .data[["age"]],
        .f = ~ tibble::tibble(
          dataset_name = dplyr::pull(.x, "dataset_name"),
          age = .y
        )
      ),
      mat_community = purrr::imap(
        .x = .data[["data_site_coords"]],
        .f = ~ withr::with_seed(
          seed = 900723L + .y,
          code = base::matrix(
            data = stats::rbinom(
              n = base::nrow(.x) * 8L,
              size = 1L,
              prob = 0.5
            ),
            ncol = 8L,
            dimnames = base::list(
              dplyr::pull(.x, "dataset_name"),
              vec_taxon_names
            )
          )
        )
      )
    )

  list_config <-
    base::list(
      model_family = "paleo_temporal",
      resolution_id = "genus",
      continents = base::c("europe", "america"),
      ages = base::c(1000, 2000, 3000),
      seed = 900723L,
      config_target_name = "config_model_fitting",
      max_site_distance_km = 0,
      split_types = base::list(
        sites = base::list(
          seeds = 1:2,
          flag_regions_left_out = TRUE
        ),
        blocks = base::list(
          seeds = 11L,
          n_blocks = 10L,
          flag_regions_left_out = FALSE
        )
      ),
      regions = base::list(
        n_strips = 2L,
        n_regions_per_strip = 2L,
        left_out = 1:4
      )
    )

  res <-
    base::list(
      data_source_records = data_source_records,
      list_config = list_config
    )

  return(res)
}
