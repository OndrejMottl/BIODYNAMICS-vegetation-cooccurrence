#' @title Build the Design of the Refits on Groups of Sites
#' @description
#' Lists one refit per slice, division and group of sites, and one more
#' per region that is left out.
#' @param data_source_records
#' Association records with one row per model and the columns `record_id`,
#' `model_family`, `continent_id`, `resolution_id`, `age`, `store_path`,
#' `related_target_suffix`, `regularization_target_name`, `record_status`
#' and `lambda_cov`.
#' @param list_config
#' The design block of the profile; see
#' [build_association_site_group_table()]. It also holds `seed`,
#' `config_target_name`, `flag_regions_left_out` per split type, and
#' `left_out` in the block `regions`: the regions to leave out. The
#' optional `ages_refitted` restricts the refits to some of the `ages`,
#' while all ages define the sites.
#' @return
#' A tibble with one row per refit and the columns that
#' [fit_association_site_group_model()] reads. `region_left_out` is `NA`
#' for the refit on all sites of the group. Refits with a region left out
#' exist only for split types with `flag_regions_left_out`.
#' @details
#' Every slice must be fitted without a covariance penalty in production,
#' because association strength is comparable only within one penalty form;
#' any other slice stops the function.
#' @seealso [build_association_site_group_table()],
#'   [fit_association_site_group_model()]
#' @examples
#' \dontrun{
#' build_association_site_group_design(
#'   data_source_records = data_source_records,
#'   list_config = list_config
#' )
#' }
#' @export
build_association_site_group_design <- function(
  data_source_records,
  list_config
) {
  vec_required_columns <-
    base::c(
      "record_id",
      "model_family",
      "continent_id",
      "resolution_id",
      "age",
      "store_path",
      "related_target_suffix",
      "regularization_target_name",
      "record_status",
      "lambda_cov"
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
      "seed",
      "config_target_name"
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

  vec_ages_refitted <-
    purrr::pluck(
      list_config,
      "ages_refitted",
      .default = purrr::chuck(list_config, "ages")
    )

  data_models <-
    data_source_records |>
    dplyr::filter(
      .data[["model_family"]] ==
        purrr::chuck(list_config, "model_family"),
      .data[["resolution_id"]] ==
        purrr::chuck(list_config, "resolution_id"),
      .data[["continent_id"]] %in%
        purrr::chuck(list_config, "continents"),
      .data[["age"]] %in% vec_ages_refitted
    )

  data_models_fitted <-
    dplyr::filter(data_models, .data[["record_status"]] == "fitted")

  n_slices_expected <-
    base::length(purrr::chuck(list_config, "continents")) *
    base::length(vec_ages_refitted)

  if (
    base::nrow(data_models) != n_slices_expected ||
      base::nrow(data_models_fitted) != n_slices_expected
  ) {
    cli::cli_abort(
      c(
        "Every slice of the design needs one fitted production model.",
        "x" = "{base::nrow(data_models_fitted)} fitted models for
        {n_slices_expected} slices."
      )
    )
  }

  vec_models_penalised <-
    data_models_fitted |>
    dplyr::filter(!.data[["lambda_cov"]] %in% 0) |>
    dplyr::pull("record_id")

  if (
    base::length(vec_models_penalised) > 0L
  ) {
    cli::cli_abort(
      c(
        "Every slice of the design must have no covariance penalty.",
        "x" = "{vec_models_penalised}"
      )
    )
  }

  vec_regions_left_out <-
    base::as.integer(purrr::chuck(list_config, "regions", "left_out"))

  data_divisions <-
    purrr::chuck(list_config, "split_types") |>
    purrr::map(
      .f = ~ tidyr::expand_grid(
        division = base::seq_along(purrr::chuck(.x, "seeds")),
        site_group = 1:2,
        region_left_out = if (
          purrr::chuck(.x, "flag_regions_left_out")
        ) {
          base::c(NA_integer_, vec_regions_left_out)
        } else {
          NA_integer_
        }
      )
    ) |>
    purrr::list_rbind(names_to = "split_type")

  res <-
    data_models_fitted |>
    dplyr::arrange(.data[["continent_id"]], .data[["age"]]) |>
    dplyr::select(
      source_model_id = "record_id",
      "continent_id",
      "age",
      "store_path",
      target_suffix = "related_target_suffix",
      selection_target_name = "regularization_target_name"
    ) |>
    tidyr::expand_grid(data_divisions) |>
    # The refits on whole groups come first: they give the estimates.
    dplyr::arrange(!base::is.na(.data[["region_left_out"]])) |>
    dplyr::mutate(
      replicate_type = dplyr::if_else(
        condition = base::is.na(.data[["region_left_out"]]),
        true = "site_group",
        false = "site_group_region_left_out"
      ),
      replicate_id = stringr::str_c(
        .data[["source_model_id"]],
        "__",
        .data[["split_type"]],
        "_",
        .data[["division"]],
        "__group_",
        .data[["site_group"]],
        dplyr::if_else(
          condition = base::is.na(.data[["region_left_out"]]),
          true = "",
          false = stringr::str_c(
            "__without_region_",
            .data[["region_left_out"]]
          )
        )
      ),
      seed = base::as.integer(purrr::chuck(list_config, "seed")),
      subset_fraction = NA_real_,
      subset_seed = NA_integer_,
      config_target_name = purrr::chuck(list_config, "config_target_name")
    ) |>
    dplyr::relocate("replicate_id", "source_model_id", "replicate_type")

  return(res)
}
