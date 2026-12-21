#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#          Run the reproducibility-ceiling refits
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Runs the seed and taxon-subset refits of production fossil-pollen models
#   in their own store. The stage is the first command-line argument:
#   - "manifest" (default): lists the targets and the refits, fits nothing;
#   - "smoke": runs project_paleo_association_ceiling_smoke (one European
#     slice, a few refits) and reports the time per fit;
#   - "full": runs project_paleo_association_ceiling (about 130 GPU fits).
#   The production stores are only read: their metadata checksums are
#   taken before and after the run, and any change stops the script.
#
# Usage, from the repository root:
#   rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/
#     Association_ceiling/run_association_ceiling.R smoke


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

assertthat::assert_that(
  stage %in% base::c("manifest", "smoke", "full"),
  msg = "The stage must be 'manifest', 'smoke' or 'full'."
)

path_pipeline <-
  "R/Pipelines/pipeline_paleo_association_ceiling.R"


#----------------------------------------------------------#
# 1. Set active configuration -----
#----------------------------------------------------------#

profile_id <-
  if (
    stage == "smoke"
  ) {
    "project_paleo_association_ceiling_smoke"
  } else {
    "project_paleo_association_ceiling"
  }

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

data_design <-
  build_association_replicate_design(
    list_config = load_active_config_value("association_ceiling")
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
    .data[["source_model_id"]],
    .data[["replicate_type"]]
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
  stage %in% base::c("smoke", "full")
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
      name = "data_association_replicate_fit",
      store = path_store
    )

  print(
    data_fits |>
      dplyr::summarise(
        n_fits = dplyr::n(),
        n_converged = base::sum(.data[["flag_converged"]]),
        seconds_median = stats::median(.data[["fit_seconds"]]),
        seconds_max = base::max(.data[["fit_seconds"]]),
        .by = "source_model_id"
      ),
    n = Inf
  )

  print(
    targets::tar_read(
      name = "data_association_ceiling_summary",
      store = path_store
    ) |>
      dplyr::select(
        "source_model_id",
        "method",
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
