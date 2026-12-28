#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#              Time-slice {target} pipe
#
#
#                       O. Mottl
#                         2025
#
#----------------------------------------------------------#
# Definition of the target pipe:
#   - Fits one sjSDM model per time slice (age bin)
#   - Runs anova variance decomposition per slice
#   - Aggregates anova components (F_A, F_B, F_S, ...)
#     across all slices into a single summary table
# Run this pipeline through the supported
#   `run_temporal_<continent>.R` scripts.

#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

# Load {here}
library(
  "here",
  quietly = TRUE,
  warn.conflicts = FALSE,
  verbose = FALSE
)

# load all project settings
suppressMessages(
  suppressWarnings(
    source(
      here::here("R/___setup_project___.R")
    )
  )
)

# load all functions (exclude _outdated and _legacy)
vec_fun_files <-
  list.files(
    path = here::here("R/Functions/"),
    pattern = "*.R",
    recursive = TRUE,
    full.names = TRUE
  ) %>%
  purrr::discard(
    ~ stringr::str_detect(.x, "_outdated|_legacy")
  )

targets::tar_source(
  files = vec_fun_files
)

# set seed for reproducibility
targets::tar_option_set(
  seed = load_active_config_value("seed"),
  format = "qs",
  controller = build_preprocessing_controller(),
  error = "null"
)

#----------------------------------------------------------#
# 1. Pipe definition -----
#----------------------------------------------------------#

# This section is a target factory: it creates one branch of
#   model-fitting targets per time slice using tarchetypes::tar_map,
#   then aggregates results across all slices.

#--------------------------------------------------#
## 1.1 Load pipe segments -----
#--------------------------------------------------#

path_pipe_parts <-
  here::here("R/Pipelines/_pipes/")

# Segments must be sourced in dependency order.
# pipe_segment_sample_filter_age redefines data_sample_ids per slice,
#   so it must come before pipe_segment_model_input and model prep.
# pipe_segment_model_summary_by_age references targets_models_by_age, so it
#   is sourced AFTER that object is built (see section 1.3 below).
# pipe_segment_model_low_coverage_by_age likewise indexes
#   targets_models_by_age and is sourced after it.
c(
  "pipe_segment_config_common.R",
  "pipe_segment_config_model.R",
  "pipe_segment_config_temporal_slice_coverage.R",
  "pipe_segment_vegvault_extract.R",
  "pipe_segment_community_extract.R",
  "pipe_segment_taxa_classification.R",
  "pipe_segment_community_prepare_paleo.R",
  "_helpers/make_community_filter_targets.R",
  "pipe_segment_community_filter.R",
  "pipe_segment_abiotic_extract.R",
  "pipe_segment_model_spatial_shared.R",
  "pipe_segment_sample_filter_age.R",
  "pipe_segment_model_input.R",
  "pipe_segment_model_prepare_response.R",
  "pipe_segment_model_cross_validation.R",
  "pipe_segment_model_cross_validation_execution.R",
  "pipe_segment_model_cross_validation_ladder.R",
  "pipe_segment_model_spatial_samples.R",
  "pipe_segment_model_assemble.R",
  "pipe_segment_model_fit.R",
  "pipe_segment_model_anova.R",
  "pipe_segment_network_metrics.R",
  "pipe_segment_model_low_coverage.R"
) %>%
  rlang::set_names() %>%
  purrr::walk(
    .f = ~ source(
      file = file.path(path_pipe_parts, .x)
    )
  )

#--------------------------------------------------#
## 1.2 Build per-slice target map -----
#--------------------------------------------------#

# Enumerate the modelled slices from the profile's modelled-slice window
#   (temporal_slices.age_window). The extraction window vegvault_data.age_lim
#   is wider; slices outside the modelled window are not part of the pipeline.
data_to_map_age <-
  load_temporal_slice_ages()

# Every slice chooses its penalties with the ladder search from its own
#   cross-validation. Its targets replace those of the staged search in the
#   shared segments (same names where later steps read them). The spatial
#   and modern pipelines keep the shared definitions.
pipe_segment_model_cross_validation_for_slice <-
  filter_targets_excluding_names(
    list_targets = pipe_segment_model_cross_validation,
    vec_target_names = purrr::chuck(
      list_targets_replaced_by_ladder_search,
      "cross_validation"
    )
  )

pipe_segment_model_cross_validation_execution_for_slice <-
  filter_targets_excluding_names(
    list_targets = pipe_segment_model_cross_validation_execution,
    vec_target_names = purrr::chuck(
      list_targets_replaced_by_ladder_search,
      "cross_validation_execution"
    )
  )

# Assemble the per-slice segment list.
# Each group of targets is namespaced by tarchetypes::tar_map,
#   e.g. data_sample_ids_timeslice_0, mod_jsdm_timeslice_0, etc.
targets_per_age_slice <-
  list(
    pipe_segment_sample_filter_age,
    pipe_segment_model_input,
    pipe_segment_model_prepare_response,
    pipe_segment_model_cross_validation_for_slice,
    pipe_segment_model_cross_validation_execution_for_slice,
    pipe_segment_model_cross_validation_ladder,
    pipe_segment_model_spatial_samples,
    pipe_segment_model_assemble,
    pipe_segment_model_fit,
    pipe_segment_model_anova,
    pipe_segment_network_metrics,
    pipe_segment_model_low_coverage
  )

targets_models_by_age <-
  tarchetypes::tar_map(
    values = data_to_map_age,
    names = "age_name",
    targets_per_age_slice
  )

# Source result_summary_age only after targets_models_by_age exists,
#   because tarchetypes::tar_combine() inside that segment
#   indexes targets_models_by_age[["list_jsdm_variance_partition"]] at source time.
# pipe_segment_network_summary_by_age similarly indexes
#   targets_models_by_age[["data_network_metrics"]] at source time.
source(
  file = file.path(path_pipe_parts, "pipe_segment_model_summary_by_age.R"),
  local = TRUE
)

source(
  file = file.path(path_pipe_parts, "pipe_segment_network_summary_by_age.R"),
  local = TRUE
)

source(
  file = file.path(path_pipe_parts, "pipe_segment_model_low_coverage_by_age.R"),
  local = TRUE
)

#--------------------------------------------------#
## 1.3 Combine all targets into the pipeline -----
#--------------------------------------------------#

list(
  pipe_segment_config_common,
  pipe_segment_config_model,
  pipe_segment_config_temporal_slice_coverage,
  pipe_segment_vegvault_extract,
  pipe_segment_community_extract,
  pipe_segment_taxa_classification,
  pipe_segment_community_prepare_paleo,
  pipe_segment_community_filter,
  pipe_segment_abiotic_extract,
  pipe_segment_model_spatial_shared,
  targets_models_by_age,
  pipe_segment_model_summary_by_age,
  pipe_segment_network_summary_by_age,
  pipe_segment_model_low_coverage_by_age
)
