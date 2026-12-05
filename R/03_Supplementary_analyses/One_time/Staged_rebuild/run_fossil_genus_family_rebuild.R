#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#       Staged rebuild: fossil genus and family models
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Runs, for the fossil genus and family resolutions only, the fossil-pollen
#   components of stage 01 (preparation), stage 02 (model calibration) for
#   the three fossil calibration groups, and the fossil components of
#   stage 03 (model fitting): spatial components 01-03 and temporal
#   components 07-09. The functional-type branches and the modern
#   components are not run, and their calibration evidence and published
#   budgets are left untouched.
#
# The spatial components read BIODYNAMICS_PALEO_RESOLUTION_IDS; this script
#   sets it to "genus,family" for each spatial component subprocess only.
#   The temporal pipelines fit genus only and ignore it.
#   The calibration stage sets BIODYNAMICS_CALIBRATION_GROUP_IDS to
#   "paleo_spatial_genus,paleo_spatial_family,paleo_temporal_genus" for the
#   stage 02 master subprocess, which passes it on to its components.
#
# Usage (from the repository root):
#   rig run -r 4.5.1 <this script> [stages] [resource_profile]
#   stages: "preparation", "calibration", "fitting" or "all" (default
#     "all", which runs the three stages in that order)
#   resource_profile: "shared" (default) or "dedicated", passed to the
#     preparation components as in 01_run_preparation.R
#
# When a stage fails, the script prints one PowerShell command per
#   component of that stage, with its environment variables, to rerun the
#   failed components on their own, and then stops.
#
# Production stores are rebuilt. Run only after Ondrej's go-ahead.
#----------------------------------------------------------#

#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)
source(here::here("R/___setup_project___.R"))

vec_runner_arguments <-
  base::commandArgs(trailingOnly = TRUE)

sel_stages <-
  if (
    base::length(vec_runner_arguments) >= 1L
  ) {
    vec_runner_arguments[[1L]]
  } else {
    "all"
  }

resource_profile <-
  if (
    base::length(vec_runner_arguments) >= 2L
  ) {
    vec_runner_arguments[[2L]]
  } else {
    "shared"
  }

assertthat::assert_that(
  sel_stages %in% base::c("preparation", "calibration", "fitting", "all"),
  msg = stringr::str_c(
    "The first argument must be preparation, calibration, fitting or all."
  )
)
assertthat::assert_that(
  resource_profile %in% base::c("shared", "dedicated"),
  msg = "The second argument must be shared or dedicated."
)

vec_spatial_environment <-
  base::c(BIODYNAMICS_PALEO_RESOLUTION_IDS = "genus,family")

vec_calibration_environment <-
  base::c(
    BIODYNAMICS_CALIBRATION_GROUP_IDS = stringr::str_c(
      "paleo_spatial_genus,paleo_spatial_family,paleo_temporal_genus"
    )
  )

run_id <-
  base::format(base::Sys.time(), "%Y%m%d_%H%M%S")


#----------------------------------------------------------#
# 1. Stage 01: fossil preparation -----
#----------------------------------------------------------#

if (
  sel_stages %in% base::c("preparation", "all")
) {
  vec_preparation_files <-
    base::c(
      "01_prepare_paleo_spatial_continental.R",
      "02_prepare_paleo_spatial_regional.R",
      "03_prepare_paleo_spatial_local.R",
      "07_prepare_paleo_temporal_europe.R",
      "08_prepare_paleo_temporal_america.R",
      "09_prepare_paleo_temporal_asia.R"
    )

  data_preparation_components <-
    tibble::tibble(
      component_id = stringr::str_remove(vec_preparation_files, "[.]R$"),
      script_path = fs::path(
        "R/02_Main_analyses/01_Preparation/_components",
        vec_preparation_files
      ),
      arguments = base::rep(
        base::list(resource_profile),
        base::length(vec_preparation_files)
      ),
      environment = base::rep(
        base::list(base::character(0)),
        base::length(vec_preparation_files)
      )
    )

  data_preparation_components$environment[
    stringr::str_detect(vec_preparation_files, "_spatial_")
  ] <- base::list(vec_spatial_environment)

  condition_preparation <-
    base::tryCatch(
      expr = {
        run_main_analysis_stage(
          stage_id = "01_preparation_fossil_genus_family",
          data_components = data_preparation_components,
          run_id = run_id,
          continue_on_error = TRUE
        )
        NULL
      },
      error = function(error_condition) error_condition
    )

  if (
    !base::is.null(condition_preparation)
  ) {
    cli::cli_inform(
      "Rerun a failed preparation component in PowerShell with:"
    )
    base::writeLines(
      build_main_analysis_recovery_commands(
        data_components = data_preparation_components
      )
    )
    cli::cli_abort(
      "Fossil preparation failed; later stages were not run.",
      parent = condition_preparation
    )
  }
}


#----------------------------------------------------------#
# 2. Stage 02: fossil model calibration -----
#----------------------------------------------------------#

# Calibrates and publishes the fossil genus and family groups only. Their
#   incompatible evidence is archived by the stage 02 master; the
#   functional-type and modern groups keep their evidence and budgets.
if (
  sel_stages %in% base::c("calibration", "all")
) {
  data_calibration_components <-
    tibble::tibble(
      component_id = "01_run_model_calibration",
      script_path = fs::path(
        "R/02_Main_analyses/02_Model_calibration",
        "01_run_model_calibration.R"
      ),
      environment = base::list(vec_calibration_environment)
    )

  condition_calibration <-
    base::tryCatch(
      expr = {
        run_main_analysis_stage(
          stage_id = "02_model_calibration_fossil_genus_family",
          data_components = data_calibration_components,
          run_id = run_id
        )
        NULL
      },
      error = function(error_condition) error_condition
    )

  if (
    !base::is.null(condition_calibration)
  ) {
    cli::cli_inform(
      base::c(
        "Rerun the scoped calibration in PowerShell with the command below.",
        "i" = "Accepted representative results are reused."
      )
    )
    base::writeLines(
      build_main_analysis_recovery_commands(
        data_components = data_calibration_components
      )
    )
    cli::cli_abort(
      "Fossil calibration failed; model fitting was not run.",
      parent = condition_calibration
    )
  }
}


#----------------------------------------------------------#
# 3. Stage 03: fossil model fitting -----
#----------------------------------------------------------#

# Each fitting pipeline checks that the calibration evidence and the
#   published budgets of its own resolutions are current before fitting.
if (
  sel_stages %in% base::c("fitting", "all")
) {
  vec_fitting_files <-
    base::c(
      "01_fit_paleo_spatial_continental.R",
      "02_fit_paleo_spatial_regional.R",
      "03_fit_paleo_spatial_local.R",
      "07_fit_paleo_temporal_europe.R",
      "08_fit_paleo_temporal_america.R",
      "09_fit_paleo_temporal_asia.R"
    )

  data_fitting_components <-
    tibble::tibble(
      component_id = stringr::str_remove(vec_fitting_files, "[.]R$"),
      script_path = fs::path(
        "R/02_Main_analyses/03_Model_fitting/_components",
        vec_fitting_files
      ),
      environment = base::rep(
        base::list(base::character(0)),
        base::length(vec_fitting_files)
      )
    )

  data_fitting_components$environment[
    stringr::str_detect(vec_fitting_files, "_spatial_")
  ] <- base::list(vec_spatial_environment)

  condition_fitting <-
    base::tryCatch(
      expr = {
        run_main_analysis_stage(
          stage_id = "03_model_fitting_fossil_genus_family",
          data_components = data_fitting_components,
          run_id = run_id,
          next_stage_script = stringr::str_c(
            "R/03_Supplementary_analyses/Validation/Model_stores/",
            "Validate_model_stores.R"
          )
        )
        NULL
      },
      error = function(error_condition) error_condition
    )

  if (
    !base::is.null(condition_fitting)
  ) {
    cli::cli_inform(
      "Rerun a failed fitting component in PowerShell with:"
    )
    base::writeLines(
      build_main_analysis_recovery_commands(
        data_components = data_fitting_components
      )
    )
    cli::cli_abort(
      "Fossil model fitting failed.",
      parent = condition_fitting
    )
  }
}
