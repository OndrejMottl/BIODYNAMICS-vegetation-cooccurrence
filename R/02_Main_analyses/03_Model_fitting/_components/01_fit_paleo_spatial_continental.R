#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#              Fit paleo spatial continental models
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Iterates over all continental spatial units defined in
#   Data/Input/spatial_grid.csv and runs pipeline_paleo_spatial_resolution.R
#   for each one in sequence (genus + family + functional_type).
# Each unit gets an isolated targets store at:
#   Data/targets/paleo_spatial_continental/{scale_id}/
#   pipeline_paleo_spatial_resolution/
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

Sys.setenv(R_CONFIG_ACTIVE = "project_paleo_spatial_continental")


#----------------------------------------------------------#
# 2. Load spatial units -----
#----------------------------------------------------------#

# The resolutions to fit; all three unless
#   BIODYNAMICS_PALEO_RESOLUTION_IDS names a subset (staged rebuilds).
vec_all_resolution_ids <-
  base::c("genus", "family", "functional_type")
vec_resolution_ids <-
  resolve_paleo_spatial_resolution_ids()
cli::cli_inform(
  "Fossil spatial resolutions: {.val {vec_resolution_ids}}."
)

vec_scale_ids <-
  load_continental_spatial_grid_rows(
    path_spatial_grid = here::here("Data/Input/spatial_grid.csv")
  ) |>
  dplyr::pull(scale_id)

vec_tuning_target_names <-
  stringr::str_c(
    "list_sjsdm_cv_tuning_artifact_",
    vec_resolution_ids
  )

# With a subset of resolutions, tier tuning reads only their tuning
#   summaries, and the unit runs request every target except those that
#   only the other resolutions need. With all three, nothing is restricted.
list_unit_tuning_target_names <- NULL
vec_unit_target_names <- NULL
if (
  !base::identical(vec_resolution_ids, vec_all_resolution_ids)
) {
  list_unit_tuning_target_names <-
    base::rep(
      base::list(vec_tuning_target_names),
      base::length(vec_scale_ids)
    ) |>
    rlang::set_names(vec_scale_ids)
  list_pipeline_network <-
    targets::tar_network(
      script = "R/Pipelines/pipeline_paleo_spatial_resolution.R",
      targets_only = TRUE
    )
  vec_unit_target_names <-
    select_pipeline_target_names_for_resolutions(
      data_network_edges = purrr::chuck(list_pipeline_network, "edges"),
      vec_target_names = purrr::chuck(list_pipeline_network, "vertices") |>
        dplyr::pull("name"),
      vec_resolution_ids = vec_resolution_ids,
      vec_all_resolution_ids = vec_all_resolution_ids,
      # Without functional types, nothing may read the trait store: it is
      #   rebuilt only before the functional-type branches are fitted.
      vec_excluded_target_names = if (
        "functional_type" %in% vec_resolution_ids
      ) {
        base::character()
      } else {
        "path_traits_reference_store"
      }
    )
}


#----------------------------------------------------------#
# 3. Build unit tuning summaries -----
#----------------------------------------------------------#

# Failed units are logged and excluded from tier selection.
run_sjsdm_tuning_sequence(
  unit_pipeline = "R/Pipelines/pipeline_paleo_spatial_resolution.R",
  validate_calibration_function =
    validate_sjsdm_cv_production_calibration_for_resolutions,
  tuning_target_names = vec_tuning_target_names,
  unit_store_suffixes = vec_scale_ids,
  unit_target_names = list_unit_tuning_target_names,
  prebuild_interpolation = TRUE,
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
  paste(
    "Running resolution pipelines (genus + family + FT)",
    "for all continental units"
  )
)
data_pipeline_status <-
  run_pipeline_units_with_status(
    scale_ids = vec_scale_ids,
    sel_script = "R/Pipelines/pipeline_paleo_spatial_resolution.R",
    prebuild_interpolation = FALSE,
    target_names = vec_unit_target_names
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
