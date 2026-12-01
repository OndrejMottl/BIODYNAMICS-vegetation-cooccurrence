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
# Runs the fossil-pollen components of stage 01 (preparation) and stage 03
#   (model fitting) for the genus and family resolutions only: spatial
#   components 01-03 and temporal components 07-09. The functional-type
#   branches and the modern components are not run.
#
# The spatial components read BIODYNAMICS_PALEO_RESOLUTION_IDS; this script
#   sets it to "genus,family" for each spatial component subprocess only.
#   The temporal pipelines fit genus only and ignore it.
#
# Usage (from the repository root):
#   rig run -r 4.5.1 <this script> [stages] [resource_profile]
#   stages: "preparation", "fitting" or "both" (default "both")
#   resource_profile: "shared" (default) or "dedicated", passed to the
#     preparation components as in 01_run_preparation.R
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
    "both"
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
  sel_stages %in% base::c("preparation", "fitting", "both"),
  msg = "The first argument must be preparation, fitting or both."
)
assertthat::assert_that(
  resource_profile %in% base::c("shared", "dedicated"),
  msg = "The second argument must be shared or dedicated."
)

vec_spatial_environment <-
  base::c(BIODYNAMICS_PALEO_RESOLUTION_IDS = "genus,family")

run_id <-
  base::format(base::Sys.time(), "%Y%m%d_%H%M%S")


#----------------------------------------------------------#
# 1. Stage 01: fossil preparation -----
#----------------------------------------------------------#

if (
  sel_stages %in% base::c("preparation", "both")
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

  data_preparation_status <-
    run_main_analysis_stage(
      stage_id = "01_preparation_fossil_genus_family",
      data_components = data_preparation_components,
      run_id = run_id,
      continue_on_error = TRUE
    )
}


#----------------------------------------------------------#
# 2. Stage 03: fossil model fitting -----
#----------------------------------------------------------#

# Uses the current calibrated CV budgets; stage 02 is not rerun.
if (
  sel_stages %in% base::c("fitting", "both")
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

  data_fitting_status <-
    run_main_analysis_stage(
      stage_id = "03_model_fitting_fossil_genus_family",
      data_components = data_fitting_components,
      run_id = run_id,
      next_stage_script = stringr::str_c(
        "R/03_Supplementary_analyses/Validation/Model_stores/",
        "Validate_model_stores.R"
      )
    )
}
