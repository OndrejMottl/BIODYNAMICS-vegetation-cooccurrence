#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#      Run the recovery refits of penalised association models
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Runs the recovery refits of the covariance-penalised fossil-pollen
#   models in their own store. The stage is the first command-line
#   argument:
#   - "manifest" (default): lists the targets and the refits, fits nothing;
#   - "smoke": runs project_paleo_association_recovery_smoke (one European
#     slice and one local unit, a few refits) in a separate store and
#     reports the time per fit;
#   - "temporal": the temporal slices (about 550 GPU fits);
#   - "regional": adds the regional units (about 200 GPU fits);
#   - "full": adds the local units (about 440 GPU fits).
#   The last three share one store, so each stage keeps the refits of the
#   stages before it. The production stores are only read: their metadata
#   checksums are taken before and after the run, and any change stops
#   the script.
#
# Usage, from the repository root:
#   rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/
#     Association_recovery/run_association_recovery.R smoke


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
    manifest = "project_paleo_association_recovery",
    smoke = "project_paleo_association_recovery_smoke",
    temporal = "project_paleo_association_recovery_temporal",
    regional = "project_paleo_association_recovery_regional",
    full = "project_paleo_association_recovery"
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
  "R/Pipelines/pipeline_paleo_association_recovery.R"


#----------------------------------------------------------#
# 1. Set active configuration -----
#----------------------------------------------------------#

profile_id <-
  vec_profile_by_stage[[stage]]

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

list_config_recovery <-
  load_active_config_value("association_recovery")

data_design <-
  build_association_recovery_design(
    data_source_records = qs2::qs_read(
      file = here::here(
        purrr::chuck(list_config_recovery, "source_records_file")
      )
    ),
    list_config = purrr::chuck(list_config_recovery, "design")
  )

vec_production_store_paths <-
  data_design |>
  dplyr::pull("store_path") |>
  base::unique() |>
  here::here()

cli::cli_inform(
  c(
    "i" = "Profile {.val {profile_id}}: {base::nrow(data_design)} refits of
    {dplyr::n_distinct(data_design[['source_model_id']])} models from
    {base::length(vec_production_store_paths)} production stores."
  )
)

print(
  dplyr::count(
    data_design,
    .data[["stage"]],
    .data[["continent_id"]],
    .data[["regularization_variant"]]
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
# 3. Run the refits -----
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

  # The pipeline goes on after a failed refit, so failures are listed
  #   here; a rerun reuses every finished refit.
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
        "i" = "Rerun the stage after the cause is resolved; finished refits
        are reused."
      )
    )
  }


  #----------------------------------------------------------#
  # 4. Report the fits and the ceilings -----
  #----------------------------------------------------------#

  data_fits <-
    targets::tar_read(
      name = "data_association_recovery_fit",
      store = path_store
    )

  print(
    data_fits |>
      dplyr::summarise(
        n_fits = dplyr::n(),
        n_converged = base::sum(.data[["flag_converged"]]),
        seconds_median = stats::median(.data[["fit_seconds"]]),
        seconds_max = base::max(.data[["fit_seconds"]]),
        .by = base::c("stage", "regularization_variant")
      ),
    n = Inf
  )

  print(
    targets::tar_read(
      name = "data_association_recovery_ceiling_summary",
      store = path_store
    ) |>
      dplyr::filter(.data[["method"]] == "union_zero") |>
      dplyr::select(
        "source_model_id",
        "regularization_variant",
        "n_seed_replicates",
        "ceiling_median",
        "ceiling_min",
        "ceiling_max",
        "similarity_production_seed_check",
        "ceiling_band"
      ),
    n = Inf,
    width = Inf
  )
}
