#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     Cross-validation check of a ridge covariance penalty
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Scores, on the stored cross-validation folds, the selected candidate of
#   every fossil-pollen model whose own cross-validation chose a covariance
#   penalty, once more with the covariance penalty changed to pure ridge,
#   and compares the score with the stored scores of the selected and the
#   unpenalised candidates. Two controls rerun the selected candidate
#   unchanged and must reproduce its stored scores. The production stores
#   are only read; every new fold score is stored here.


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
# 1. Targets -----
#----------------------------------------------------------#

base::list(
  # The design, the frozen decision rule and the control tolerance of the
  #   active profile; read on every run so that a configuration change
  #   reaches the targets below.
  targets::tar_target(
    name = "config_association_ridge_cv",
    command = load_active_config_value("association_ridge_cv"),
    cue = targets::tar_cue(mode = "always")
  ),
  # The pinned file of production association records that the models
  #   are selected from.
  targets::tar_target(
    name = "file_association_ridge_cv_source_records",
    command = here::here(
      purrr::chuck(config_association_ridge_cv, "source_records_file")
    ),
    format = "file"
  ),
  # The pinned production records read into memory, so that the design
  #   reruns when the pinned file changes.
  targets::tar_target(
    name = "data_association_ridge_cv_source_records",
    command = qs2::qs_read(file = file_association_ridge_cv_source_records)
  ),
  # One row per run: every selected model with the ridge penalty, plus the
  #   controls with the selected candidate unchanged.
  targets::tar_target(
    name = "data_association_ridge_cv_design",
    command = build_association_ridge_cv_design(
      data_source_records = data_association_ridge_cv_source_records,
      list_config = purrr::chuck(config_association_ridge_cv, "design")
    )
  ),
  # One branch per run, so that a failed model does not stop the others
  #   and a run can resume. The folds run one after another on the GPU.
  targets::tar_target(
    name = "data_association_ridge_cv_fold_metrics",
    command = fit_association_ridge_cv_model(
      data_design_row = data_association_ridge_cv_design
    ),
    pattern = map(data_association_ridge_cv_design)
  ),
  # The stored fold scores of every candidate of every selected model.
  targets::tar_target(
    name = "data_association_ridge_cv_production_fold_metrics",
    command = load_association_cv_fold_metrics(
      data_design = data_association_ridge_cv_design
    )
  ),
  # Per model, the score of the ridge penalty against the selected and the
  #   unpenalised candidates, and the frozen decision rule.
  targets::tar_target(
    name = "data_association_ridge_cv_comparison",
    command = summarise_association_ridge_cv_comparison(
      data_fold_metrics_run = data_association_ridge_cv_fold_metrics,
      data_fold_metrics_production =
        data_association_ridge_cv_production_fold_metrics,
      max_difference_in_repeat_sd = purrr::chuck(
        config_association_ridge_cv,
        "decision_rule",
        "max_difference_in_repeat_sd"
      )
    )
  ),
  # Whether each control reproduces its stored fold scores.
  targets::tar_target(
    name = "data_association_ridge_cv_control",
    command = diagnose_association_ridge_cv_control(
      data_fold_metrics_run = data_association_ridge_cv_fold_metrics,
      data_fold_metrics_production =
        data_association_ridge_cv_production_fold_metrics,
      tolerance = purrr::chuck(
        config_association_ridge_cv,
        "control",
        "tolerance"
      )
    )
  )
)
