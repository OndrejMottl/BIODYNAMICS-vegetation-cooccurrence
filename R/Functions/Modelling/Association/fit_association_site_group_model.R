#' @title Refit a Production Association Model on One Group of Sites
#' @description
#' Refits a production sjSDM model on the sites of one group, optionally
#' without one region, with the production regularisation, fitting budget
#' and seed, and returns the record of the refit.
#' @param data_design_row
#' A one-row data frame from [build_association_site_group_design()].
#' @param data_site_groups
#' The table from [build_association_site_group_table()].
#' @param max_linear_trend_slope,max_median_diff
#' Convergence thresholds passed to [fit_association_replicate_model()].
#' Defaults `0.01` and `1`.
#' @param mat_community
#' Presence/absence matrix that replaces the production community of the
#' slice, or `NULL` (default). Used for checks on invented data.
#' @param device
#' Character scalar, the device of the fit. Default `"gpu"`.
#' @param read_target_fn
#' Function with the arguments `name` and `store` that reads one target.
#' Default [targets::tar_read_raw()]; injected in tests.
#' @param fit_fn
#' The model-fitting function. Default [fit_jsdm_model()]; injected in
#' tests.
#' @return
#' A one-row tibble from [fit_association_replicate_model()], with
#' `model_source` `"association_site_groups"` and the list column
#' `vec_n_minority`: per fitted taxon, the smaller of its number of
#' presences and its number of absences in the group.
#' @details
#' [fit_association_replicate_model()] does the refit unchanged; only the
#' samples it reads are restricted. The production store is only read.
#' @seealso [prepare_association_site_group_input()],
#'   [compute_association_slice_similarity()]
#' @examples
#' \dontrun{
#' fit_association_site_group_model(
#'   data_design_row = data_design[1, ],
#'   data_site_groups = data_site_groups
#' )
#' }
#' @export
fit_association_site_group_model <- function(
  data_design_row,
  data_site_groups,
  max_linear_trend_slope = 0.01,
  max_median_diff = 1,
  mat_community = NULL,
  device = "gpu",
  read_target_fn = targets::tar_read_raw,
  fit_fn = fit_jsdm_model
) {
  vec_required_columns <-
    base::c(
      "replicate_id",
      "continent_id",
      "split_type",
      "division",
      "site_group",
      "region_left_out",
      "store_path",
      "target_suffix"
    )

  assertthat::assert_that(
    base::is.data.frame(data_design_row) &&
      base::nrow(data_design_row) == 1L &&
      base::all(vec_required_columns %in% base::names(data_design_row)),
    msg = stringr::str_c(
      "`data_design_row` must be one row with the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  vec_group_columns <-
    base::c(
      "continent_id",
      "split_type",
      "division",
      "dataset_name",
      "site_group",
      "site_region"
    )

  assertthat::assert_that(
    base::is.data.frame(data_site_groups) &&
      base::all(vec_group_columns %in% base::names(data_site_groups)),
    msg = stringr::str_c(
      "`data_site_groups` must hold the columns ",
      stringr::str_c(vec_group_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.function(read_target_fn),
    base::is.function(fit_fn),
    msg = "`read_target_fn` and `fit_fn` must be functions."
  )

  store_path <-
    dplyr::pull(data_design_row, "store_path")

  target_suffix <-
    dplyr::pull(data_design_row, "target_suffix")

  input_target_name <-
    stringr::str_c("data_model_input_", target_suffix)

  sample_ids_target_name <-
    stringr::str_c("data_sample_ids_", target_suffix)

  data_sites_division <-
    data_site_groups |>
    dplyr::semi_join(
      data_design_row,
      by = dplyr::join_by("continent_id", "split_type", "division")
    )

  vec_sample_sites <-
    read_target_fn(
      name = sample_ids_target_name,
      store = store_path
    ) |>
    dplyr::pull("dataset_name")

  vec_sites_unknown <-
    base::setdiff(
      vec_sample_sites,
      dplyr::pull(data_sites_division, "dataset_name")
    )

  if (
    base::length(vec_sites_unknown) > 0L
  ) {
    cli::cli_abort(
      c(
        "{base::length(vec_sites_unknown)} site{?s} of the model
        {?has/have} no group.",
        "i" = "Rebuild the site groups from the records of these models."
      )
    )
  }

  vec_sites_kept <-
    data_sites_division |>
    dplyr::filter(
      .data[["site_group"]] == dplyr::pull(data_design_row, "site_group"),
      !.data[["site_region"]] %in%
        dplyr::pull(data_design_row, "region_left_out")
    ) |>
    dplyr::pull("dataset_name")

  vec_sample_index <-
    base::which(vec_sample_sites %in% vec_sites_kept)

  data_model_input_group <-
    prepare_association_site_group_input(
      data_model_input = read_target_fn(
        name = input_target_name,
        store = store_path
      ),
      vec_sample_index = vec_sample_index,
      mat_community = mat_community
    )

  # The replicate refit is called unchanged; only the samples it reads are
  #   restricted, so every other argument is that of the production fit.
  data_record <-
    fit_association_replicate_model(
      data_design_row = data_design_row,
      max_linear_trend_slope = max_linear_trend_slope,
      max_median_diff = max_median_diff,
      device = device,
      read_target_fn = function(name, store) {
        if (
          base::identical(name, input_target_name)
        ) {
          return(data_model_input_group)
        }

        target_value <-
          read_target_fn(name = name, store = store)

        if (
          base::identical(name, sample_ids_target_name)
        ) {
          return(dplyr::slice(target_value, vec_sample_index))
        }

        return(target_value)
      },
      fit_fn = fit_fn
    )

  vec_n_presences <-
    base::colSums(
      purrr::chuck(data_model_input_group, "data_community_to_fit")
    )

  vec_n_minority <-
    base::pmin(
      vec_n_presences,
      base::length(vec_sample_index) - vec_n_presences
    )

  res <-
    data_record |>
    dplyr::mutate(
      model_source = "association_site_groups",
      vec_n_minority = base::list(vec_n_minority)
    )

  return(res)
}
