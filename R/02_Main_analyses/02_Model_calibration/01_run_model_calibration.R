#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#              Run stage 02: model calibration
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Workflow contract:
#   Requires stage 01 preparation. It inventories cached folds, calibrates all
#   representatives sequentially, publishes budgets, and validates config.yml.
#   Accepted representative results are reused after interruption.
#   BIODYNAMICS_CALIBRATION_GROUP_IDS (comma-separated analysis x resolution
#   groups) limits the run to those groups; the components inherit it.
#   Incompatible evidence of representatives in scope is moved to
#   Data/Temp/Sjsdm_cv_calibration/_archive/ before calibration.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)
source(here::here("R/___setup_project___.R"))

# A dry run applies to the inventory component only. With the flag set, a
#   full run would calibrate and publish against the unchanged inventory.
if (
  base::identical(
    base::tolower(base::Sys.getenv("BIODYNAMICS_CALIBRATION_DRY_RUN")),
    "true"
  )
) {
  cli::cli_abort(
    base::c(
      "BIODYNAMICS_CALIBRATION_DRY_RUN is set to true.",
      "i" = stringr::str_c(
        "A dry run applies to the inventory component only. Remove the ",
        "variable before a calibration or publication run."
      )
    )
  )
}

run_id <-
  base::format(base::Sys.time(), "%Y%m%d_%H%M%S")
path_component_root <-
  "R/02_Main_analyses/02_Model_calibration/_components"
# Unset, every group is in scope, which is the unscoped behaviour.
vec_group_ids <-
  resolve_sjsdm_cv_calibration_group_ids()
path_run_summary <-
  here::here(
    "Documentation",
    "Reports",
    "Model_calibration",
    "sjsdm_cv_fit_budget",
    "scoped_runs",
    run_id
  )


#----------------------------------------------------------#
# 1. Build preparation inventory -----
#----------------------------------------------------------#

run_main_analysis_stage(
  stage_id = "02_model_calibration",
  data_components = tibble::tibble(
    component_id = "01_build_calibration_inventory",
    script_path = fs::path(
      path_component_root,
      "01_build_sjsdm_cv_calibration_inventory.R"
    )
  ),
  run_id = run_id
)


#----------------------------------------------------------#
# 2. Calibrate every selected representative -----
#----------------------------------------------------------#

file_representatives <-
  here::here(
    "Documentation",
    "Reports",
    "Model_calibration",
    "sjsdm_cv_fit_budget",
    "calibration_representatives.csv"
  )
data_representatives <-
  readr::read_csv(
    file = file_representatives,
    show_col_types = FALSE
  ) |>
  filter_sjsdm_cv_calibration_groups(vec_group_ids = vec_group_ids) |>
  dplyr::mutate(
    profile_id = dplyr::if_else(
      .data[["is_temporal"]],
      stringr::str_c(
        "project_paleo_temporal_",
        .data[["continent_id"]]
      ),
      stringr::str_c(
        "project_",
        .data[["analysis_id"]],
        "_",
        .data[["tier_id"]]
      )
    ),
    component_id = stringr::str_c(
      "02_calibrate_",
      .data[["profile_id"]],
      "_",
      .data[["scale_id"]],
      "_",
      .data[["resolution_id"]]
    )
  ) |>
  dplyr::rowwise() |>
  dplyr::mutate(
    environment = base::list(
      stats::setNames(
        base::c(
          .data[["profile_id"]],
          .data[["scale_id"]],
          .data[["resolution_id"]]
        ),
        base::c(
          "SJSMD_CALIBRATION_PROFILE",
          "SJSMD_CALIBRATION_SCALE_ID",
          "SJSMD_CALIBRATION_RESOLUTION"
        )
      )
    )
  ) |>
  dplyr::ungroup()
data_calibration_components <-
  data_representatives |>
  dplyr::transmute(
    component_id = .data[["component_id"]],
    script_path = fs::path(
      path_component_root,
      "02_run_one_sjsdm_cv_fit_budget_calibration.R"
    ),
    environment = .data[["environment"]]
  )

# Evidence of different analytical inputs would stop its component, and
#   the README requires archiving it before a restart. Folders are moved,
#   never deleted; compatible and legacy evidence stays for reuse.
data_evidence_archive <-
  save_sjsdm_cv_calibration_evidence_archive(
    data_representatives = data_representatives,
    run_id = run_id
  )

# Failures are kept until the run summary has been written.
condition_calibration <-
  base::tryCatch(
    expr = {
      run_main_analysis_stage(
        stage_id = "02_model_calibration",
        data_components = data_calibration_components,
        run_id = run_id,
        continue_on_error = TRUE
      )
      NULL
    },
    error = function(error_condition) error_condition
  )


#----------------------------------------------------------#
# 3. Summarise the calibration run -----
#----------------------------------------------------------#

data_new_budgets <-
  data_representatives |>
  dplyr::select("profile_id", "scale_id", "resolution_id") |>
  purrr::pmap(
    .f = ~ {
      profile_id_result <- ..1
      scale_id_result <- ..2
      resolution_id_result <- ..3
      file_result <-
        here::here(
          "Data", "Temp", "Sjsdm_cv_calibration", profile_id_result,
          scale_id_result, resolution_id_result, "calibration_result.qs"
        )
      list_result <-
        if (
          base::file.exists(file_result)
        ) {
          qs2::qs_read(file = file_result)
        } else {
          NULL
        }
      if (
        !base::identical(
          purrr::pluck(
            .x = list_result,
            "calibration_status"
          ),
          "accepted"
        )
      ) {
        return(NULL)
      }
      purrr::chuck(list_result, "data_accepted_budget") |>
        dplyr::slice_head(n = 1L) |>
        dplyr::select(
          "budget_order", "n_iter_initial", "n_iter_max", "n_sampling"
        ) |>
        dplyr::mutate(
          profile_id = profile_id_result,
          scale_id = scale_id_result,
          resolution_id = resolution_id_result
        )
    }
  ) |>
  purrr::list_rbind()
data_run_summary <-
  summarise_sjsdm_cv_calibration_run(
    data_representatives = data_representatives,
    data_component_status = readr::read_csv(
      here::here(
        "Data", "Temp", "Main_analysis_execution", "02_model_calibration",
        run_id, "component_status.csv"
      ),
      col_types = readr::cols(.default = readr::col_character())
    ),
    data_archive = data_evidence_archive,
    data_new_budgets = dplyr::bind_rows(
      tibble::tibble(
        profile_id = base::character(),
        scale_id = base::character(),
        resolution_id = base::character(),
        budget_order = base::integer(),
        n_iter_initial = base::integer(),
        n_iter_max = base::integer(),
        n_sampling = base::integer()
      ),
      data_new_budgets
    )
  )
fs::dir_create(path_run_summary)
readr::write_csv(
  tibble::tibble(run_id = run_id, group_id = vec_group_ids),
  fs::path(path_run_summary, "calibration_groups.csv"),
  na = "NA"
)
readr::write_csv(
  data_run_summary,
  fs::path(path_run_summary, "representative_summary.csv"),
  na = "NA"
)
cli::cli_inform(
  "Calibration run summary: {.path {path_run_summary}}"
)
if (
  !base::is.null(condition_calibration)
) {
  cli::cli_abort(
    base::c(
      "Calibration of at least one representative failed.",
      "i" = "Run summary: {.path {path_run_summary}}"
    ),
    parent = condition_calibration
  )
}


#----------------------------------------------------------#
# 4. Publish budgets and validate generated configuration -----
#----------------------------------------------------------#

data_publication_components <-
  tibble::tibble(
    component_id = base::c(
      "03_publish_cv_fit_budgets",
      "04_generate_configuration",
      "05_validate_configuration"
    ),
    script_path = base::c(
      fs::path(
        path_component_root,
        "03_publish_sjsdm_cv_fit_budgets.R"
      ),
      "R/03_Supplementary_analyses/Validation/Configuration/",
      "R/03_Supplementary_analyses/Validation/Configuration/"
    )
  ) |>
  dplyr::mutate(
    script_path = dplyr::case_when(
      .data[["component_id"]] == "04_generate_configuration" ~
        stringr::str_c(.data[["script_path"]],
                       "Generate_configuration.R"),
      .data[["component_id"]] == "05_validate_configuration" ~
        stringr::str_c(.data[["script_path"]],
                       "Check_configuration.R"),
      .default = .data[["script_path"]]
    )
  )

data_stage_status <-
  run_main_analysis_stage(
    stage_id = "02_model_calibration",
    data_components = data_publication_components,
    run_id = run_id,
    next_stage_script = paste(
      "R/02_Main_analyses/03_Model_fitting/",
      "01_run_model_fitting.R",
      sep = ""
    )
  )
