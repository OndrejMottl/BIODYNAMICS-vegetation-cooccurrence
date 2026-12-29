#' @title Load the Presence Data and Predictors of Production Models
#' @description
#' Reads the community, the abiotic predictors and the sites of production
#' models from their stores.
#' @param data_models
#' A data frame with one row per model and the columns `continent_id`,
#' `age`, `store_path` and `target_suffix`.
#' @param read_target_fn
#' Function with the arguments `name` and `store` that reads one target.
#' Default [targets::tar_read_raw()]; injected in tests.
#' @return
#' A tibble with one row per model: `continent_id`, `age` and the list
#' columns `mat_community` (presence/absence), `mat_abiotic` (predictors
#' as fitted, without age) and `vec_sites`.
#' @seealso [build_association_unchanged_communities()]
#' @examples
#' \dontrun{
#' load_association_slice_inputs(data_models = data_models)
#' }
#' @export
load_association_slice_inputs <- function(
  data_models,
  read_target_fn = targets::tar_read_raw
) {
  vec_required_columns <-
    base::c("continent_id", "age", "store_path", "target_suffix")

  assertthat::assert_that(
    base::is.data.frame(data_models) &&
      base::nrow(data_models) > 0L &&
      base::all(vec_required_columns %in% base::names(data_models)),
    msg = stringr::str_c(
      "`data_models` must hold the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.function(read_target_fn),
    msg = "`read_target_fn` must be a function."
  )

  res <-
    data_models |>
    dplyr::select(dplyr::all_of(vec_required_columns)) |>
    dplyr::mutate(
      list_model_input = purrr::map2(
        .x = .data[["target_suffix"]],
        .y = .data[["store_path"]],
        .f = ~ read_target_fn(
          name = stringr::str_c("data_model_input_", .x),
          store = .y
        )
      ),
      mat_community = .data[["list_model_input"]] |>
        purrr::map(
          .f = ~ purrr::chuck(.x, "data_community_to_fit")
        ),
      mat_abiotic = .data[["list_model_input"]] |>
        purrr::map(
          .f = ~ purrr::chuck(.x, "data_abiotic_to_fit") |>
            dplyr::select(-dplyr::any_of("age")) |>
            base::as.matrix()
        ),
      vec_sites = purrr::map2(
        .x = .data[["target_suffix"]],
        .y = .data[["store_path"]],
        .f = ~ read_target_fn(
          name = stringr::str_c("data_sample_ids_", .x),
          store = .y
        ) |>
          dplyr::pull("dataset_name")
      )
    ) |>
    dplyr::select(
      "continent_id",
      "age",
      "mat_community",
      "mat_abiotic",
      "vec_sites"
    ) |>
    tibble::as_tibble()

  return(res)
}
