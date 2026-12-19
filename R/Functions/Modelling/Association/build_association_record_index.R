#' @title Build the Index of Expected Association Records
#' @description
#' Combines the spatial store index and the temporal slice index into one
#' row per expected model (spatial unit x resolution, or temporal slice),
#' with the unit centroid, the planned record status and the store targets
#' that hold the model and its data.
#' @param data_spatial_store_index
#' Data frame as returned by [build_spatial_model_store_index()] (columns
#' `data_source`, `scale`, `scale_id`, `pipeline_name`, `store_path`,
#' `store_exists`), possibly for both data sources. May have zero rows.
#' @param data_temporal_slice_index
#' Data frame with one row per temporal slice and the columns
#' `continent_id`, `store_path`, `store_exists`, `age`, `model_source`
#' (`"main"`, `"low_coverage"` or `"none"`) and `coverage_category`
#' (`NA` when unknown). May have zero rows.
#' @param data_spatial_grid
#' Data frame of the spatial grid with the columns `scale_id`,
#' `continent_id`, `x_min`, `x_max`, `y_min` and `y_max`, as read from
#' `Data/Input/spatial_grid.csv`.
#' @param data_resolution_plan
#' Data frame with the columns `data_source` (`"paleo"` or `"modern"`),
#' `resolution_id` and `record_status_planned` (`"read"` or
#' `"outdated_awaiting_rebuild"`). Each spatial store gets one row per
#' resolution planned for its data source.
#' @param temporal_target_naming
#' A single character string passed to
#' [resolve_association_record_targets()] for the temporal records:
#' `"current"` (default) or `"june_archive"`.
#' @return
#' A tibble with one row per expected record and the columns `record_id`,
#' `model_family`, `continent_id`, `tier`, `unit_id`, `resolution_id`,
#' `age`, `model_source`, `coverage_category`, `record_status_planned`,
#' `store_path`, `store_exists`, `unit_centroid_long`, `unit_centroid_lat`,
#' `model_target_name`, `input_target_name`, `sample_ids_target_name`,
#' `regularization_target_name` and `related_target_suffix`.
#' @details
#' Temporal records are fossil genus models whose extent is the continent,
#' so their tier is `"continental"`, their unit is the continent, and
#' their centroid is that of the continental bounding box. A temporal
#' slice without a model (`model_source` `"none"`) is planned as
#' `"not_possible"`. The centroid is the midpoint of the unit's bounding
#' box. `record_id` is unique and joins the parts of the key with `"__"`.
#' `related_target_suffix` is the target-name suffix shared by the
#' record's targets (the resolution, or `timeslice_<age>`).
#' @seealso [resolve_association_record_targets()],
#' [load_model_association_record()]
#' @examples
#' \dontrun{
#' data_resolution_plan <-
#'   tibble::tribble(
#'     ~data_source, ~resolution_id, ~record_status_planned,
#'     "paleo", "genus", "read",
#'     "modern", "genus", "outdated_awaiting_rebuild"
#'   )
#' build_association_record_index(
#'   data_spatial_store_index = build_spatial_model_store_index(
#'     data_source = "paleo"
#'   ),
#'   data_temporal_slice_index = data_temporal_slice_index,
#'   data_spatial_grid = readr::read_csv(
#'     here::here("Data/Input/spatial_grid.csv")
#'   ),
#'   data_resolution_plan = data_resolution_plan
#' )
#' }
#' @export
build_association_record_index <- function(
    data_spatial_store_index,
    data_temporal_slice_index,
    data_spatial_grid,
    data_resolution_plan,
    temporal_target_naming = "current") {
  vec_spatial_columns <-
    base::c("data_source", "scale", "scale_id", "store_path", "store_exists")

  assertthat::assert_that(
    base::is.data.frame(data_spatial_store_index) &&
      base::all(
        vec_spatial_columns %in% base::colnames(data_spatial_store_index)
      ),
    msg = stringr::str_c(
      "`data_spatial_store_index` must be a data frame with columns: ",
      stringr::str_c(vec_spatial_columns, collapse = ", "),
      "."
    )
  )

  vec_temporal_columns <-
    base::c(
      "continent_id",
      "store_path",
      "store_exists",
      "age",
      "model_source",
      "coverage_category"
    )

  assertthat::assert_that(
    base::is.data.frame(data_temporal_slice_index) &&
      base::all(
        vec_temporal_columns %in% base::colnames(data_temporal_slice_index)
      ),
    msg = stringr::str_c(
      "`data_temporal_slice_index` must be a data frame with columns: ",
      stringr::str_c(vec_temporal_columns, collapse = ", "),
      "."
    )
  )

  vec_grid_columns <-
    base::c("scale_id", "continent_id", "x_min", "x_max", "y_min", "y_max")

  assertthat::assert_that(
    base::is.data.frame(data_spatial_grid) &&
      base::all(vec_grid_columns %in% base::colnames(data_spatial_grid)),
    msg = stringr::str_c(
      "`data_spatial_grid` must be a data frame with columns: ",
      stringr::str_c(vec_grid_columns, collapse = ", "),
      "."
    )
  )

  assertthat::assert_that(
    base::is.data.frame(data_resolution_plan) &&
      base::all(
        base::c("data_source", "resolution_id", "record_status_planned") %in%
          base::colnames(data_resolution_plan)
      ) &&
      base::all(
        data_resolution_plan[["record_status_planned"]] %in%
          base::c("read", "outdated_awaiting_rebuild")
      ),
    msg = stringr::str_c(
      "`data_resolution_plan` must have columns data_source, ",
      "resolution_id and record_status_planned (read or ",
      "outdated_awaiting_rebuild)."
    )
  )

  assertthat::assert_that(
    base::nrow(data_spatial_store_index) +
      base::nrow(data_temporal_slice_index) > 0L,
    msg = "At least one spatial store or temporal slice is required."
  )

  data_grid_centroids <-
    data_spatial_grid |>
    dplyr::mutate(
      unit_centroid_long = (.data[["x_min"]] + .data[["x_max"]]) / 2,
      unit_centroid_lat = (.data[["y_min"]] + .data[["y_max"]]) / 2
    ) |>
    dplyr::select(
      "scale_id",
      "continent_id",
      "unit_centroid_long",
      "unit_centroid_lat"
    ) |>
    dplyr::distinct()

  data_spatial_records <-
    data_spatial_store_index |>
    dplyr::select(dplyr::all_of(vec_spatial_columns)) |>
    dplyr::inner_join(
      data_resolution_plan |>
        dplyr::select(
          "data_source",
          "resolution_id",
          "record_status_planned"
        ),
      by = dplyr::join_by(data_source),
      relationship = "many-to-many"
    ) |>
    dplyr::left_join(
      data_grid_centroids,
      by = dplyr::join_by(scale_id),
      relationship = "many-to-one"
    ) |>
    dplyr::mutate(
      model_family = stringr::str_c(.data[["data_source"]], "_spatial"),
      tier = .data[["scale"]],
      unit_id = .data[["scale_id"]],
      age = NA_real_,
      model_source = "main",
      coverage_category = NA_character_,
      related_target_suffix = .data[["resolution_id"]]
    )

  data_temporal_records <-
    data_temporal_slice_index |>
    dplyr::select(dplyr::all_of(vec_temporal_columns)) |>
    dplyr::mutate(
      age = base::as.numeric(.data[["age"]]),
      coverage_category = base::as.character(.data[["coverage_category"]])
    ) |>
    dplyr::left_join(
      data_grid_centroids |>
        dplyr::filter(.data[["scale_id"]] == .data[["continent_id"]]) |>
        dplyr::select(-"scale_id"),
      by = dplyr::join_by(continent_id),
      relationship = "many-to-one"
    ) |>
    dplyr::mutate(
      model_family = "paleo_temporal",
      tier = "continental",
      unit_id = .data[["continent_id"]],
      resolution_id = "genus",
      record_status_planned = dplyr::if_else(
        condition = .data[["model_source"]] == "none",
        true = "not_possible",
        false = "read"
      ),
      related_target_suffix = stringr::str_c(
        "timeslice_",
        base::format(
          x = base::round(.data[["age"]]),
          scientific = FALSE,
          trim = TRUE
        )
      )
    )

  vec_index_columns <-
    base::c(
      "model_family",
      "continent_id",
      "tier",
      "unit_id",
      "resolution_id",
      "age",
      "model_source",
      "coverage_category",
      "record_status_planned",
      "store_path",
      "store_exists",
      "unit_centroid_long",
      "unit_centroid_lat",
      "related_target_suffix"
    )

  data_spatial_targets <-
    if (
      base::nrow(data_spatial_records) > 0L
    ) {
      resolve_association_record_targets(
        model_family = dplyr::pull(data_spatial_records, "model_family"),
        resolution_id = dplyr::pull(data_spatial_records, "resolution_id"),
        age = dplyr::pull(data_spatial_records, "age"),
        model_source = dplyr::pull(data_spatial_records, "model_source")
      )
    } else {
      NULL
    }

  data_temporal_targets <-
    if (
      base::nrow(data_temporal_records) > 0L
    ) {
      resolve_association_record_targets(
        model_family = dplyr::pull(data_temporal_records, "model_family"),
        resolution_id = dplyr::pull(data_temporal_records, "resolution_id"),
        age = dplyr::pull(data_temporal_records, "age"),
        model_source = dplyr::pull(data_temporal_records, "model_source"),
        target_naming = temporal_target_naming
      )
    } else {
      NULL
    }

  data_index_combined <-
    dplyr::bind_rows(
      dplyr::bind_cols(
        dplyr::select(data_spatial_records, dplyr::all_of(vec_index_columns)),
        data_spatial_targets
      ),
      dplyr::bind_cols(
        dplyr::select(data_temporal_records, dplyr::all_of(vec_index_columns)),
        data_temporal_targets
      )
    )

  vec_units_without_grid <-
    data_index_combined |>
    dplyr::filter(
      base::is.na(.data[["continent_id"]]) |
        base::is.na(.data[["unit_centroid_long"]]) |
        base::is.na(.data[["unit_centroid_lat"]])
    ) |>
    dplyr::pull("unit_id") |>
    base::unique()

  if (
    base::length(vec_units_without_grid) > 0L
  ) {
    cli::cli_abort(
      c(
        "Some units have no bounding box in the spatial grid.",
        "x" = "Units: {vec_units_without_grid}."
      )
    )
  }

  data_index_keyed <-
    data_index_combined |>
    dplyr::mutate(
      record_id = dplyr::if_else(
        condition = .data[["model_family"]] == "paleo_temporal",
        true = stringr::str_c(
          .data[["model_family"]],
          .data[["unit_id"]],
          .data[["resolution_id"]],
          .data[["related_target_suffix"]],
          sep = "__"
        ),
        false = stringr::str_c(
          .data[["model_family"]],
          .data[["unit_id"]],
          .data[["resolution_id"]],
          sep = "__"
        )
      ),
      .before = 1L
    )

  vec_duplicated_ids <-
    data_index_keyed |>
    dplyr::filter(base::duplicated(.data[["record_id"]])) |>
    dplyr::pull("record_id")

  if (
    base::length(vec_duplicated_ids) > 0L
  ) {
    cli::cli_abort(
      c(
        "The record index has duplicated records.",
        "x" = "Duplicated: {vec_duplicated_ids}."
      )
    )
  }

  res <-
    data_index_keyed |>
    dplyr::select(
      "record_id",
      "model_family",
      "continent_id",
      "tier",
      "unit_id",
      "resolution_id",
      "age",
      "model_source",
      "coverage_category",
      "record_status_planned",
      "store_path",
      "store_exists",
      "unit_centroid_long",
      "unit_centroid_lat",
      "model_target_name",
      "input_target_name",
      "sample_ids_target_name",
      "regularization_target_name",
      "related_target_suffix"
    )

  return(res)
}
