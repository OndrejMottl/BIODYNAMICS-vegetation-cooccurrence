#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#             Analyse paleo temporal patterns
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Publishes the cached temporal ANOVA, network, and time-slice sample-density
# evidence needed by stage 05. It reads accepted temporal stores but never
# runs fitting or changes target metadata.
# A slice whose half-lasso covariance penalty is replaced by a ridge refit
#   in the association records takes its variance partition from that refit;
#   the column penalty_form says which model a slice uses. The penalty form
#   changes with age, and with it the size of the association share, so a
#   separate table gives the shares of every slice under three choices: as
#   published, without a covariance penalty throughout, and as in the
#   production fits. Network metrics come from the community data and do
#   not depend on the penalty.
# Workflow contract:
#   Run after the paleo temporal continental runners and the ridge refits
#   complete in normal mode, and after 05_build_association_matrix_records.R,
#   whose latest records give the penalty form.
#   Reads accepted cached targets without updating their stores or refitting.
#   Target-level failures remain explicit availability statuses in the output.
#   Writes dated plot-ready result, density, and model-status CSV tables,
#   and the shares by covariance penalty.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

base::source(
  here::here("R/___setup_project___.R")
)

path_output_tables <-
  here::here("Outputs/Tables")
base::dir.create(
  path = path_output_tables,
  showWarnings = FALSE,
  recursive = TRUE
)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")


#----------------------------------------------------------#
# 1. Build temporal-store inventory -----
#----------------------------------------------------------#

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
    store_exists = fs::dir_exists(.data$store_path)
  ) |>
  dplyr::filter(.data$store_exists)

if (
  base::nrow(data_temporal_stores) == 0L
) {
  cli::cli_abort(
    "Temporal synthesis requires at least one paleo temporal store."
  )
}


#----------------------------------------------------------#
# 2. Load accepted temporal results -----
#----------------------------------------------------------#

# Coverage descriptors per slice: the model each slice relies on (main or
#   low-coverage) and its coverage category, with thresholds from the
#   profile's temporal_slices.coverage. Stores built before the low-coverage
#   targets existed have no coverage table.
data_temporal_coverage_classified <-
  data_temporal_stores |>
  purrr::pmap(
    function(continent_id, store_path, store_exists) {
      data_slice_coverage <-
        base::tryCatch(
          expr = targets::tar_read_raw(
            name = "data_temporal_slice_coverage_by_age",
            store = store_path
          ),
          error = function(condition) NULL
        )
      if (
        !base::is.data.frame(data_slice_coverage) ||
          base::nrow(data_slice_coverage) == 0L
      ) {
        return(NULL)
      }
      list_coverage_thresholds <-
        load_config_value(
          config_id = stringr::str_c("project_paleo_temporal_", continent_id),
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
        dplyr::mutate(continent_id = continent_id, .before = 1L)
    }
  ) |>
  purrr::list_rbind()

data_temporal_coverage <-
  if (
    base::is.data.frame(data_temporal_coverage_classified) &&
      base::nrow(data_temporal_coverage_classified) > 0L
  ) {
    data_temporal_coverage_classified
  } else {
    tibble::tibble(
      continent_id = base::character(),
      slice_id = base::character(),
      age = base::numeric(),
      selection_status_low_coverage = base::character(),
      model_source = base::character(),
      coverage_category = base::character()
    )
  }

data_temporal_coverage_join <-
  data_temporal_coverage |>
  dplyr::select("continent_id", "age", "model_source", "coverage_category")

data_association_matrix_records <-
  RUtilpol::get_latest_file(
    file_name = "data_association_matrix_records",
    dir = here::here("Outputs/Data")
  )

list_ridge_refits <-
  load_association_ridge_refits(
    store_path = resolve_pipeline_store_path(
      pipeline_script = here::here(
        "R/Pipelines/pipeline_paleo_penalised_ridge.R"
      ),
      target_store = load_config_value(
        config_id = "project_paleo_penalised_ridge",
        value = "target_store"
      )
    )
  )

data_temporal_penalty_form <-
  data_association_matrix_records |>
  dplyr::filter(.data[["model_family"]] == "paleo_temporal") |>
  dplyr::select(
    "continent_id",
    "age",
    "penalty_form",
    candidate_id_model = "candidate_id",
    "model_built_at"
  )

# Regularisation provenance, build times and VegVault release per slice, so
#   published rows show which fit, partition and database they come from.
#   Slices that rely on a low-coverage model take its provenance.
data_temporal_provenance_production <-
  data_temporal_stores |>
  purrr::pmap(
    function(continent_id, store_path, store_exists) {
      sel_continent_id <- continent_id
      vec_low_coverage_ages <-
        data_temporal_coverage |>
        dplyr::filter(
          .data[["continent_id"]] == sel_continent_id,
          .data[["model_source"]] == "low_coverage"
        ) |>
        dplyr::pull("age")
      data_provenance_low_coverage <-
        if (
          base::length(vec_low_coverage_ages) > 0L
        ) {
          load_paleo_temporal_slice_provenance(
            store_path = store_path,
            model_route = "low_coverage"
          ) |>
            dplyr::filter(.data[["age"]] %in% vec_low_coverage_ages)
        } else {
          NULL
        }
      load_paleo_temporal_slice_provenance(
        store_path = store_path,
        model_route = "main"
      ) |>
        dplyr::filter(!.data[["age"]] %in% vec_low_coverage_ages) |>
        dplyr::bind_rows(data_provenance_low_coverage) |>
        dplyr::mutate(continent_id = continent_id) |>
        dplyr::select(
          "continent_id",
          "age",
          "cv_strategy",
          "regularization_source",
          "candidate_id",
          "final_model_built_at",
          "variance_partition_built_at",
          "vegvault_version"
        )
    }
  ) |>
  purrr::list_rbind()

# A slice with a ridge refit takes the provenance of the refit; its target
#   holds the model and the variance partition, so both share one time.
data_temporal_provenance <-
  data_temporal_provenance_production |>
  dplyr::left_join(
    data_temporal_penalty_form,
    by = dplyr::join_by(continent_id, age),
    relationship = "one-to-one"
  ) |>
  dplyr::mutate(
    flag_ridge = .data[["penalty_form"]] %in% "ridge",
    candidate_id = dplyr::if_else(
      condition = .data[["flag_ridge"]],
      true = .data[["candidate_id_model"]],
      false = .data[["candidate_id"]]
    ),
    dplyr::across(
      .cols = base::c(
        "final_model_built_at",
        "variance_partition_built_at"
      ),
      .fns = ~ dplyr::if_else(
        condition = .data[["flag_ridge"]],
        true = .data[["model_built_at"]],
        false = .x
      )
    )
  ) |>
  dplyr::select(-"candidate_id_model", -"model_built_at", -"flag_ridge")

data_temporal_components_production <-
  data_temporal_stores |>
  purrr::pmap(
    function(continent_id, store_path, store_exists) {
      # Main and low-coverage models cover disjoint slices.
      data_anova_components <-
        dplyr::bind_rows(
          targets::tar_read_raw(
            name = "data_anova_components_by_age",
            store = store_path
          ),
          base::tryCatch(
            expr = targets::tar_read_raw(
              name = "data_low_coverage_anova_components_by_age",
              store = store_path
            ),
            error = function(condition) NULL
          )
        )
      if (
        base::nrow(data_anova_components) == 0L
      ) {
        return(NULL)
      }
      data_anova_components |>
        compute_predictor_inclusive_variance_components() |>
        dplyr::mutate(
          continent_id = continent_id,
          record_id = stringr::str_c(
            "paleo_temporal__",
            continent_id,
            "__genus__timeslice_",
            .data[["age"]]
          )
        )
    }
  ) |>
  purrr::list_rbind()

data_temporal_components <-
  build_association_ridge_variance_table(
    data_variance = data_temporal_components_production,
    data_penalty_form = data_association_matrix_records,
    data_ridge_refits = purrr::chuck(list_ridge_refits, "data_refits")
  )

data_temporal_anova <-
  data_temporal_components |>
  dplyr::mutate(
    age = .data$age,
    continent_id = .data$continent_id,
    scale = "temporal",
    scale_id = stringr::str_glue(
      "{.data$continent_id}_timeslice_{.data$age}"
    ),
    resolution_id = "genus",
    result_type = "predictor_inclusive_variance_component",
    series = .data$component,
    value = .data$R2_Nagelkerke_predictor_inclusive_percentage,
    .keep = "none"
  )

data_temporal_network <-
  data_temporal_stores |>
  purrr::pmap(
    function(continent_id, store_path, store_exists) {
      targets::tar_read_raw(
        name = "data_network_metrics_by_age",
        store = store_path
      ) |>
        dplyr::mutate(
          age = stringr::str_extract(.data$age, "[0-9]+$") |>
            base::as.numeric(),
          continent_id = continent_id,
          scale = "temporal",
          scale_id = stringr::str_glue(
            "{continent_id}_timeslice_{.data$age}"
          ),
          resolution_id = "genus",
          result_type = "network_metric",
          series = .data$metric,
          value = .data$value,
          .keep = "none"
        )
    }
  ) |>
  purrr::list_rbind()

data_temporal_unit <-
  dplyr::bind_rows(
    data_temporal_anova,
    data_temporal_network
  ) |>
  dplyr::filter(
    base::is.finite(.data$age),
    base::is.finite(.data$value)
  ) |>
  dplyr::mutate(availability_status = "available") |>
  dplyr::left_join(
    data_temporal_provenance,
    by = dplyr::join_by(continent_id, age),
    relationship = "many-to-one"
  ) |>
  dplyr::left_join(
    data_temporal_coverage_join,
    by = dplyr::join_by(continent_id, age),
    relationship = "many-to-one"
  ) |>
  dplyr::mutate(
    # Network metrics come from the community data of each slice, not from
    #   a model; in a slice without a model they are published as data-only.
    availability_status = dplyr::if_else(
      .data[["model_source"]] %in% "none",
      "data_only",
      .data[["availability_status"]]
    )
  ) |>
  dplyr::select(
    "continent_id",
    "scale",
    "scale_id",
    "resolution_id",
    "age",
    "result_type",
    "series",
    "value",
    "availability_status",
    "model_source",
    "coverage_category",
    "penalty_form",
    "cv_strategy",
    "regularization_source",
    "candidate_id",
    "final_model_built_at",
    "variance_partition_built_at",
    "vegvault_version"
  ) |>
  dplyr::arrange(
    .data$continent_id,
    dplyr::desc(.data$age),
    .data$result_type,
    .data$series
  )

validate_manuscript_plot_data(
  data_plot = data_temporal_unit,
  required_columns = base::c(
    "continent_id",
    "scale",
    "scale_id",
    "resolution_id",
    "age",
    "result_type",
    "series",
    "value",
    "availability_status"
  )
)


#----------------------------------------------------------#
# 3. Summarize time-slice sample density -----
#----------------------------------------------------------#

data_temporal_density <-
  data_temporal_stores |>
  purrr::pmap(
    function(continent_id, store_path, store_exists) {
      data_target_meta_all <-
        targets::tar_meta(
          store = store_path,
          fields = base::c("name", "error")
        )
      data_target_meta <-
        data_target_meta_all |>
        dplyr::filter(
          stringr::str_detect(
            .data$name,
            "^data_sample_ids_timeslice_[0-9]+$"
          )
        )

      # Slices outside the profile's modelled window (issue #181) stay in
      #   the density table but are not models; label them explicitly.
      data_window_slices <-
        load_temporal_slice_ages(
          config_id = stringr::str_glue(
            "project_paleo_temporal_{continent_id}"
          ),
          flag_modelled_only = FALSE
        )
      vec_window_slice_ids <-
        dplyr::pull(data_window_slices, "age_name")
      # Slices excluded in the profile are known to be infeasible.
      vec_excluded_slice_ids <-
        data_window_slices |>
        dplyr::filter(!.data$flag_modelled) |>
        dplyr::pull("age_name")
      sel_continent_id <- continent_id
      # Metadata rows of retired targets stay in the store; only targets of
      #   the current pipeline are classified.
      vec_current_target_names <-
        withr::with_envvar(
          new = base::c(
            R_CONFIG_ACTIVE = stringr::str_c(
              "project_paleo_temporal_",
              continent_id
            )
          ),
          code = targets::tar_manifest(
            script = here::here("R/Pipelines/pipeline_paleo_temporal.R"),
            fields = "name"
          )
        ) |>
        dplyr::pull("name")
      data_slice_coverage_store <-
        data_temporal_coverage |>
        dplyr::filter(.data[["continent_id"]] == sel_continent_id) |>
        dplyr::select(
          "slice_id",
          "model_source",
          "selection_status_low_coverage",
          "coverage_category"
        )
      data_slice_status <-
        classify_sjsdm_timeslice_status(
          data_target_errors = data_target_meta_all,
          vec_slice_ids = stringr::str_extract(
            data_target_meta[["name"]],
            "timeslice_[0-9]+$"
          ),
          vec_window_slice_ids = vec_window_slice_ids,
          vec_current_target_names = vec_current_target_names,
          data_slice_coverage = if (
            base::nrow(data_slice_coverage_store) > 0L
          ) {
            data_slice_coverage_store
          } else {
            NULL
          },
          terminal_target_prefix_low_coverage =
            "list_low_coverage_jsdm_variance_partition_"
        ) |>
        dplyr::filter(!base::is.na(.data$slice_id))
      data_slice_availability <-
        resolve_temporal_slice_availability(
          data_slice_status = data_slice_status,
          data_target_meta = data_target_meta_all,
          data_slice_coverage = if (
            base::nrow(data_slice_coverage_store) > 0L
          ) {
            data_slice_coverage_store
          } else {
            NULL
          },
          vec_excluded_slice_ids = vec_excluded_slice_ids
        )

      data_target_meta |>
        dplyr::mutate(
          age = stringr::str_extract(.data$name, "[0-9]+$") |>
            base::as.numeric(),
          timeslice_id = stringr::str_extract(
            .data$name,
            "timeslice_[0-9]+$"
          ),
          sample_error_classification = purrr::map2(
            .data$timeslice_id,
            .data$error,
            ~ {
              if (
                base::is.na(.y) ||
                  !base::nzchar(.y)
              ) {
                return(
                  base::list(
                    status = "available",
                    reason_code = NA_character_,
                    root_target = NA_character_,
                    root_error = NA_character_
                  )
                )
              }
              data_slice_errors <-
                data_target_meta_all |>
                dplyr::filter(
                  stringr::str_ends(.data$name, .env$.x),
                  !base::is.na(.data$error),
                  base::nzchar(.data$error)
                )
              classify_sjsdm_unit_pipeline_error(
                data_target_errors = data_slice_errors
              )
            }
          ),
          data_sample_ids = purrr::map2(
            .data$name,
            .data$error,
            ~ {
              if (
                !base::is.na(.y)
              ) {
                return(NULL)
              }
              targets::tar_read_raw(
                name = .x,
                store = store_path
              )
            }
          ),
          n_samples = purrr::map_int(
            .data$data_sample_ids,
            ~ {
              if (
                base::is.null(.x)
              ) {
                return(0L)
              }
              if (
                base::is.data.frame(.x)
              ) {
                return(base::nrow(.x))
              }
              return(base::length(.x))
            }
          ),
          n_locations = purrr::map_int(
            .data$data_sample_ids,
            ~ if (
              base::is.null(.x) ||
                !"dataset_name" %in% base::names(.x)
            ) {
              0L
            } else {
              dplyr::n_distinct(.x[["dataset_name"]])
            }
          ),
          sample_availability_status = purrr::map_chr(
            .data$sample_error_classification,
            ~ .x[["status"]]
          ),
          continent_id = continent_id,
          scale = "temporal",
          scale_id = stringr::str_glue(
            "{continent_id}_{.data$timeslice_id}"
          ),
          resolution_id = "genus"
        ) |>
        dplyr::left_join(
          data_slice_availability,
          by = dplyr::join_by(timeslice_id == slice_id),
          relationship = "one-to-one"
        ) |>
        dplyr::select(
          "continent_id",
          "scale",
          "scale_id",
          "resolution_id",
          "age",
          "n_samples",
          "n_locations",
          "sample_availability_status",
          "availability_status",
          "infeasibility_reason",
          "root_target",
          "model_error",
          sample_target_error = "error",
          "coverage_category"
        )
    }
  ) |>
  purrr::list_rbind() |>
  dplyr::left_join(
    data_temporal_provenance,
    by = dplyr::join_by(continent_id, age),
    relationship = "one-to-one"
  ) |>
  dplyr::left_join(
    data_temporal_coverage_join |>
      dplyr::select(-"coverage_category"),
    by = dplyr::join_by(continent_id, age),
    relationship = "one-to-one"
  ) |>
  # The category follows feasibility: slices that stopped before their
  #   coverage descriptors, or whose model is not available, are not
  #   possible (resolve_temporal_slice_availability()).
  dplyr::relocate("coverage_category", .after = dplyr::last_col()) |>
  dplyr::arrange(
    .data$continent_id,
    dplyr::desc(.data$age)
  )

validate_manuscript_plot_data(
  data_plot = data_temporal_density,
  required_columns = base::c(
    "continent_id",
    "scale",
    "scale_id",
    "resolution_id",
    "age",
    "n_samples",
    "n_locations",
    "availability_status"
  )
)


#----------------------------------------------------------#
# 4. Compare the shares by covariance penalty -----
#----------------------------------------------------------#

# The same slices with every ridge refit replaced by the refit without a
#   covariance penalty, so that no slice is penalised.
data_temporal_components_no_penalty <-
  build_association_ridge_variance_table(
    data_variance = data_temporal_components_production,
    data_penalty_form = data_association_matrix_records,
    data_ridge_refits = purrr::chuck(list_ridge_refits, "data_refits"),
    regularization_variant = "no_penalty"
  )

data_temporal_share_by_penalty <-
  base::list(
    percentage_published = data_temporal_components,
    percentage_no_covariance_penalty = data_temporal_components_no_penalty,
    percentage_production = data_temporal_components_production
  ) |>
  purrr::map(
    .f = ~ dplyr::select(
      .x,
      "continent_id",
      "age",
      "component",
      percentage = "R2_Nagelkerke_predictor_inclusive_percentage"
    )
  ) |>
  purrr::list_rbind(names_to = "penalty_choice") |>
  tidyr::pivot_wider(
    names_from = "penalty_choice",
    values_from = "percentage"
  ) |>
  dplyr::left_join(
    dplyr::select(
      data_temporal_penalty_form,
      "continent_id",
      "age",
      "penalty_form"
    ),
    by = dplyr::join_by(continent_id, age),
    relationship = "many-to-one"
  ) |>
  dplyr::relocate("penalty_form", .after = "age") |>
  dplyr::arrange(
    .data[["continent_id"]],
    dplyr::desc(.data[["age"]]),
    .data[["component"]]
  )


#----------------------------------------------------------#
# 5. Save synthesis tables -----
#----------------------------------------------------------#

file_temporal_unit <-
  base::file.path(
    path_output_tables,
    stringr::str_glue("paleo_temporal_patterns_unit_{tag_date}.csv")
  )
file_temporal_density <-
  base::file.path(
    path_output_tables,
    stringr::str_glue("paleo_temporal_density_{tag_date}.csv")
  )
file_temporal_coverage <-
  base::file.path(
    path_output_tables,
    stringr::str_glue("paleo_temporal_coverage_{tag_date}.csv")
  )

file_temporal_share_by_penalty <-
  base::file.path(
    path_output_tables,
    stringr::str_glue("paleo_temporal_share_by_penalty_{tag_date}.csv")
  )

# The published unit and coverage tables carry the category after the
#   availability check of the density table, so all three tables agree.
data_temporal_category_checked <-
  data_temporal_density |>
  dplyr::select("continent_id", "age", "coverage_category")

data_temporal_unit_published <-
  data_temporal_unit |>
  dplyr::select(-"coverage_category") |>
  dplyr::left_join(
    data_temporal_category_checked,
    by = dplyr::join_by(continent_id, age),
    relationship = "many-to-one"
  ) |>
  dplyr::relocate("coverage_category", .after = "model_source")

# Candidate slices that stopped before their coverage descriptors were
#   built have no coverage row; they enter the coverage table with their
#   density-table category. Slices outside the window or excluded in the
#   profile are not candidates.
data_temporal_coverage_published <-
  data_temporal_density |>
  dplyr::filter(
    !.data[["availability_status"]] %in% "outside_window",
    !.data[["infeasibility_reason"]] %in% "excluded_in_configuration"
  ) |>
  dplyr::select("continent_id", "age", "coverage_category") |>
  dplyr::left_join(
    data_temporal_coverage |>
      dplyr::select(-"coverage_category"),
    by = dplyr::join_by(continent_id, age),
    relationship = "one-to-one"
  ) |>
  dplyr::mutate(
    slice_id = dplyr::coalesce(
      .data[["slice_id"]],
      stringr::str_c("timeslice_", .data[["age"]])
    ),
    model_source = dplyr::coalesce(.data[["model_source"]], "none")
  ) |>
  dplyr::relocate("coverage_category", .after = dplyr::last_col())

readr::write_csv(
  x = data_temporal_unit_published,
  file = file_temporal_unit
)
readr::write_csv(
  x = data_temporal_density,
  file = file_temporal_density
)

readr::write_csv(
  x = data_temporal_coverage_published,
  file = file_temporal_coverage
)

readr::write_csv(
  x = data_temporal_share_by_penalty,
  file = file_temporal_share_by_penalty
)

base::message("Saved paleo temporal unit table: ", file_temporal_unit)
base::message("Saved paleo temporal density: ", file_temporal_density)
base::message("Saved paleo temporal coverage: ", file_temporal_coverage)
base::message(
  "Saved paleo temporal shares by penalty: ",
  file_temporal_share_by_penalty
)
