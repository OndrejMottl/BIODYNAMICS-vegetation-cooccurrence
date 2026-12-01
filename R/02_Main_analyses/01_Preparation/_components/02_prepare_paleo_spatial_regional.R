#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#              Prepare paleo spatial regional folds
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Workflow contract:
#   Requires current paleo continental functional-type classifications.
#   Caches regional prepared CV folds without tuning or model fitting.
#   Expected infeasible units are recorded; unexplained failures are fatal.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)
source(here::here("R/___setup_project___.R"))
Sys.setenv(R_CONFIG_ACTIVE = "project_paleo_spatial_regional")

vec_runner_arguments <-
  base::commandArgs(trailingOnly = TRUE)
preparation_resource_profile <-
  if (
    base::length(vec_runner_arguments) >= 1L
  ) {
    vec_runner_arguments[[1L]]
  } else {
    "shared"
  }
interpolation_workers_override <-
  if (
    base::length(vec_runner_arguments) >= 2L
  ) {
    base::as.numeric(vec_runner_arguments[[2L]])
  } else {
    NULL
  }


#----------------------------------------------------------#
# 1. Prepare regional units -----
#----------------------------------------------------------#

vec_scale_ids <-
  readr::read_csv(
    here::here("Data/Input/spatial_grid.csv"),
    show_col_types = FALSE
  ) |>
  dplyr::filter(.data[["scale"]] == "regional") |>
  dplyr::pull(scale_id)

# The resolutions to prepare; all three unless
#   BIODYNAMICS_PALEO_RESOLUTION_IDS names a subset (staged rebuilds).
vec_resolution_ids <-
  resolve_paleo_spatial_resolution_ids()
cli::cli_inform(
  "Fossil spatial resolutions: {.val {vec_resolution_ids}}."
)

run_sjsdm_cv_preparation_sequence(
  unit_pipeline = "R/Pipelines/pipeline_paleo_spatial_resolution.R",
  preparation_target_names = stringr::str_c(
    "list_sjsdm_prepared_tuning_folds_",
    vec_resolution_ids
  ),
  unit_store_suffixes = vec_scale_ids,
  prebuild_interpolation = TRUE,
  preparation_resource_profile = preparation_resource_profile,
  interpolation_workers_override = interpolation_workers_override
)
