#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     Run the cross-validation check of a ridge penalty
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Runs the cross-validation check of a ridge covariance penalty in its own
#   store. The stage is the first command-line argument:
#   - "manifest" (default): lists the targets and the runs, fits nothing;
#   - "smoke": runs project_paleo_association_ridge_cv_smoke (the two
#     control models, ridge and control) in a separate store and reports
#     the time per fold;
#   - "full": every selected model (about 850 GPU fold fits).
#   The production stores are only read: their metadata checksums are
#   taken before and after the run, and any change stops the script.
#
# Usage, from the repository root:
#   rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/
#     Association_ridge_cv/run_association_ridge_cv.R smoke


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)

vec_arguments <-
  base::commandArgs(trailingOnly = TRUE)

stage <-
  if (
    base::length(vec_arguments) == 0L
  ) {
    "manifest"
  } else {
    vec_arguments[[1L]]
  }

vec_profile_by_stage <-
  base::c(
    manifest = "project_paleo_association_ridge_cv",
    smoke = "project_paleo_association_ridge_cv_smoke",
    full = "project_paleo_association_ridge_cv"
  )

assertthat::assert_that(
  stage %in% base::names(vec_profile_by_stage),
  msg = stringr::str_c(
    "The stage must be one of ",
    stringr::str_c(base::names(vec_profile_by_stage), collapse = ", "),
    "."
  )
)

path_pipeline <-
  "R/Pipelines/pipeline_paleo_association_ridge_cv.R"


#----------------------------------------------------------#
# 1. Set active configuration -----
#----------------------------------------------------------#

profile_id <-
  vec_profile_by_stage[[stage]]

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

list_config_ridge_cv <-
  load_active_config_value("association_ridge_cv")

data_design <-
  build_association_ridge_cv_design(
    data_source_records = qs2::qs_read(
      file = here::here(
        purrr::chuck(list_config_ridge_cv, "source_records_file")
      )
    ),
    list_config = purrr::chuck(list_config_ridge_cv, "design")
  )

vec_production_store_paths <-
  data_design |>
  dplyr::pull("store_path") |>
  base::unique() |>
  here::here()

cli::cli_inform(
  c(
    "i" = "Profile {.val {profile_id}}: {base::nrow(data_design)} runs of
    {dplyr::n_distinct(data_design[['source_model_id']])} models from
    {base::length(vec_production_store_paths)} production stores."
  )
)

print(
  dplyr::count(
    data_design,
    .data[["model_family"]],
    .data[["continent_id"]],
    .data[["candidate_role"]]
  ),
  n = Inf
)


#----------------------------------------------------------#
# 2. Manifest -----
#----------------------------------------------------------#

if (
  stage == "manifest"
) {
  data_manifest <-
    targets::tar_manifest(
      script = here::here(path_pipeline),
      callr_function = NULL
    )

  print(dplyr::select(data_manifest, "name", "pattern"), n = Inf)

  cli::cli_inform(
    c("v" = "Manifest only: nothing was fitted.")
  )
}


#----------------------------------------------------------#
# 3. Run the folds -----
#----------------------------------------------------------#

if (
  stage != "manifest"
) {
  data_checksums_before <-
    compute_store_metadata_checksums(
      vec_store_paths = vec_production_store_paths
    )

  time_start <-
    base::Sys.time()

  run_pipeline(
    sel_script = path_pipeline,
    plot_progress = FALSE
  )

  time_elapsed <-
    base::difftime(base::Sys.time(), time_start, units = "mins")

  data_checksums_after <-
    compute_store_metadata_checksums(
      vec_store_paths = vec_production_store_paths
    )

  # Every column of the checksum table is a key, so `by` takes its names
  #   rather than a dplyr::join_by() listing them.
  data_checksums_changed <-
    dplyr::anti_join(
      data_checksums_before,
      data_checksums_after,
      by = base::names(data_checksums_before)
    )

  if (
    base::nrow(data_checksums_changed) > 0L
  ) {
    cli::cli_abort(
      c(
        "A production store changed during the run.",
        "x" = "{data_checksums_changed[['store_path']]}"
      )
    )
  }

  cli::cli_inform(
    c(
      "v" = "Production stores unchanged
      ({base::length(vec_production_store_paths)} checked).",
      "i" = "Run time: {base::round(base::as.numeric(time_elapsed), 1)}
      min."
    )
  )

  path_store <-
    resolve_pipeline_store_path(
      pipeline_script = here::here(path_pipeline),
      target_store = load_active_config_value("target_store")
    )

  # The pipeline goes on after a failed model, so failures are listed
  #   here; a rerun reuses every finished model.
  data_target_errors <-
    targets::tar_meta(
      fields = "error",
      complete_only = TRUE,
      store = path_store
    )

  if (
    base::nrow(data_target_errors) > 0L
  ) {
    cli::cli_abort(
      c(
        "{base::nrow(data_target_errors)} target{?s} failed.",
        "x" = "{data_target_errors[['name']]}",
        "i" = "Rerun the stage after the cause is resolved; finished
        models are reused."
      )
    )
  }


  #----------------------------------------------------------#
  # 4. Report the folds, the controls and the comparison -----
  #----------------------------------------------------------#

  data_fold_metrics <-
    targets::tar_read(
      name = "data_association_ridge_cv_fold_metrics",
      store = path_store
    )

  print(
    data_fold_metrics |>
      dplyr::summarise(
        n_folds = dplyr::n(),
        n_ok = base::sum(
          .data[["fit_status"]] == "ok" & .data[["converged"]],
          na.rm = TRUE
        ),
        seconds_median = stats::median(.data[["fit_seconds"]]),
        seconds_max = base::max(.data[["fit_seconds"]]),
        seconds_total = base::sum(.data[["fit_seconds"]]),
        .by = "candidate_role"
      ),
    n = Inf
  )

  data_control <-
    targets::tar_read(
      name = "data_association_ridge_cv_control",
      store = path_store
    )

  print(data_control, n = Inf, width = Inf)

  print(
    targets::tar_read(
      name = "data_association_ridge_cv_comparison",
      store = path_store
    ),
    n = Inf,
    width = Inf
  )

  vec_controls_failed <-
    data_control |>
    dplyr::filter(!.data[["flag_reproduced"]]) |>
    dplyr::pull("source_model_id")

  if (
    base::length(vec_controls_failed) > 0L
  ) {
    cli::cli_abort(
      c(
        "A control did not reproduce its stored fold scores.",
        "x" = "{vec_controls_failed}"
      )
    )
  }

  cli::cli_inform(
    c("v" = "Every control reproduced its stored fold scores.")
  )
}
