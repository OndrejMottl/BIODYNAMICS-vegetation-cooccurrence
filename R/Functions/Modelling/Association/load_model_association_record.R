#' @title Load the Association Record of One Fitted Model
#' @description
#' Reads one model and its data from a targets store and returns one
#' record with the residual correlation matrix, the binary community
#' matrix it was fitted to, the samples and sites, the selected
#' regularisation and the provenance of the model target. A model that is
#' not available gets an explicit status instead of an error.
#' @param store_path
#' A single character string, the path to the targets store.
#' @param data_meta
#' The store metadata, as returned by
#' `targets::tar_meta(fields = c("name", "error", "data", "time"),
#' complete_only = FALSE)`, with at least the columns `name` and `error`;
#' or `NULL` when the store has no readable metadata.
#' @param model_target_name
#' A single character string, the name of the fitted model target.
#' @param input_target_name
#' A single character string, the name of the model-input target (a list
#' with `data_community_to_fit`).
#' @param sample_ids_target_name
#' A single character string, the name of the sample-ID target (a data
#' frame with `dataset_name` and `age`, one row per sample).
#' @param regularization_target_name
#' A single character string, the name of the regularisation-selection
#' target, or `NA` when the store has none.
#' @param coords_target_name
#' A single character string, the name of the site-coordinate target (a
#' data frame with `coord_long` and `coord_lat` and the site names as row
#' names). Defaults to `"data_coords"`.
#' @param related_target_suffix
#' A single character string, the target-name suffix of the record (for
#' example `"genus"` or `"timeslice_500"`), or `NA`. Errored targets with
#' this suffix are listed in `other_error_targets`.
#' @param read_target_fn
#' Function used to load one target. Defaults to [targets::tar_read_raw()].
#' @return
#' A one-row tibble with the columns `record_status`, `status_detail`,
#' `vec_taxon_names`, `mat_residual_correlation`, `mat_community`,
#' `data_sample_ids`, `data_site_coords` (list columns, `NULL` unless the
#' model is fitted), `n_sites`, `n_samples`, `n_taxa`, `n_latent`,
#' `model_seed`, the regularisation columns `candidate_id`, `lambda_cov`,
#' `alpha_cov`, `lambda_coef`, `alpha_coef`, `lambda_spatial`,
#' `alpha_spatial`, `regularization_source`, `source_tier` and
#' `selection_status`, and `model_target_hash`, `model_built_at` and
#' `other_error_targets`.
#' @details
#' The status comes from the metadata record of the model target itself:
#' \describe{
#'   \item{`"store_missing"`}{`data_meta` is `NULL`.}
#'   \item{`"model_target_missing"`}{The store has no record of the model
#'     target.}
#'   \item{`"model_target_error"`}{The model target records an error; the
#'     message is in `status_detail`.}
#'   \item{`"infeasible_by_design"`}{The model is `NULL` and the
#'     regularisation selection says `"full_model_infeasible"`.}
#'   \item{`"model_null"`}{The model is `NULL` for any other reason.}
#'   \item{`"fitted"`}{The model is available; the record holds its data.}
#' }
#' Errors of other targets do not change the status, because a store can
#' keep error records of targets that the pipeline no longer defines; the
#' errored targets that share the record's suffix are listed in
#' `other_error_targets` instead. The residual correlation is computed by
#' [compute_sjsdm_residual_correlation()]. When the regularisation target
#' cannot be read, the regularisation columns are `NA` and
#' `regularization_source` says why: `"not_recorded"` when the store has
#' no selection target (`regularization_target_name` is `NA`),
#' `"selection_unavailable"` when the named target is missing or errored,
#' and `NA` when the model itself cannot be read. A fitted record labelled
#' `"selection_unavailable"` is returned, but
#' [validate_association_matrix_records()] rejects it, because a fitted
#' record without its regularisation cannot be compared with other
#' records. `n_latent` is the number
#' of latent dimensions (columns of `sigma`). `model_target_hash` is the
#' `data` field and `model_built_at` the `time` field of the model's
#' metadata. A fitted model whose input or sample-ID target is not
#' available is an error, because its record could not be checked.
#' @seealso [build_association_record_index()],
#' [validate_association_matrix_records()]
#' @examples
#' \dontrun{
#' path_store <-
#'   here::here("Data/targets/paleo_temporal_europe/pipeline_paleo_temporal")
#' load_model_association_record(
#'   store_path = path_store,
#'   data_meta = targets::tar_meta(
#'     fields = c("name", "error", "data", "time"),
#'     complete_only = FALSE,
#'     store = path_store
#'   ),
#'   model_target_name = "mod_jsdm_selected_timeslice_500",
#'   input_target_name = "data_model_input_timeslice_500",
#'   sample_ids_target_name = "data_sample_ids_timeslice_500",
#'   regularization_target_name =
#'     "data_sjsdm_regularization_selection_for_fit_timeslice_500",
#'   related_target_suffix = "timeslice_500"
#' )
#' }
#' @export
load_model_association_record <- function(
    store_path,
    data_meta,
    model_target_name,
    input_target_name,
    sample_ids_target_name,
    regularization_target_name = NA_character_,
    coords_target_name = "data_coords",
    related_target_suffix = NA_character_,
    read_target_fn = targets::tar_read_raw) {
  assertthat::assert_that(
    assertthat::is.string(store_path),
    msg = "`store_path` must be a single character string."
  )

  assertthat::assert_that(
    base::is.null(data_meta) ||
      (base::is.data.frame(data_meta) &&
        base::all(base::c("name", "error") %in% base::colnames(data_meta))),
    msg = "`data_meta` must be NULL or a data frame with `name` and `error`."
  )

  assertthat::assert_that(
    base::all(
      base::list(
        model_target_name,
        input_target_name,
        sample_ids_target_name,
        coords_target_name
      ) |>
        purrr::map_lgl(
          .f = ~ assertthat::is.string(.x) && !base::is.na(.x)
        )
    ),
    msg = stringr::str_c(
      "`model_target_name`, `input_target_name`, ",
      "`sample_ids_target_name` and `coords_target_name` must be single ",
      "non-missing character strings."
    )
  )

  assertthat::assert_that(
    base::is.character(regularization_target_name) &&
      base::length(regularization_target_name) == 1L,
    msg = "`regularization_target_name` must be a single string or NA."
  )

  assertthat::assert_that(
    base::is.character(related_target_suffix) &&
      base::length(related_target_suffix) == 1L,
    msg = "`related_target_suffix` must be a single string or NA."
  )

  assertthat::assert_that(
    base::is.function(read_target_fn),
    msg = "`read_target_fn` must be a function."
  )

  vec_regularization_fields <-
    base::c(
      "candidate_id",
      "lambda_cov",
      "alpha_cov",
      "lambda_coef",
      "alpha_coef",
      "lambda_spatial",
      "alpha_spatial",
      "regularization_source",
      "source_tier",
      "selection_status"
    )

  vec_character_fields <-
    base::c(
      "candidate_id",
      "regularization_source",
      "source_tier",
      "selection_status"
    )

  # Metadata of the model target alone decides its status.
  data_model_meta <-
    if (
      base::is.null(data_meta)
    ) {
      NULL
    } else {
      data_meta |>
        dplyr::filter(.data[["name"]] == .env[["model_target_name"]])
    }

  text_model_error <-
    if (
      !base::is.null(data_model_meta) &&
        base::nrow(data_model_meta) > 0L
    ) {
      dplyr::pull(data_model_meta, "error") |>
        purrr::chuck(1L)
    } else {
      NA_character_
    }

  flag_model_errored <-
    !base::is.na(text_model_error) &&
    base::nzchar(text_model_error)

  record_status_meta <-
    if (
      base::is.null(data_meta)
    ) {
      "store_missing"
    } else if (
      base::nrow(data_model_meta) == 0L
    ) {
      "model_target_missing"
    } else if (
      flag_model_errored
    ) {
      "model_target_error"
    } else {
      "readable"
    }

  mod_sjsdm <-
    if (
      record_status_meta == "readable"
    ) {
      read_target_fn(
        name = model_target_name,
        store = store_path
      )
    } else {
      NULL
    }

  flag_read_regularization <-
    record_status_meta == "readable" &&
    !base::is.na(regularization_target_name) &&
    has_target_succeeded(
      data_meta = data_meta,
      target_name = regularization_target_name
    )

  data_regularization <-
    if (
      flag_read_regularization
    ) {
      read_target_fn(
        name = regularization_target_name,
        store = store_path
      )
    } else {
      NULL
    }

  list_regularization <-
    vec_regularization_fields |>
    rlang::set_names() |>
    purrr::map(
      .f = ~ {
        value_missing <-
          if (
            .x %in% vec_character_fields
          ) {
            NA_character_
          } else {
            NA_real_
          }
        if (
          !base::is.data.frame(data_regularization) ||
            base::nrow(data_regularization) == 0L ||
            !.x %in% base::colnames(data_regularization)
        ) {
          return(value_missing)
        }
        value_field <-
          dplyr::pull(data_regularization, .x) |>
          purrr::chuck(1L)
        if (
          .x %in% vec_character_fields
        ) {
          return(base::as.character(value_field))
        }
        return(base::as.numeric(value_field))
      }
    )

  # A readable model without selection says why: the store defines no
  #   selection target, or the named target is missing or errored.
  regularization_source_missing <-
    if (
      record_status_meta != "readable"
    ) {
      NA_character_
    } else if (
      base::is.na(regularization_target_name)
    ) {
      "not_recorded"
    } else {
      "selection_unavailable"
    }

  list_regularization_recorded <-
    if (
      base::is.data.frame(data_regularization)
    ) {
      list_regularization
    } else {
      purrr::list_modify(
        list_regularization,
        regularization_source = regularization_source_missing
      )
    }

  record_status <-
    dplyr::case_when(
      record_status_meta != "readable" ~ record_status_meta,
      !base::is.null(mod_sjsdm) ~ "fitted",
      base::isTRUE(
        purrr::chuck(list_regularization, "selection_status") ==
          "full_model_infeasible"
      ) ~ "infeasible_by_design",
      .default = "model_null"
    )

  status_detail <-
    dplyr::case_when(
      record_status == "store_missing" ~
        "The store has no readable target metadata.",
      record_status == "model_target_missing" ~
        stringr::str_c("No metadata record of ", model_target_name, "."),
      record_status == "model_target_error" ~ text_model_error,
      record_status == "infeasible_by_design" ~
        "The full model is infeasible by design; the model is NULL.",
      record_status == "model_null" ~
        "The model target is NULL.",
      .default = NA_character_
    )

  flag_fitted <-
    record_status == "fitted"

  if (
    flag_fitted
  ) {
    vec_unavailable_inputs <-
      base::c(input_target_name, sample_ids_target_name) |>
      purrr::discard(
        .p = ~ has_target_succeeded(
          data_meta = data_meta,
          target_name = .x
        )
      )

    if (
      base::length(vec_unavailable_inputs) > 0L
    ) {
      cli::cli_abort(
        c(
          "The fitted model {model_target_name} has unavailable inputs.",
          "x" = "Not available: {vec_unavailable_inputs}.",
          "i" = "Store: {store_path}."
        )
      )
    }
  }

  mat_residual_correlation <-
    if (
      flag_fitted
    ) {
      compute_sjsdm_residual_correlation(mod_sjsdm = mod_sjsdm)
    } else {
      NULL
    }

  mat_community <-
    if (
      flag_fitted
    ) {
      read_target_fn(
        name = input_target_name,
        store = store_path
      ) |>
        purrr::chuck("data_community_to_fit")
    } else {
      NULL
    }

  data_sample_ids <-
    if (
      flag_fitted
    ) {
      read_target_fn(
        name = sample_ids_target_name,
        store = store_path
      ) |>
        tibble::as_tibble()
    } else {
      NULL
    }

  data_coords_raw <-
    if (
      flag_fitted &&
        has_target_succeeded(
          data_meta = data_meta,
          target_name = coords_target_name
        )
    ) {
      read_target_fn(
        name = coords_target_name,
        store = store_path
      )
    } else {
      NULL
    }

  data_coords_by_site <-
    if (
      base::is.data.frame(data_coords_raw) &&
        base::all(
          base::c("coord_long", "coord_lat") %in%
            base::colnames(data_coords_raw)
        )
    ) {
      tibble::tibble(
        dataset_name = base::rownames(data_coords_raw),
        coord_long = dplyr::pull(data_coords_raw, "coord_long"),
        coord_lat = dplyr::pull(data_coords_raw, "coord_lat")
      ) |>
        dplyr::distinct(.data[["dataset_name"]], .keep_all = TRUE)
    } else {
      tibble::tibble(
        dataset_name = base::character(),
        coord_long = base::numeric(),
        coord_lat = base::numeric()
      )
    }

  data_site_coords <-
    if (
      flag_fitted
    ) {
      tibble::tibble(
        dataset_name = data_sample_ids |>
          dplyr::pull("dataset_name") |>
          base::unique()
      ) |>
        dplyr::left_join(
          data_coords_by_site,
          by = dplyr::join_by(dataset_name),
          relationship = "one-to-one"
        )
    } else {
      NULL
    }

  data_model_meta_row <-
    if (
      !base::is.null(data_model_meta) &&
        base::nrow(data_model_meta) > 0L
    ) {
      dplyr::slice(data_model_meta, 1L)
    } else {
      NULL
    }

  model_target_hash <-
    if (
      !base::is.null(data_model_meta_row) &&
        "data" %in% base::colnames(data_model_meta_row)
    ) {
      dplyr::pull(data_model_meta_row, "data") |>
        base::as.character()
    } else {
      NA_character_
    }

  model_built_at <-
    if (
      !base::is.null(data_model_meta_row) &&
        "time" %in% base::colnames(data_model_meta_row)
    ) {
      dplyr::pull(data_model_meta_row, "time") |>
        base::as.POSIXct(tz = "UTC")
    } else {
      base::as.POSIXct(NA_character_, tz = "UTC")
    }

  vec_other_error_targets <-
    if (
      base::is.null(data_meta) ||
        base::is.na(related_target_suffix)
    ) {
      base::character()
    } else {
      data_meta |>
        dplyr::filter(
          !base::is.na(.data[["error"]]),
          base::nzchar(.data[["error"]]),
          .data[["name"]] != .env[["model_target_name"]],
          stringr::str_ends(
            .data[["name"]],
            stringr::fixed(
              stringr::str_c("_", related_target_suffix)
            )
          )
        ) |>
        dplyr::pull("name") |>
        base::sort()
    }

  list_counts <-
    if (
      flag_fitted
    ) {
      base::list(
        n_sites = base::nrow(data_site_coords),
        n_samples = base::nrow(mat_community),
        n_taxa = base::ncol(mat_community),
        n_latent = base::ncol(purrr::chuck(mod_sjsdm, "sigma")),
        model_seed = purrr::pluck(
          mod_sjsdm,
          "seed",
          .default = NA_real_
        ) |>
          base::as.numeric()
      )
    } else {
      base::list(
        n_sites = NA_integer_,
        n_samples = NA_integer_,
        n_taxa = NA_integer_,
        n_latent = NA_integer_,
        model_seed = NA_real_
      )
    }

  vec_taxon_names <-
    if (
      flag_fitted
    ) {
      base::rownames(mat_residual_correlation)
    } else {
      NULL
    }

  other_error_targets <-
    if (
      base::length(vec_other_error_targets) > 0L
    ) {
      stringr::str_c(vec_other_error_targets, collapse = ", ")
    } else {
      NA_character_
    }

  res <-
    tibble::tibble(
      record_status = record_status,
      status_detail = status_detail,
      vec_taxon_names = base::list(vec_taxon_names),
      mat_residual_correlation = base::list(mat_residual_correlation),
      mat_community = base::list(mat_community),
      data_sample_ids = base::list(data_sample_ids),
      data_site_coords = base::list(data_site_coords),
      !!!list_counts,
      !!!list_regularization_recorded,
      model_target_hash = model_target_hash,
      model_built_at = model_built_at,
      other_error_targets = other_error_targets
    )

  return(res)
}
