#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     Recovery of covariance-penalised association models
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Refits the fossil-pollen sjSDM models whose cross-validation chose a
#   covariance penalty, with the covariance penalty of each recovery
#   variant (no penalty, ridge) and otherwise identical data,
#   regularisation and fitting budget, and measures the reproducibility
#   ceiling of each variant from seed replicates. The production stores
#   are only read; every refit is stored here.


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

# A failed refit is recorded and the other refits go on; the runner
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
  # The design, the seeds and the frozen decision rule of the active
  #   profile; read on every run so that a configuration change reaches
  #   the targets below.
  targets::tar_target(
    name = "config_association_recovery",
    command = load_active_config_value("association_recovery"),
    cue = targets::tar_cue(mode = "always")
  ),
  # The settings of the refits alone. The stage profiles share them, so a
  #   switch of stage does not invalidate the finished refits.
  targets::tar_target(
    name = "config_association_recovery_fitting",
    command = purrr::chuck(config_association_recovery, "fitting")
  ),
  # The pinned file of production association records that the models
  #   are selected from.
  targets::tar_target(
    name = "file_association_recovery_source_records",
    command = here::here(
      purrr::chuck(config_association_recovery, "source_records_file")
    ),
    format = "file"
  ),
  # The pinned production records read into memory, so that the design
  #   reruns when the pinned file changes.
  targets::tar_target(
    name = "data_association_recovery_source_records",
    command = qs2::qs_read(file = file_association_recovery_source_records)
  ),
  # One row per refit: every penalised model of the included stages, per
  #   variant the production seed and the seed replicates, plus the
  #   pass-through controls.
  targets::tar_target(
    name = "data_association_recovery_design",
    command = build_association_recovery_design(
      data_source_records = data_association_recovery_source_records,
      list_config = purrr::chuck(config_association_recovery, "design")
    )
  ),
  # One branch per refit, so that a failed fit does not stop the others,
  #   a run can resume and a later stage keeps the refits of the earlier
  #   ones. The fits run one after another on the GPU.
  targets::tar_target(
    name = "data_association_recovery_fit",
    command = fit_association_recovery_model(
      data_design_row = data_association_recovery_design,
      min_n_taxa = purrr::chuck(
        config_association_recovery_fitting,
        "min_n_taxa"
      ),
      max_linear_trend_slope = purrr::chuck(
        config_association_recovery_fitting,
        "convergence",
        "max_linear_trend_slope"
      ),
      max_median_diff = purrr::chuck(
        config_association_recovery_fitting,
        "convergence",
        "max_median_diff"
      )
    ),
    pattern = map(data_association_recovery_design)
  ),
  # The stored production model of every control, for the check that the
  #   recovery route reproduces it with the production regularisation.
  targets::tar_target(
    name = "data_association_recovery_production_records",
    command = load_association_production_records(
      data_design = dplyr::filter(
        data_association_recovery_design,
        .data[["regularization_variant"]] == "production"
      ),
      max_linear_trend_slope = purrr::chuck(
        config_association_recovery_fitting,
        "convergence",
        "max_linear_trend_slope"
      ),
      max_median_diff = purrr::chuck(
        config_association_recovery_fitting,
        "convergence",
        "max_median_diff"
      )
    )
  ),
  # Every record: control production models and refits.
  targets::tar_target(
    name = "data_association_recovery_records",
    command = dplyr::bind_rows(
      data_association_recovery_production_records,
      data_association_recovery_fit
    )
  ),
  # Every two records of the same model and variant; all have
  #   separation 0.
  targets::tar_target(
    name = "data_association_recovery_pair_table",
    command = build_association_pair_table(
      data_records = data_association_recovery_records,
      vec_group_columns = base::c("source_model_id", "regularization_variant"),
      separation_column = "separation_replicate",
      min_shared_taxa = purrr::chuck(
        config_association_recovery,
        "similarity",
        "min_shared_taxa"
      )
    )
  ),
  # The similarity modes of the analysis.
  targets::tar_target(
    name = "vec_association_recovery_similarity_methods",
    command = purrr::chuck(config_association_recovery, "similarity", "methods")
  ),
  # Pairwise similarity, one branch per mode, with the statistic of the
  #   temporal analysis. The ceiling does not use the permutation null, so
  #   its permutation count is kept small.
  targets::tar_target(
    name = "data_association_recovery_pairs",
    command = compute_association_pair_similarity(
      data_pairs = data_association_recovery_pair_table,
      data_records = data_association_recovery_records,
      method = vec_association_recovery_similarity_methods,
      min_shared_taxa = purrr::chuck(
        config_association_recovery,
        "similarity",
        "min_shared_taxa"
      ),
      n_permutations = purrr::chuck(
        config_association_recovery,
        "similarity",
        "n_permutations"
      ),
      seed = purrr::chuck(config_association_recovery, "similarity", "seed"),
      verbose = FALSE
    ),
    pattern = map(vec_association_recovery_similarity_methods)
  ),
  # The ceiling of each model and variant and its decision band.
  targets::tar_target(
    name = "data_association_recovery_ceiling_summary",
    command = summarise_association_ceiling(
      data_pair_similarity = data_association_recovery_pairs,
      data_records = data_association_recovery_records,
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
        config_association_recovery,
        "decision_rule",
        "threshold_sound"
      ),
      threshold_noise = purrr::chuck(
        config_association_recovery,
        "decision_rule",
        "threshold_noise"
      )
    )
  ),
  # The pooled ceiling per stage, continent and variant.
  targets::tar_target(
    name = "data_association_recovery_ceiling_summary_pooled",
    command = summarise_association_ceiling(
      data_pair_similarity = data_association_recovery_pairs,
      data_records = data_association_recovery_records,
      vec_group_columns = base::c(
        "stage",
        "continent_id",
        "regularization_variant"
      ),
      threshold_sound = purrr::chuck(
        config_association_recovery,
        "decision_rule",
        "threshold_sound"
      ),
      threshold_noise = purrr::chuck(
        config_association_recovery,
        "decision_rule",
        "threshold_noise"
      )
    )
  ),
  # Whether each matrix holds any association at all.
  targets::tar_target(
    name = "data_association_recovery_matrix_strength",
    command = summarise_association_matrix_strength(
      data_records = data_association_recovery_records,
      threshold_abs_correlation = purrr::chuck(
        config_association_recovery,
        "decision_rule",
        "threshold_abs_correlation"
      )
    )
  )
)
