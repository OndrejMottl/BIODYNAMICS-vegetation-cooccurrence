#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#              Fit paleo spatial local models
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Iterates over all local spatial units defined in
#   Data/Input/spatial_grid.csv and runs pipeline_paleo_spatial_resolution.R
#   for each one in sequence (genus + family + functional_type).
# Each unit gets an isolated targets store at:
#   Data/targets/paleo_spatial_local/{scale_id}/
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

Sys.setenv(R_CONFIG_ACTIVE = "project_paleo_spatial_local")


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
  readr::read_csv(
    here::here("Data/Input/spatial_grid.csv"),
    show_col_types = FALSE
  ) |>
  dplyr::filter(scale == "local") |>
  dplyr::pull(scale_id)

# Stage 02 records preparation outcomes by unit and resolution. Only units
# proven infeasible at all three resolutions can be skipped safely.
file_preparation_inventory <-
  here::here(
    "Documentation/Reports/Model_calibration/sjsdm_cv_fit_budget",
    "calibration_unit_inventory.csv"
  )
if (
  !base::file.exists(file_preparation_inventory)
) {
  cli::cli_abort(
    base::c(
      "Local fitting requires stage 02 preparation evidence.",
      "i" = stringr::str_c(
        "Run R/02_Main_analyses/01_Preparation/",
        "01_run_preparation.R, then ",
        "R/02_Main_analyses/02_Model_calibration/",
        "01_run_model_calibration.R."
      )
    )
  )
}
data_preparation_inventory <-
  readr::read_csv(
    file_preparation_inventory,
    show_col_types = FALSE
  )
data_unit_fitting_plan <-
  build_sjsdm_unit_fitting_plan(
    data_preparation_inventory = data_preparation_inventory,
    analysis_id = "paleo_spatial",
    tier_id = "local",
    scale_ids = vec_scale_ids,
    resolution_ids = vec_resolution_ids
  )
vec_expected_infeasible_scale_ids <-
  data_unit_fitting_plan |>
  dplyr::filter(
    .data[["fitting_status"]] == "expected_infeasible"
  ) |>
  dplyr::pull("scale_id")
vec_fit_scale_ids <-
  vec_scale_ids[
    !vec_scale_ids %in% vec_expected_infeasible_scale_ids
  ]
base::message(
  stringr::str_glue(
    "Local fitting: {base::length(vec_fit_scale_ids)} eligible, ",
    "{base::length(vec_expected_infeasible_scale_ids)} ",
    "expected-infeasible units."
  )
)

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
      base::length(vec_fit_scale_ids)
    ) |>
    rlang::set_names(vec_fit_scale_ids)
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

# Unit target failures are logged and skipped. Tier selection uses only stores
# that completed the current tuning round.
run_sjsdm_tuning_sequence(
  unit_pipeline = "R/Pipelines/pipeline_paleo_spatial_resolution.R",
  validate_calibration_function =
    validate_sjsdm_cv_production_calibration_for_resolutions,
  tuning_target_names = vec_tuning_target_names,
  unit_store_suffixes = vec_fit_scale_ids,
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
  "Running resolution pipelines (genus + family + FT) for local units"
)
data_pipeline_status <-
  run_pipeline_units_with_status(
    scale_ids = vec_scale_ids,
    sel_script = "R/Pipelines/pipeline_paleo_spatial_resolution.R",
    prebuild_interpolation = FALSE,
    target_names = vec_unit_target_names,
    expected_infeasible_scale_ids =
      vec_expected_infeasible_scale_ids
  )
tictoc::toc()

data_pipeline_status_with_preparation <-
  data_pipeline_status |>
  dplyr::left_join(
    data_unit_fitting_plan |>
      dplyr::select(
        .data[["scale_id"]],
        .data[["preparation_reason_code"]]
      ),
    by = dplyr::join_by(scale_id)
  )
path_status <-
  here::here("Data/Temp/Main_analysis_execution/03_model_fitting")
fs::dir_create(path_status)
file_status <-
  fs::path(
    path_status,
    stringr::str_glue(
      "paleo_local_unit_status_",
      "{base::format(base::Sys.time(), '%Y%m%d_%H%M%S')}.csv"
    )
  )
readr::write_csv(data_pipeline_status_with_preparation, file_status)
base::message("Local unit status: ", file_status)
if (
  base::any(data_pipeline_status[["pipeline_status"]] == "error")
) {
  cli::cli_abort(
    "Local fitting has unexpected unit failures; see {.file {file_status}}."
  )
}


#----------------------------------------------------------#
# 5. Run representative common-regularization sensitivity -----
#----------------------------------------------------------#

# The sensitivity reads every resolution of the fossil stores and the
#   modern stores, so a run limited to some resolutions skips it.
if (
  base::identical(vec_resolution_ids, vec_all_resolution_ids)
) {
  data_common_sensitivity_status <-
    run_sjsdm_cross_tier_sensitivity(
      profile_ids = base::c(
        "project_paleo_spatial_continental",
        "project_paleo_spatial_regional",
        "project_paleo_spatial_local"
      ),
      pipeline_name = "pipeline_paleo_spatial_resolution"
    )
} else {
  cli::cli_inform(
    base::c(
      "!" = stringr::str_c(
        "Skipping the common-regularization sensitivity: it needs every ",
        "fossil resolution and the modern stores."
      )
    )
  )
}
