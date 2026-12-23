#' @title Build the Design of the Ridge Cross-Validation Check
#' @description
#' Selects the covariance-penalised production models whose penalty was
#' chosen by their own cross-validation and returns one row per model and
#' cross-validation run: the ridge candidate for every model, plus a rerun
#' of the selected production candidate for each control model.
#' @param data_source_records
#' A data frame of production association records with at least
#' `record_id`, `model_family`, `continent_id`, `tier`, `unit_id`, `age`,
#' `resolution_id`, `record_status`, `n_taxa`, `n_sites`, `lambda_cov`,
#' `candidate_id`, `regularization_source`, `store_path` and
#' `related_target_suffix`.
#' @param list_config
#' A list with `selection` (`resolution_id`, `min_n_taxa`,
#' `regularization_source`, `model_families` and, optionally,
#' `record_ids`), `ridge_candidate` (`candidate_id`, `alpha_cov`),
#' `control_record_ids` and `cv_config_target_names` (one cross-validation
#' configuration target name per model family).
#' @return
#' A tibble with one row per model and run: the descriptive columns of the
#' record (`source_model_id` is its `record_id`), `store_path`,
#' `target_suffix`, `cv_config_target_name`, `candidate_id_production`,
#' `candidate_role` (`"ridge"` or `"control"`), `candidate_id_run` and
#' `alpha_cov_override` (`NA` for a control).
#' @details
#' A model is selected when it is fitted, has the configured resolution,
#' at least `min_n_taxa` taxa, `lambda_cov` above 0 and the configured
#' `regularization_source`, and belongs to one of `model_families`. With
#' `record_ids` the selection is further limited to those records. Every
#' control record must be selected. A control reruns the selected
#' production candidate under its own `candidate_id`, so that its fold
#' scores can be compared with the stored ones.
#' @seealso [fit_association_ridge_cv_model()]
#' @examples
#' \dontrun{
#' build_association_ridge_cv_design(
#'   data_source_records = data_association_records,
#'   list_config = load_active_config_value(
#'     c("association_ridge_cv", "design")
#'   )
#' )
#' }
#' @export
build_association_ridge_cv_design <- function(
  data_source_records,
  list_config
) {
  vec_required_columns <-
    base::c(
      "record_id",
      "model_family",
      "continent_id",
      "tier",
      "unit_id",
      "age",
      "resolution_id",
      "record_status",
      "n_taxa",
      "n_sites",
      "lambda_cov",
      "candidate_id",
      "regularization_source",
      "store_path",
      "related_target_suffix"
    )

  assertthat::assert_that(
    base::is.data.frame(data_source_records),
    base::all(vec_required_columns %in% base::names(data_source_records)),
    msg = stringr::str_c(
      "`data_source_records` must be a data frame with the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.list(list_config),
    base::all(
      base::c(
        "selection",
        "ridge_candidate",
        "control_record_ids",
        "cv_config_target_names"
      ) %in%
        base::names(list_config)
    ),
    msg = stringr::str_c(
      "`list_config` must hold `selection`, `ridge_candidate`, ",
      "`control_record_ids` and `cv_config_target_names`."
    )
  )

  list_selection <-
    purrr::chuck(list_config, "selection")

  list_ridge <-
    purrr::chuck(list_config, "ridge_candidate")

  vec_control_ids <-
    purrr::chuck(list_config, "control_record_ids")

  vec_config_target_names <-
    purrr::chuck(list_config, "cv_config_target_names") |>
    base::unlist()

  alpha_cov_ridge <-
    purrr::chuck(list_ridge, "alpha_cov")

  assertthat::assert_that(
    base::is.numeric(alpha_cov_ridge),
    base::length(alpha_cov_ridge) == 1L,
    alpha_cov_ridge >= 0,
    alpha_cov_ridge <= 1,
    msg = "The ridge `alpha_cov` must be one number in [0, 1]."
  )

  # Without `record_ids`, every model that meets the rule is selected.
  vec_record_ids <-
    purrr::pluck(list_selection, "record_ids")

  data_selected <-
    data_source_records |>
    dplyr::filter(
      .data[["record_status"]] == "fitted",
      .data[["resolution_id"]] ==
        purrr::chuck(list_selection, "resolution_id"),
      .data[["n_taxa"]] >= purrr::chuck(list_selection, "min_n_taxa"),
      .data[["lambda_cov"]] > 0,
      .data[["regularization_source"]] ==
        purrr::chuck(list_selection, "regularization_source"),
      .data[["model_family"]] %in%
        purrr::chuck(list_selection, "model_families"),
      base::is.null(vec_record_ids) |
        .data[["record_id"]] %in% vec_record_ids
    )

  if (
    base::nrow(data_selected) == 0L
  ) {
    cli::cli_abort("No production model meets the selection rule.")
  }

  vec_missing_controls <-
    base::setdiff(vec_control_ids, dplyr::pull(data_selected, "record_id"))

  if (
    base::length(vec_missing_controls) > 0L
  ) {
    cli::cli_abort(
      c(
        "Every control must be a selected model.",
        "x" = "Not selected: {vec_missing_controls}"
      )
    )
  }

  vec_missing_families <-
    base::setdiff(
      dplyr::pull(data_selected, "model_family"),
      base::names(vec_config_target_names)
    )

  if (
    base::length(vec_missing_families) > 0L
  ) {
    cli::cli_abort(
      c(
        "Every model family needs a cross-validation configuration target.",
        "x" = "Missing: {vec_missing_families}"
      )
    )
  }

  data_config_targets <-
    tibble::tibble(
      model_family = base::names(vec_config_target_names),
      cv_config_target_name = base::unname(vec_config_target_names)
    )

  data_models <-
    data_selected |>
    dplyr::select(
      source_model_id = "record_id",
      "model_family",
      "continent_id",
      "tier",
      "unit_id",
      "age",
      "n_taxa",
      "n_sites",
      "store_path",
      target_suffix = "related_target_suffix",
      candidate_id_production = "candidate_id"
    ) |>
    dplyr::left_join(
      data_config_targets,
      by = dplyr::join_by("model_family"),
      relationship = "many-to-one"
    )

  data_ridge <-
    data_models |>
    dplyr::mutate(
      candidate_role = "ridge",
      candidate_id_run = purrr::chuck(list_ridge, "candidate_id"),
      alpha_cov_override = alpha_cov_ridge
    )

  data_control <-
    data_models |>
    dplyr::filter(.data[["source_model_id"]] %in% vec_control_ids) |>
    dplyr::mutate(
      candidate_role = "control",
      candidate_id_run = .data[["candidate_id_production"]],
      alpha_cov_override = NA_real_
    )

  res <-
    dplyr::bind_rows(data_ridge, data_control) |>
    dplyr::arrange(
      .data[["model_family"]],
      .data[["continent_id"]],
      .data[["source_model_id"]],
      .data[["candidate_role"]]
    )

  return(res)
}
