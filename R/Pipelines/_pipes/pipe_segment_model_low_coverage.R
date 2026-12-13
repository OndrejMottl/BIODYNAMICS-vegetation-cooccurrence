#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#          {targets} pipe: Low-coverage slice models
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Defines per-slice targets that fit one model for a time slice that the
#   main route leaves without a model: the full model is infeasible under
#   the main taxon rule, or the slice needs tier-pooled regularisation that
#   its own tier does not provide. A taxon counts as informative here when
#   it is present in temporal_slices.coverage.low_coverage_min_taxon_samples
#   samples at min_n_cores or more sites. The regularisation is the tier's
#   pooled CV choice, or the donor tier's when the slice's own tier has none.
#   Slices served by the main route get NULL models from this segment.
# Every target returns NULL when the slice data stop upstream (for example
#   too few samples), so this segment adds no errors of its own.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(
  "here",
  quietly = TRUE,
  warn.conflicts = FALSE,
  verbose = FALSE
)

base::suppressMessages(
  base::suppressWarnings(
    base::source(
      here::here("R/___setup_project___.R")
    )
  )
)


#----------------------------------------------------------#
# 1. Pipe definition -----
#----------------------------------------------------------#

pipe_segment_model_low_coverage <-
  base::list(
    targets::tar_target(
      description = stringr::str_c(
        "Diagnose the full-model partition under the low-coverage ",
        "taxon rule"
      ),
      name = "data_low_coverage_partition_diagnostics",
      command = if (
        !base::is.data.frame(data_cross_validation_locations) ||
          !base::is.matrix(data_community_prepared)
      ) {
        NULL
      } else {
        diagnose_cross_validation_partitions(
          data_locations = data_cross_validation_locations,
          data_assignments = tibble::tibble(
            repeat_id = base::integer(),
            fold_id = base::integer(),
            location_id =
              data_cross_validation_locations[["location_id"]][0L]
          ),
          data_community_matrix = data_community_prepared,
          cv_strategy = "none",
          min_taxon_locations = purrr::chuck(
            config_data_processing,
            "min_n_cores"
          ),
          min_taxon_samples = purrr::chuck(
            config_temporal_slice_coverage,
            "low_coverage_min_taxon_samples"
          ),
          include_full_model = TRUE
        )
      }
    ),
    targets::tar_target(
      description = stringr::str_c(
        "Classify full-model feasibility under the low-coverage taxon rule"
      ),
      name = "data_low_coverage_feasibility",
      command = if (
        !base::is.data.frame(data_low_coverage_partition_diagnostics)
      ) {
        NULL
      } else {
        resolve_cross_validation_strategy(
          data_partition_diagnostics =
            data_low_coverage_partition_diagnostics,
          min_train_locations = purrr::chuck(
            config_data_processing,
            "min_n_cores"
          ),
          min_train_samples = purrr::chuck(
            config_data_processing,
            "min_n_samples"
          ),
          min_train_taxa = purrr::chuck(
            config_data_processing,
            "min_n_taxa"
          ),
          min_mem_locations = purrr::chuck(
            config_model_fitting,
            "cross_validation",
            "min_mem_locations"
          )
        )
      }
    ),
    targets::tar_target(
      description = "Read the slice tier's pooled regularization",
      name = "data_low_coverage_tier_regularization_artifact",
      command = load_sjsdm_tier_tuning_artifact(
        store_path = here::here(
          load_active_config_value("target_store"),
          "pipeline_sjsdm_tier_tuning"
        ),
        data_model_context = data_sjsdm_model_context
      ),
      cue = targets::tar_cue(mode = "always")
    ),
    targets::tar_target(
      description = "Read the donor tier's pooled regularization",
      name = "data_low_coverage_donor_tier_regularization_artifact",
      command = load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = config_temporal_slice_coverage[[
          "low_coverage_regularization_donor_profile"
        ]],
        data_model_context = data_sjsdm_model_context
      ),
      cue = targets::tar_cue(mode = "always")
    ),
    targets::tar_target(
      description = "Resolve the regularization of the low-coverage model",
      name = "data_low_coverage_regularization_selection",
      command = if (
        !base::is.data.frame(data_cross_validation_feasibility) ||
          !base::is.data.frame(data_low_coverage_feasibility)
      ) {
        NULL
      } else {
        resolve_sjsdm_low_coverage_regularization(
          data_feasibility = data_cross_validation_feasibility,
          data_feasibility_low_coverage = data_low_coverage_feasibility,
          data_model_context = data_sjsdm_model_context,
          data_tier_artifact =
            data_low_coverage_tier_regularization_artifact,
          data_donor_tier_artifact =
            data_low_coverage_donor_tier_regularization_artifact
        )
      }
    ),
    targets::tar_target(
      description = "make the low-coverage JSDM model",
      name = "mod_low_coverage_jsdm",
      command = {
        base::invisible(config_sjsdm_cv_fitting)
        if (
          !base::is.data.frame(data_low_coverage_regularization_selection) ||
            data_low_coverage_regularization_selection[[
              "selection_status"
            ]][[1L]] != "selected"
        ) {
          NULL
        } else {
          fit_jsdm_model(
            data_to_fit = data_model_input,
            abiotic_method = "linear",
            sel_abiotic_formula = formula_jsdm_environment,
            spatial_method = if (
              base::isTRUE(config_model_fitting[["use_spatial"]])
            ) {
              "linear"
            } else {
              "none"
            },
            sel_spatial_formula = ~ 0 + .,
            error_family = config_model_fitting[["error_family"]],
            device = "gpu",
            parallel = config_model_fitting[["n_cores"]],
            sampling = config_model_fitting[["n_sampling"]],
            iter = config_model_fitting[["n_iter"]],
            step_size = config_model_fitting[["n_step_size"]],
            n_early_stopping =
              config_model_fitting[["n_early_stopping"]],
            seed = 900723,
            verbose = TRUE,
            compute_se = FALSE,
            alpha_cov = data_low_coverage_regularization_selection[[
              "alpha_cov"
            ]][[1L]],
            alpha_coef = data_low_coverage_regularization_selection[[
              "alpha_coef"
            ]][[1L]],
            alpha_spatial =
              data_low_coverage_regularization_selection[[
                "alpha_spatial"
              ]][[1L]],
            lambda_cov =
              data_low_coverage_regularization_selection[[
                "lambda_cov"
              ]][[1L]],
            lambda_coef =
              data_low_coverage_regularization_selection[[
                "lambda_coef"
              ]][[1L]],
            lambda_spatial =
              data_low_coverage_regularization_selection[[
                "lambda_spatial"
              ]][[1L]]
          )
        }
      }
    ),
    targets::tar_target(
      description = stringr::str_c(
        "compute standard errors for the low-coverage JSDM model post-hoc"
      ),
      name = "mod_low_coverage_jsdm_selected",
      command = if (
        base::is.null(mod_low_coverage_jsdm)
      ) {
        NULL
      } else {
        compute_jsdm_se(
          mod_jsdm = mod_low_coverage_jsdm,
          parallel = config_model_fitting[["n_cores"]],
          verbose = TRUE
        )
      }
    ),
    targets::tar_target(
      description = "evaluate the low-coverage JSDM model",
      name = "list_low_coverage_jsdm_evaluation_fitted",
      command = if (
        base::is.null(mod_low_coverage_jsdm_selected)
      ) {
        NULL
      } else {
        evaluate_jsdm(
          mod_jsdm = mod_low_coverage_jsdm_selected
        )
      }
    ),
    targets::tar_target(
      description = "Get the low-coverage model anova",
      name = "list_low_coverage_jsdm_variance_partition",
      command = if (
        base::is.null(mod_low_coverage_jsdm_selected)
      ) {
        NULL
      } else {
        compute_jsdm_variance_partition(
          mod = mod_low_coverage_jsdm_selected,
          n_samples = config_model_fitting[["n_samples_anova"]],
          verbose = TRUE
        )
      }
    ),
    targets::tar_target(
      description = "Summarise low-coverage regularization provenance",
      name = "data_low_coverage_model_provenance",
      command = if (
        !base::is.data.frame(data_low_coverage_regularization_selection) ||
          data_low_coverage_regularization_selection[[
            "selection_status"
          ]][[1L]] != "selected"
      ) {
        NULL
      } else {
        summarise_sjsdm_model_provenance(
          data_feasibility = data_low_coverage_feasibility,
          data_regularization = data_low_coverage_regularization_selection,
          data_fold_diagnostics = tibble::tibble(),
          fit_device = purrr::chuck(
            config_model_fitting,
            "cross_validation",
            "fit_device"
          ),
          config_sjsdm_cv_fitting = config_sjsdm_cv_fitting,
          config_model_fitting = config_model_fitting
        )
      }
    ),
    targets::tar_target(
      description = "Describe the data coverage and model route of the slice",
      name = "data_temporal_slice_coverage",
      command = if (
        !base::is.data.frame(data_low_coverage_regularization_selection)
      ) {
        NULL
      } else {
        summarise_temporal_slice_coverage(
          slice_id = age_name,
          age = age,
          data_feasibility = data_cross_validation_feasibility,
          data_feasibility_low_coverage = data_low_coverage_feasibility,
          data_regularization_low_coverage =
            data_low_coverage_regularization_selection,
          data_community_matrix = data_community_prepared
        )
      }
    )
  )
