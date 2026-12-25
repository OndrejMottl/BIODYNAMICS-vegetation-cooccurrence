#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     Ridge refits of covariance-penalised fossil models
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Runs R/Pipelines/pipeline_paleo_penalised_ridge.R in its own store:
#   every fossil-pollen model whose covariance penalty is above 0 is
#   scored with a pure ridge penalty on its stored folds and refitted with
#   it, with its variance partition and reproducibility ceiling. The stage
#   is the first command-line argument:
#   - "manifest" (default): lists the targets and the design, fits nothing;
#   - "smoke": runs project_paleo_penalised_ridge_smoke (two controls, one
#     Northern Asian slice, one family model, two seed replicates) in the
#     store of the full run; refused once that store holds the full
#     design, because it would replace the summaries of all models;
#   - "full": every penalised model whose production cross-validation is
#     complete; reuses the fold scores of the smoke run and its refits,
#     except the ridge refits of models with seed replicates.
#   The production stores are only read: their metadata checksums are
#   taken before and after the run, also when a target fails, and any
#   change stops the script.
# Workflow contract:
#   Requires the fitted fossil stores of this stage and the pinned
#   association records of 19 December 2026 in Outputs/Data/ (written by
#   R/02_Main_analyses/04_Synthesis/_components/
#   05_build_association_matrix_records.R). It is not yet called by
#   01_run_model_fitting.R; it runs on its own, one GPU job at a time.
#
# Usage, from the repository root:
#   rig run -r 4.5.1 R/02_Main_analyses/03_Model_fitting/_components/
#     10_fit_paleo_penalised_ridge.R smoke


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
    manifest = "project_paleo_penalised_ridge",
    smoke = "project_paleo_penalised_ridge_smoke",
    full = "project_paleo_penalised_ridge"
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
  "R/Pipelines/pipeline_paleo_penalised_ridge.R"


#----------------------------------------------------------#
# 1. Set active configuration and designs -----
#----------------------------------------------------------#

profile_id <-
  vec_profile_by_stage[[stage]]

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

list_config_penalised_ridge <-
  load_active_config_value("penalised_ridge")

data_source_records <-
  qs2::qs_read(
    file = here::here(
      purrr::chuck(list_config_penalised_ridge, "source_records_file")
    )
  )

data_rescore_design <-
  dplyr::bind_rows(
    build_association_ridge_cv_design(
      data_source_records = data_source_records,
      list_config = purrr::chuck(
        list_config_penalised_ridge,
        "rescore",
        "genus"
      )
    ),
    build_association_ridge_cv_design(
      data_source_records = data_source_records,
      list_config = purrr::chuck(
        list_config_penalised_ridge,
        "rescore",
        "family"
      )
    )
  )

data_design <-
  build_association_penalised_ridge_design(
    data_source_records = data_source_records,
    list_config = purrr::chuck(list_config_penalised_ridge, "design")
  )

vec_production_store_paths <-
  base::c(
    dplyr::pull(data_rescore_design, "store_path"),
    dplyr::pull(data_design, "store_path")
  ) |>
  base::unique() |>
  here::here()

cli::cli_inform(
  c(
    "i" = "Profile {.val {profile_id}}: {base::nrow(data_rescore_design)}
    cross-validation runs of
    {dplyr::n_distinct(data_rescore_design[['source_model_id']])} models
    and {base::nrow(data_design)} refits
    ({base::sum(data_design[['flag_variance_partition']])} with a variance
    partition) of {dplyr::n_distinct(data_design[['source_model_id']])}
    models, from {base::length(vec_production_store_paths)} production
    stores."
  )
)

print(
  dplyr::count(
    data_rescore_design,
    .data[["model_family"]],
    .data[["candidate_role"]]
  ),
  n = Inf
)

print(
  dplyr::count(
    data_design,
    .data[["resolution_id"]],
    .data[["stage"]],
    .data[["regularization_variant"]],
    .data[["replicate_type"]]
  ),
  n = Inf
)


path_store <-
  resolve_pipeline_store_path(
    pipeline_script = here::here(path_pipeline),
    target_store = load_active_config_value("target_store")
  )

# The smoke run shares the store of the full run. After a full run it would
#   rebuild every summary from its few models, so it stops here.
if (
  stage == "smoke" && targets::tar_exist_meta(store = path_store)
) {
  vec_targets_stored <-
    targets::tar_meta(
      fields = "name",
      store = path_store
    ) |>
    dplyr::pull("name")

  n_refits_stored <-
    if (
      "data_penalised_ridge_design" %in% vec_targets_stored
    ) {
      targets::tar_read(
        name = "data_penalised_ridge_design",
        store = path_store
      ) |>
        base::nrow()
    } else {
      0L
    }

  if (
    n_refits_stored > base::nrow(data_design)
  ) {
    cli::cli_abort(
      c(
        "The smoke stage would replace the results of a larger run.",
        "x" = "The store holds a design of {n_refits_stored} refits; the
        smoke design has {base::nrow(data_design)}.",
        "i" = "Use the stage {.val full}, which reuses every finished
        refit."
      )
    )
  }
}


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
# 3. Run the folds and the refits -----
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

  # run_pipeline() stops when a target failed. Its error is kept until the
  #   production stores are compared and the failed targets are listed.
  error_pipeline <-
    rlang::catch_cnd(
      run_pipeline(
        sel_script = path_pipeline,
        plot_progress = FALSE
      ),
      classes = "error"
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
      ),
      parent = error_pipeline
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

  if (
    !base::is.null(error_pipeline) &&
      !targets::tar_exist_meta(store = path_store)
  ) {
    cli::cli_abort(
      "The pipeline stopped before it built any target.",
      parent = error_pipeline
    )
  }

  # The pipeline goes on after a failed model, so failures are listed
  #   here; a rerun reuses every finished model. Only targets and branches
  #   of the current pipeline count: the metadata keeps the error records
  #   of targets and branches that the pipeline no longer has.
  vec_manifest_targets <-
    targets::tar_manifest(
      fields = "name",
      script = here::here(path_pipeline),
      callr_function = NULL
    ) |>
    dplyr::pull("name")

  data_store_meta <-
    targets::tar_meta(
      fields = base::c("type", "error", "children"),
      store = path_store
    )

  # The current branches are the children of the current patterns.
  vec_current_branches <-
    data_store_meta |>
    dplyr::filter(
      .data[["type"]] == "pattern",
      .data[["name"]] %in% vec_manifest_targets
    ) |>
    dplyr::pull("children") |>
    base::unlist(use.names = FALSE)

  vec_current_targets <-
    base::c(vec_manifest_targets, vec_current_branches)

  data_target_errors <-
    data_store_meta |>
    dplyr::filter(
      !base::is.na(.data[["error"]]),
      .data[["name"]] %in% vec_current_targets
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
      ),
      parent = error_pipeline
    )
  }

  if (
    !base::is.null(error_pipeline)
  ) {
    cli::cli_abort(
      "The pipeline stopped before it finished.",
      parent = error_pipeline
    )
  }


  #----------------------------------------------------------#
  # 4. Report the scores, the refits and the controls -----
  #----------------------------------------------------------#

  print(
    targets::tar_read(
      name = "data_penalised_ridge_rescore_fold_metrics",
      store = path_store
    ) |>
      dplyr::summarise(
        n_folds = dplyr::n(),
        n_ok = base::sum(
          .data[["fit_status"]] == "ok" & .data[["converged"]],
          na.rm = TRUE
        ),
        seconds_median = stats::median(.data[["fit_seconds"]]),
        seconds_total = base::sum(.data[["fit_seconds"]]),
        .by = "candidate_role"
      ),
    n = Inf
  )

  print(
    targets::tar_read(
      name = "data_penalised_ridge_rescore_comparison",
      store = path_store
    ) |>
      dplyr::count(.data[["flag_ridge_supported"]]),
    n = Inf
  )

  print(
    targets::tar_read(
      name = "data_penalised_ridge_refit_records",
      store = path_store
    ) |>
      dplyr::summarise(
        n_refits = dplyr::n(),
        n_converged = base::sum(.data[["flag_converged"]], na.rm = TRUE),
        seconds_median = stats::median(.data[["fit_seconds"]]),
        seconds_total = base::sum(.data[["fit_seconds"]]),
        partition_seconds_total = base::sum(
          .data[["partition_seconds"]],
          na.rm = TRUE
        ),
        .by = base::c("regularization_variant", "replicate_type")
      ),
    n = Inf
  )

  data_rescore_control <-
    targets::tar_read(
      name = "data_penalised_ridge_rescore_control",
      store = path_store
    )

  data_control <-
    targets::tar_read(
      name = "data_penalised_ridge_control",
      store = path_store
    )

  print(data_rescore_control, n = Inf, width = Inf)
  print(data_control, n = Inf, width = Inf)

  vec_controls_failed <-
    base::c(
      data_rescore_control |>
        dplyr::filter(!.data[["flag_reproduced"]]) |>
        dplyr::pull("source_model_id"),
      data_control |>
        dplyr::filter(!.data[["flag_reproduced"]]) |>
        dplyr::pull("source_model_id")
    )

  if (
    base::length(vec_controls_failed) > 0L
  ) {
    cli::cli_abort(
      c(
        "A control did not reproduce its production model.",
        "x" = "{vec_controls_failed}"
      )
    )
  }

  cli::cli_inform(
    c(
      "v" = "Every control reproduced its stored fold scores, matrix and
      variance partition."
    )
  )
}
