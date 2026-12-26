#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#          Extract residual association matrices
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Builds one record per expected model (temporal slice, or spatial unit x
#   resolution) with the residual correlation matrix of the fitted sjSDM
#   model, the binary community matrix, samples, sites, coordinates, the
#   selected regularisation and the provenance of the model target. Models
#   that cannot be read get an explicit status. The records are the input
#   of the association-similarity analyses.
# A fossil model whose half-lasso covariance penalty left its matrix nearly
#   empty is represented by its ridge refit, which keeps the penalty
#   strength chosen by cross-validation. The column penalty_form says which
#   model a record holds: "none" (no covariance penalty), "ridge" (refit)
#   or "production_kept" (half-lasso, because ridge is not supported; to be
#   left out of the association analyses).
# Workflow contract:
#   The first component of stage 04, because the pattern components read
#   the penalty form from these records. Run after the paleo spatial and
#   paleo temporal runners and the ridge refits
#   (10_fit_paleo_penalised_ridge.R) complete. Reads
#   stores only: the metadata checksum of every store is compared before
#   and after the run, and any change is fatal. Outdated stores (modern
#   stores until their rebuild, fossil functional types until the trait
#   release) are recorded as outdated_awaiting_rebuild and not read.
#   Writes a latest QS artefact to Outputs/Data, with store paths relative
#   to the project root, and a dated status summary CSV to Outputs/Tables.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

base::source(
  here::here("R/___setup_project___.R")
)

path_output_data <-
  here::here("Outputs/Data")

path_output_tables <-
  here::here("Outputs/Tables")

base::dir.create(
  path = path_output_tables,
  showWarnings = FALSE,
  recursive = TRUE
)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")

# Which stores are read now. Fossil genus and family stores are final;
#   functional types wait for the trait release and modern stores for
#   their rebuild, so their matrices would be replaced.
data_resolution_plan <-
  tibble::tribble(
    ~data_source, ~resolution_id, ~record_status_planned,
    "paleo", "genus", "read",
    "paleo", "family", "read",
    "paleo", "functional_type", "outdated_awaiting_rebuild",
    "modern", "genus", "outdated_awaiting_rebuild",
    "modern", "family", "outdated_awaiting_rebuild",
    "modern", "ft_modern", "outdated_awaiting_rebuild"
  )

path_store_ridge <-
  resolve_pipeline_store_path(
    pipeline_script = here::here(
      "R/Pipelines/pipeline_paleo_penalised_ridge.R"
    ),
    target_store = load_config_value(
      config_id = "project_paleo_penalised_ridge",
      value = "target_store"
    )
  )


#----------------------------------------------------------#
# 1. Build the record index -----
#----------------------------------------------------------#

data_spatial_grid <-
  readr::read_csv(
    file = here::here("Data/Input/spatial_grid.csv"),
    show_col_types = FALSE
  )

data_spatial_store_index <-
  base::c("paleo", "modern") |>
  purrr::map(
    .f = ~ build_spatial_model_store_index(data_source = .x)
  ) |>
  purrr::list_rbind()

data_temporal_stores <-
  load_continental_spatial_grid_rows(
    path_spatial_grid = here::here("Data/Input/spatial_grid.csv")
  ) |>
  dplyr::select(continent_id = "scale_id") |>
  dplyr::mutate(
    store_path = here::here(
      stringr::str_glue(
        "Data/targets/paleo_temporal_{continent_id}/",
        "pipeline_paleo_temporal"
      )
    ),
    store_exists = fs::dir_exists(.data[["store_path"]])
  ) |>
  dplyr::filter(.data[["store_exists"]])

# The coverage table of each store says which route gives each slice its
#   model and how well the slice is covered by data.
data_temporal_slice_index <-
  data_temporal_stores |>
  purrr::pmap(
    .f = ~ {
      data_slice_coverage <-
        targets::tar_read_raw(
          name = "data_temporal_slice_coverage_by_age",
          store = ..2
        )
      list_coverage_thresholds <-
        load_config_value(
          config_id = stringr::str_c("project_paleo_temporal_", ..1),
          value = base::c("temporal_slices", "coverage")
        )
      classify_temporal_slice_coverage(
        data_slice_coverage = data_slice_coverage,
        excellent_min_locations = purrr::chuck(
          list_coverage_thresholds,
          "excellent_min_locations"
        ),
        excellent_min_informative_taxa = purrr::chuck(
          list_coverage_thresholds,
          "excellent_min_informative_taxa"
        )
      ) |>
        dplyr::mutate(
          continent_id = ..1,
          store_path = ..2,
          store_exists = ..3
        ) |>
        dplyr::select(
          "continent_id",
          "store_path",
          "store_exists",
          "age",
          "model_source",
          "coverage_category"
        )
    }
  ) |>
  purrr::list_rbind()

data_record_index <-
  build_association_record_index(
    data_spatial_store_index = data_spatial_store_index,
    data_temporal_slice_index = data_temporal_slice_index,
    data_spatial_grid = data_spatial_grid,
    data_resolution_plan = data_resolution_plan
  )


#----------------------------------------------------------#
# 2. Record store checksums before reading -----
#----------------------------------------------------------#

vec_store_paths_read <-
  data_record_index |>
  dplyr::filter(
    .data[["record_status_planned"]] == "read",
    .data[["store_exists"]]
  ) |>
  dplyr::pull("store_path") |>
  base::unique()

vec_store_paths_compared <-
  base::c(vec_store_paths_read, path_store_ridge)

data_checksums_before <-
  compute_store_metadata_checksums(
    vec_store_paths = vec_store_paths_compared
  )


#----------------------------------------------------------#
# 3. Load the records -----
#----------------------------------------------------------#

list_store_meta <-
  vec_store_paths_read |>
  rlang::set_names() |>
  purrr::map(
    .f = ~ purrr::possibly(
      .f = targets::tar_meta,
      otherwise = NULL
    )(
      fields = base::c("name", "error", "data", "time"),
      complete_only = FALSE,
      store = .x
    )
  )

data_store_provenance <-
  tibble::tibble(
    store_path = vec_store_paths_read,
    vegvault_version = vec_store_paths_read |>
      purrr::map_chr(
        .f = ~ load_store_vegvault_version(
          store_path = .x,
          data_meta = purrr::chuck(list_store_meta, .x)
        )
      )
  )

data_index_read <-
  data_record_index |>
  dplyr::filter(.data[["record_status_planned"]] == "read")

cli::cli_inform(
  c(
    "i" = "Reading {base::nrow(data_index_read)} records from
    {base::length(vec_store_paths_read)} stores."
  )
)

data_records_read <-
  data_index_read |>
  dplyr::select(
    "record_id",
    "store_path",
    "store_exists",
    "model_target_name",
    "input_target_name",
    "sample_ids_target_name",
    "regularization_target_name",
    "related_target_suffix"
  ) |>
  purrr::pmap(
    .f = ~ load_model_association_record(
      store_path = ..2,
      data_meta = if (
        ..3
      ) {
        purrr::chuck(list_store_meta, ..2)
      } else {
        NULL
      },
      model_target_name = ..4,
      input_target_name = ..5,
      sample_ids_target_name = ..6,
      regularization_target_name = ..7,
      related_target_suffix = ..8
    ) |>
      dplyr::mutate(record_id = ..1, .before = 1L)
  ) |>
  purrr::list_rbind()

data_records_not_read <-
  data_record_index |>
  dplyr::filter(.data[["record_status_planned"]] != "read") |>
  dplyr::mutate(
    record_status = .data[["record_status_planned"]],
    status_detail = dplyr::if_else(
      condition = .data[["record_status_planned"]] == "not_possible",
      true = "No model: the slice coverage is not possible.",
      false = "The store is outdated until its rebuild; not read."
    )
  ) |>
  dplyr::select("record_id", "record_status", "status_detail")

data_production_matrix_records <-
  data_record_index |>
  dplyr::left_join(
    dplyr::bind_rows(data_records_read, data_records_not_read),
    by = dplyr::join_by(record_id),
    relationship = "one-to-one",
    unmatched = "error"
  ) |>
  dplyr::left_join(
    data_store_provenance,
    by = dplyr::join_by(store_path),
    relationship = "many-to-one"
  ) |>
  dplyr::select(-"record_status_planned") |>
  # Store paths relative to the project root resolve on every machine.
  dplyr::mutate(
    store_path = base::as.character(
      fs::path_rel(
        path = .data[["store_path"]],
        start = here::here()
      )
    )
  )


#----------------------------------------------------------#
# 4. Put the ridge refits in place of the half-lasso fits -----
#----------------------------------------------------------#

list_ridge_refits <-
  load_association_ridge_refits(
    store_path = path_store_ridge,
    vec_regularization_variants = "ridge"
  )

data_penalty_form <-
  resolve_association_penalty_form(
    data_records = data_production_matrix_records,
    data_ridge_refits = purrr::chuck(list_ridge_refits, "data_refits"),
    data_rescore_comparison = purrr::chuck(
      list_ridge_refits,
      "data_rescore_comparison"
    )
  )

data_association_matrix_records <-
  build_association_ridge_record_set(
    data_records = data_production_matrix_records,
    data_penalty_form = data_penalty_form,
    data_ridge_refits = purrr::chuck(list_ridge_refits, "data_refits"),
    path_ridge_store = base::as.character(
      fs::path_rel(path = path_store_ridge, start = here::here())
    )
  )

print(
  data_association_matrix_records |>
    dplyr::filter(.data[["record_status"]] == "fitted") |>
    dplyr::count(
      .data[["model_family"]],
      .data[["penalty_form"]],
      .data[["penalty_form_reason"]]
    ),
  n = Inf
)


#----------------------------------------------------------#
# 5. Validate and confirm the stores were not changed -----
#----------------------------------------------------------#

validate_association_matrix_records(
  data_records = data_association_matrix_records
)

data_checksums_after <-
  compute_store_metadata_checksums(
    vec_store_paths = vec_store_paths_compared
  )

data_checksums_changed <-
  data_checksums_before |>
  dplyr::inner_join(
    data_checksums_after,
    by = dplyr::join_by(store_path),
    suffix = base::c("_before", "_after"),
    relationship = "one-to-one"
  ) |>
  dplyr::filter(
    !purrr::map2_lgl(
      .x = .data[["meta_md5_before"]],
      .y = .data[["meta_md5_after"]],
      .f = ~ base::identical(.x, .y)
    )
  )

if (
  base::nrow(data_checksums_changed) > 0L
) {
  cli::cli_abort(
    c(
      "Target metadata changed while the stores were read.",
      "x" = "Stores: {dplyr::pull(data_checksums_changed, 'store_path')}."
    )
  )
}


#----------------------------------------------------------#
# 6. Save the artefact and its status summary -----
#----------------------------------------------------------#

RUtilpol::save_latest_file(
  object_to_save = data_association_matrix_records,
  dir = path_output_data,
  prefered_format = "qs"
)

data_association_record_summary <-
  data_association_matrix_records |>
  dplyr::count(
    .data[["model_family"]],
    .data[["tier"]],
    .data[["continent_id"]],
    .data[["resolution_id"]],
    .data[["record_status"]],
    .data[["penalty_form"]],
    name = "n_records"
  )

readr::write_csv(
  x = data_association_record_summary,
  file = base::file.path(
    path_output_tables,
    stringr::str_glue("association_matrix_records_summary_{tag_date}.csv")
  )
)

cli::cli_inform(
  c(
    "v" = "Saved {base::nrow(data_association_matrix_records)} association
    records ({base::sum(data_association_matrix_records[['record_status']]
    == 'fitted')} fitted); store metadata unchanged."
  )
)
