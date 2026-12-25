#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#       Ridge refits of covariance-penalised fossil models
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Refits every fossil-pollen sjSDM model whose covariance penalty is above
#   0 with the same penalty strength as a pure ridge penalty, and otherwise
#   identical data, regularisation and fitting budget. A model whose
#   selection status is not "selected" (incomplete production
#   cross-validation) is left out. In one store:
#   - the ridge penalty scored on the stored cross-validation folds of
#     every model whose own cross-validation chose the penalty, with the
#     decision rule of the ridge cross-validation check;
#   - per model a ridge refit with the production seed and its variance
#     partition, seed replicates for the reproducibility ceiling, and for
#     the temporal slices an unpenalised refit with its partition;
#   - pass-through controls that must reproduce the production fold
#     scores, matrix and partition.
#   The production stores are only read.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

base::suppressWarnings(
  library(
    "here",
    quietly = TRUE,
    warn.conflicts = FALSE,
    verbose = FALSE
  )
)

base::suppressMessages(
  base::suppressWarnings(
    base::source(
      here::here("R/___setup_project___.R")
    )
  )
)

vec_function_files <-
  base::list.files(
    path = here::here("R/Functions/"),
    pattern = "*.R",
    recursive = TRUE,
    full.names = TRUE
  ) |>
  purrr::discard(
    ~ stringr::str_detect(.x, "_outdated|_legacy")
  )

targets::tar_source(files = vec_function_files)

# A failed model is recorded and the other models go on; the runner
#   reports the failed targets after the run.
targets::tar_option_set(
  seed = load_active_config_value("seed"),
  format = "qs",
  error = "continue"
)


#----------------------------------------------------------#
# 1. Configuration and source records -----
#----------------------------------------------------------#

list_targets_setup <-
  base::list(
    # The designs, the seeds, the frozen decision rule and the control
    #   tolerances of the active profile; read on every run so that a
    #   configuration change reaches the targets below.
    targets::tar_target(
      name = "config_penalised_ridge",
      command = load_active_config_value("penalised_ridge"),
      cue = targets::tar_cue(mode = "always")
    ),
    # The settings of the refits alone, shared by the smoke and the full
    #   profile. A refit is reused after a switch of profile when its
    #   design row is the same. Only the ridge refits of models with seed
    #   replicates run again, because their rows hold the number of
    #   replicates.
    targets::tar_target(
      name = "config_penalised_ridge_fitting",
      command = purrr::chuck(config_penalised_ridge, "fitting")
    ),
    # The pinned file of production association records that the models
    #   are selected from.
    targets::tar_target(
      name = "file_penalised_ridge_source_records",
      command = here::here(
        purrr::chuck(config_penalised_ridge, "source_records_file")
      ),
      format = "file"
    ),
    # The pinned production records read into memory, so that the designs
    #   rerun when the pinned file changes.
    targets::tar_target(
      name = "data_penalised_ridge_source_records",
      command = qs2::qs_read(file = file_penalised_ridge_source_records)
    )
  )


#----------------------------------------------------------#
# 2. Ridge score on the stored folds -----
#----------------------------------------------------------#

list_targets_rescore <-
  base::list(
    # One row per cross-validation run: every own-CV penalised model of
    #   each resolution with the ridge penalty, plus the controls with the
    #   selected candidate unchanged.
    targets::tar_target(
      name = "data_penalised_ridge_rescore_design",
      command = dplyr::bind_rows(
        build_association_ridge_cv_design(
          data_source_records = data_penalised_ridge_source_records,
          list_config = purrr::chuck(config_penalised_ridge, "rescore", "genus")
        ),
        build_association_ridge_cv_design(
          data_source_records = data_penalised_ridge_source_records,
          list_config = purrr::chuck(
            config_penalised_ridge,
            "rescore",
            "family"
          )
        )
      )
    ),
    # One branch per run, so that a failed model does not stop the others
    #   and a run can resume. The folds run one after another on the GPU.
    targets::tar_target(
      name = "data_penalised_ridge_rescore_fold_metrics",
      command = fit_association_ridge_cv_model(
        data_design_row = data_penalised_ridge_rescore_design
      ),
      pattern = map(data_penalised_ridge_rescore_design)
    ),
    # The stored fold scores of every candidate of every scored model.
    targets::tar_target(
      name = "data_penalised_ridge_rescore_production_fold_metrics",
      command = load_association_cv_fold_metrics(
        data_design = data_penalised_ridge_rescore_design
      )
    ),
    # Per model, the score of the ridge penalty against the selected and
    #   the unpenalised candidates, and the frozen decision rule.
    targets::tar_target(
      name = "data_penalised_ridge_rescore_comparison",
      command = summarise_association_ridge_cv_comparison(
        data_fold_metrics_run = data_penalised_ridge_rescore_fold_metrics,
        data_fold_metrics_production =
          data_penalised_ridge_rescore_production_fold_metrics,
        max_difference_in_repeat_sd = purrr::chuck(
          config_penalised_ridge,
          "decision_rule",
          "max_difference_in_repeat_sd"
        )
      )
    ),
    # Whether each control reproduces its stored fold scores.
    targets::tar_target(
      name = "data_penalised_ridge_rescore_control",
      command = diagnose_association_ridge_cv_control(
        data_fold_metrics_run = data_penalised_ridge_rescore_fold_metrics,
        data_fold_metrics_production =
          data_penalised_ridge_rescore_production_fold_metrics,
        tolerance = purrr::chuck(
          config_penalised_ridge,
          "control",
          "tolerance_fold_metric"
        )
      )
    )
  )


#----------------------------------------------------------#
# 3. Refits and variance partitions -----
#----------------------------------------------------------#

list_targets_refit <-
  base::list(
    # One row per refit: every penalised model with a complete production
    #   cross-validation, per variant the production seed and the seed
    #   replicates, plus the pass-through controls.
    targets::tar_target(
      name = "data_penalised_ridge_design",
      command = build_association_penalised_ridge_design(
        data_source_records = data_penalised_ridge_source_records,
        list_config = purrr::chuck(config_penalised_ridge, "design")
      )
    ),
    # One branch per refit, so that a failed fit does not stop the others
    #   and a run can resume. A refit with the production seed also holds
    #   its variance partition. The fits run one after another on the GPU.
    targets::tar_target(
      name = "data_penalised_ridge_fit",
      command = fit_association_penalised_ridge_model(
        data_design_row = data_penalised_ridge_design,
        min_n_taxa = purrr::chuck(
          config_penalised_ridge_fitting,
          "min_n_taxa"
        ),
        max_linear_trend_slope = purrr::chuck(
          config_penalised_ridge_fitting,
          "convergence",
          "max_linear_trend_slope"
        ),
        max_median_diff = purrr::chuck(
          config_penalised_ridge_fitting,
          "convergence",
          "max_median_diff"
        )
      ),
      pattern = map(data_penalised_ridge_design)
    ),
    # The refit records without the variance partitions, one branch per
    #   refit, so that the similarity targets do not load the partitions.
    targets::tar_target(
      name = "data_penalised_ridge_refit_records",
      command = dplyr::select(
        data_penalised_ridge_fit,
        -dplyr::any_of("list_variance_partition")
      ),
      pattern = map(data_penalised_ridge_fit)
    )
  )


#----------------------------------------------------------#
# 4. Controls -----
#----------------------------------------------------------#

list_targets_control <-
  base::list(
    # The design rows of the pass-through controls.
    targets::tar_target(
      name = "data_penalised_ridge_control_design",
      command = dplyr::filter(
        data_penalised_ridge_design,
        .data[["regularization_variant"]] == "production"
      )
    ),
    # The stored production model of every control.
    targets::tar_target(
      name = "data_penalised_ridge_production_records",
      command = load_association_production_records(
        data_design = data_penalised_ridge_control_design,
        max_linear_trend_slope = purrr::chuck(
          config_penalised_ridge_fitting,
          "convergence",
          "max_linear_trend_slope"
        ),
        max_median_diff = purrr::chuck(
          config_penalised_ridge_fitting,
          "convergence",
          "max_median_diff"
        )
      )
    ),
    # The stored production variance partition of every control.
    targets::tar_target(
      name = "data_penalised_ridge_production_partitions",
      command = load_association_production_partitions(
        data_design = data_penalised_ridge_control_design
      )
    ),
    # Whether each control reproduces its production matrix and partition.
    targets::tar_target(
      name = "data_penalised_ridge_control",
      command = diagnose_association_penalised_ridge_control(
        data_refit_records = dplyr::filter(
          data_penalised_ridge_fit,
          .data[["regularization_variant"]] == "production"
        ),
        data_production_records = data_penalised_ridge_production_records,
        data_production_partitions =
          data_penalised_ridge_production_partitions,
        tolerance_correlation = purrr::chuck(
          config_penalised_ridge,
          "control",
          "tolerance_correlation"
        ),
        tolerance_partition = purrr::chuck(
          config_penalised_ridge,
          "control",
          "tolerance_partition"
        )
      )
    )
  )


#----------------------------------------------------------#
# 5. Reproducibility ceiling -----
#----------------------------------------------------------#

list_targets_ceiling <-
  base::list(
    # Every record: control production models and refits.
    targets::tar_target(
      name = "data_penalised_ridge_records",
      command = dplyr::bind_rows(
        data_penalised_ridge_production_records,
        data_penalised_ridge_refit_records
      )
    ),
    # Every two records of the same model and variant; all have
    #   separation 0.
    targets::tar_target(
      name = "data_penalised_ridge_pair_table",
      command = build_association_pair_table(
        data_records = data_penalised_ridge_records,
        vec_group_columns = base::c(
          "source_model_id",
          "regularization_variant"
        ),
        separation_column = "separation_replicate",
        min_shared_taxa = purrr::chuck(
          config_penalised_ridge,
          "similarity",
          "min_shared_taxa"
        )
      )
    ),
    # The similarity modes of the analysis.
    targets::tar_target(
      name = "vec_penalised_ridge_similarity_methods",
      command = purrr::chuck(config_penalised_ridge, "similarity", "methods")
    ),
    # Pairwise similarity, one branch per mode, with the statistic of the
    #   temporal analysis.
    targets::tar_target(
      name = "data_penalised_ridge_pairs",
      command = compute_association_pair_similarity(
        data_pairs = data_penalised_ridge_pair_table,
        data_records = data_penalised_ridge_records,
        method = vec_penalised_ridge_similarity_methods,
        min_shared_taxa = purrr::chuck(
          config_penalised_ridge,
          "similarity",
          "min_shared_taxa"
        ),
        n_permutations = purrr::chuck(
          config_penalised_ridge,
          "similarity",
          "n_permutations"
        ),
        seed = purrr::chuck(config_penalised_ridge, "similarity", "seed"),
        verbose = FALSE
      ),
      pattern = map(vec_penalised_ridge_similarity_methods)
    ),
    # The ceiling of each model and variant and its decision band.
    targets::tar_target(
      name = "data_penalised_ridge_ceiling_summary",
      command = summarise_association_ceiling(
        data_pair_similarity = data_penalised_ridge_pairs,
        data_records = data_penalised_ridge_records,
        vec_group_columns = base::c(
          "source_model_id",
          "regularization_variant",
          "stage",
          "model_family",
          "continent_id",
          "tier",
          "unit_id",
          "age"
        ),
        threshold_sound = purrr::chuck(
          config_penalised_ridge,
          "decision_rule",
          "threshold_sound"
        ),
        threshold_noise = purrr::chuck(
          config_penalised_ridge,
          "decision_rule",
          "threshold_noise"
        )
      )
    ),
    # Whether each matrix holds any association at all.
    targets::tar_target(
      name = "data_penalised_ridge_matrix_strength",
      command = summarise_association_matrix_strength(
        data_records = data_penalised_ridge_records,
        threshold_abs_correlation = purrr::chuck(
          config_penalised_ridge,
          "decision_rule",
          "threshold_abs_correlation"
        )
      )
    )
  )


#----------------------------------------------------------#
# 6. Targets -----
#----------------------------------------------------------#

base::c(
  list_targets_setup,
  list_targets_rescore,
  list_targets_refit,
  list_targets_control,
  list_targets_ceiling
)
