#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#        Reproducibility ceiling of association matrices
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Refits production fossil-pollen sjSDM models with new seeds and on taxon
#   subsets, with identical data, regularisation and fitting
#   budget, and measures how similar the residual association matrices of
#   fits of the same data are. The production stores are only read; every
#   refit is stored here.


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
    name = "config_association_ceiling",
    command = load_active_config_value("association_ceiling"),
    cue = targets::tar_cue(mode = "always")
  ),
  # One row per refit: production seed, seed replicates, taxon subsets.
  targets::tar_target(
    name = "data_association_replicate_design",
    command = build_association_replicate_design(
      list_config = config_association_ceiling
    )
  ),
  # One branch per refit, so that a failed fit does not stop the others
  #   and a run can resume. The fits run one after another on the GPU.
  targets::tar_target(
    name = "data_association_replicate_fit",
    command = fit_association_replicate_model(
      data_design_row = data_association_replicate_design,
      min_n_taxa = config_association_ceiling[["min_n_taxa"]],
      max_linear_trend_slope = config_association_ceiling[["convergence"]][[
        "max_linear_trend_slope"
      ]],
      max_median_diff = config_association_ceiling[["convergence"]][[
        "max_median_diff"
      ]]
    ),
    pattern = map(data_association_replicate_design)
  ),
  # The stored production model of every replicated model, for the
  #   production-seed check and the replicate-to-production similarity.
  targets::tar_target(
    name = "data_association_production_records",
    command = load_association_production_records(
      data_design = data_association_replicate_design,
      max_linear_trend_slope = config_association_ceiling[["convergence"]][[
        "max_linear_trend_slope"
      ]],
      max_median_diff = config_association_ceiling[["convergence"]][[
        "max_median_diff"
      ]]
    )
  ),
  # Every record: production models and refits.
  targets::tar_target(
    name = "data_association_replicate_records",
    command = dplyr::bind_rows(
      data_association_production_records,
      data_association_replicate_fit
    )
  ),
  # The records fitted on all taxa, compared pairwise within each model.
  targets::tar_target(
    name = "data_association_replicate_records_full",
    command = dplyr::filter(
      data_association_replicate_records,
      .data[["replicate_type"]] != "taxon_subset"
    )
  ),
  # Converged records only, for the taxon-subset comparisons.
  targets::tar_target(
    name = "data_association_replicate_records_converged",
    command = dplyr::filter(
      data_association_replicate_records,
      .data[["flag_converged"]]
    )
  ),
  # Every two full-taxa records of the same model; all have separation 0.
  targets::tar_target(
    name = "data_association_replicate_pair_table",
    command = build_association_pair_table(
      data_records = data_association_replicate_records_full,
      vec_group_columns = "source_model_id",
      separation_column = "separation_replicate",
      min_shared_taxa = config_association_ceiling[["similarity"]][[
        "min_shared_taxa"
      ]]
    )
  ),
  # The similarity modes of the analysis.
  targets::tar_target(
    name = "vec_association_similarity_methods",
    command = config_association_ceiling[["similarity"]][["methods"]]
  ),
  # Pairwise similarity of the full-taxa records, one branch per mode,
  #   with the same statistic and null as the temporal analysis.
  targets::tar_target(
    name = "data_association_replicate_pairs",
    command = compute_association_pair_similarity(
      data_pairs = data_association_replicate_pair_table,
      data_records = data_association_replicate_records_full,
      method = vec_association_similarity_methods,
      min_shared_taxa = config_association_ceiling[["similarity"]][[
        "min_shared_taxa"
      ]],
      n_permutations = config_association_ceiling[["similarity"]][[
        "n_permutations"
      ]],
      seed = config_association_ceiling[["similarity"]][["seed"]],
      verbose = FALSE
    ),
    pattern = map(vec_association_similarity_methods)
  ),
  # Taxon-subset refits against the seed replicates on the retained taxa,
  #   with the seed-replicate ceiling on the same taxa.
  targets::tar_target(
    name = "data_association_subset_similarity",
    command = compute_association_subset_similarity(
      data_records = data_association_replicate_records_converged,
      vec_methods = vec_association_similarity_methods,
      min_shared_taxa = config_association_ceiling[["similarity"]][[
        "min_shared_taxa"
      ]]
    )
  ),
  # The ceiling of each model and its decision band.
  targets::tar_target(
    name = "data_association_ceiling_summary",
    command = summarise_association_ceiling(
      data_pair_similarity = data_association_replicate_pairs,
      data_records = data_association_replicate_records,
      vec_group_columns = base::c(
        "source_model_id",
        "model_family",
        "continent_id",
        "tier",
        "age",
        "covariance_penalty"
      ),
      threshold_sound = config_association_ceiling[["decision_rule"]][[
        "threshold_sound"
      ]],
      threshold_noise = config_association_ceiling[["decision_rule"]][[
        "threshold_noise"
      ]]
    )
  ),
  # The pooled ceiling per model family, continent and penalty; the
  #   paper-level verdict is the unpenalised temporal row of each
  #   continent on the decision statistic.
  targets::tar_target(
    name = "data_association_ceiling_summary_pooled",
    command = summarise_association_ceiling(
      data_pair_similarity = data_association_replicate_pairs,
      data_records = data_association_replicate_records,
      vec_group_columns = base::c(
        "model_family",
        "continent_id",
        "covariance_penalty"
      ),
      threshold_sound = config_association_ceiling[["decision_rule"]][[
        "threshold_sound"
      ]],
      threshold_noise = config_association_ceiling[["decision_rule"]][[
        "threshold_noise"
      ]]
    )
  ),
  # The matrix-size rule per model and subset fraction.
  targets::tar_target(
    name = "data_association_matrix_size_summary",
    command = summarise_association_matrix_size_effect(
      data_subset_similarity = data_association_subset_similarity,
      tolerance = config_association_ceiling[["decision_rule"]][[
        "matrix_size_tolerance"
      ]]
    )
  )
)
