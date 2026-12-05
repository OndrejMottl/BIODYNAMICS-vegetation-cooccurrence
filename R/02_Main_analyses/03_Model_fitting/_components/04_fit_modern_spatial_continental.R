#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#              Fit modern spatial continental models
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Iterates over all continental spatial units and runs
#   pipeline_modern_spatial_resolution.R for each unit.
# Workflow contract:
#   Requires completed preparation from stage 01 and calibrated CV budgets
#   from stage 02. It runs tuning and final fitting only and reuses cached
#   preparation. Rerun stage 03 after interruption to resume completed work.

#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)


#----------------------------------------------------------#
# 1. Set active configuration -----
#----------------------------------------------------------#

Sys.setenv(R_CONFIG_ACTIVE = "project_modern_spatial_continental")


#----------------------------------------------------------#
# 2. Load spatial units -----
#----------------------------------------------------------#

vec_scale_ids <-
  load_continental_spatial_grid_rows(
    path_spatial_grid = here::here("Data/Input/spatial_grid.csv")
  ) |>
  dplyr::pull(scale_id)

vec_tuning_target_names <-
  stringr::str_c(
    "list_sjsdm_cv_tuning_artifact_",
    base::c("genus", "family", "ft_modern")
  )

#----------------------------------------------------------#
# 3. Build unit tuning summaries -----
#----------------------------------------------------------#

# Failed units are logged and excluded from tier selection.
run_sjsdm_tuning_sequence(
  unit_pipeline = "R/Pipelines/pipeline_modern_spatial_resolution.R",
  validate_calibration_function =
    validate_sjsdm_cv_production_calibration_for_resolutions,
  tuning_target_names = vec_tuning_target_names,
  unit_store_suffixes = vec_scale_ids,
  tuning_strategy = load_active_config_value(
    base::c("model_fitting", "cross_validation", "tuning_strategy")
  ),
  n_rounds = base::length(
    load_active_config_value(
      base::c(
        "model_fitting",
        "cross_validation",
        "staged_search",
        "repeat_order"
      )
    )
  )
)


#----------------------------------------------------------#
# 4. Complete resolution pipeline for each spatial unit -----
#----------------------------------------------------------#

# Post-selection runs continue and retain one status row per spatial unit.
tictoc::tic(
  "Running modern resolution pipelines for all continental units"
)
data_pipeline_status <-
  run_pipeline_units_with_status(
    scale_ids = vec_scale_ids,
    sel_script = "R/Pipelines/pipeline_modern_spatial_resolution.R",
    prebuild_interpolation = FALSE
  )
tictoc::toc()
if (
  base::any(data_pipeline_status[["pipeline_status"]] == "error")
) {
  base::print(data_pipeline_status)
  cli::cli_abort(
    "Continental fitting has unexpected unit failures; see the component log."
  )
}
