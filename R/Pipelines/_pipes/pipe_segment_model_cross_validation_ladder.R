#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   {targets} pipe: Ladder search of the model penalties
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Chooses the penalties of one unit from its own cross-validation, in
#   rounds that follow from each other inside the pipeline:
#   1. the same strength on associations, climate and space;
#   2. the best of round 1 and its neighbours, one part changed by a step;
#   3. the finalists of round 2;
#   4. the selected setting on the divisions where it is still missing.
# Use it together with pipe_segment_model_cross_validation and
#   pipe_segment_model_cross_validation_execution, after removing from them
#   the targets that are defined here or belong to the staged search (see
#   list_targets_replaced_by_ladder_search below).
# Every round has a placeholder branch when it lists no fit, because an
#   empty dynamic branch would stop the build for all slices.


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
# 1. Targets replaced in the shared segments -----
#----------------------------------------------------------#

list_targets_replaced_by_ladder_search <-
  base::list(
    cross_validation = base::c(
      "list_cross_validation_fold_search",
      "data_sjsdm_regularization_candidates"
    ),
    cross_validation_execution = base::c(
      "data_sjsdm_tuning_schedule",
      "data_sjsdm_all_tuning_work_items",
      "list_sjsdm_available_tier_decisions",
      "data_sjsdm_tuning_work_items",
      "data_sjsdm_tuning_branch_work_items",
      "list_sjsdm_tuning_work_item_result",
      "list_sjsdm_tuning_execution",
      "data_sjsdm_tuning_execution_provenance",
      "data_sjsdm_unit_regularization_selection"
    )
  )


#----------------------------------------------------------#
# 2. Pipe definition -----
#----------------------------------------------------------#


pipe_segment_model_cross_validation_ladder <-
  base::list(
    targets::tar_target(
      description = "Search feasible grouped folds before leave-one-out",
      name = "list_cross_validation_fold_search",
      command = resolve_cross_validation_fold_search(
        data_locations = data_cross_validation_locations,
        data_assignments = data_cross_validation_assignments_initial,
        data_partition_diagnostics =
          data_cross_validation_partition_diagnostics_initial,
        data_community_matrix = data_community_prepared,
        config_data_processing = config_data_processing,
        # The function would print the fits of a full grid, which the
        #   ladder search does not use.
        config_cross_validation = purrr::chuck(
          config_model_fitting, "cross_validation"
        ) |>
          purrr::list_modify(regularization = purrr::zap()),
        grouped_fold_ladder = vec_cross_validation_grouped_fold_ladder
      )
    ),
    targets::tar_target(
      description = "Rules of the ladder search",
      name = "config_sjsdm_ladder_search",
      command = purrr::chuck(
        config_model_fitting,
        "cross_validation",
        "ladder_search"
      )
    ),
    targets::tar_target(
      description = "Every penalty setting the ladder search can reach",
      name = "data_sjsdm_regularization_candidates",
      command = build_sjsdm_ladder_candidates(
        lambda_values = purrr::chuck(
          config_model_fitting,
          "cross_validation",
          "regularization",
          "lambda_cov"
        ),
        common_lambda_max = purrr::chuck(
          config_sjsdm_ladder_search,
          "common_lambda_max"
        ),
        alpha_cov = purrr::chuck(
          config_model_fitting,
          "cross_validation",
          "regularization",
          "alpha_cov"
        ),
        alpha_coef = purrr::chuck(
          config_model_fitting,
          "cross_validation",
          "regularization",
          "alpha_coef"
        ),
        alpha_spatial = purrr::chuck(
          config_model_fitting,
          "cross_validation",
          "regularization",
          "alpha_spatial"
        )
      )
    ),
    targets::tar_target(
      description = "Folds of the search; none when data are too few",
      name = "data_sjsdm_ladder_assignments",
      command = select_sjsdm_ladder_assignments(
        data_assignments = data_cross_validation_assignments,
        data_feasibility = data_cross_validation_feasibility
      )
    ),
    # Round 1: common strengths
    targets::tar_target(
      description = "Fits of ladder round 1",
      name = "data_sjsdm_ladder_work_items_round_1",
      command = build_sjsdm_ladder_work_items(
        data_assignments = data_sjsdm_ladder_assignments,
        data_candidates = data_sjsdm_regularization_candidates,
        data_tuning_summary = NULL,
        round_id = 1L,
        common_lambda_max = purrr::chuck(
          config_sjsdm_ladder_search,
          "common_lambda_max"
        ),
        n_finalists = purrr::chuck(
          config_sjsdm_ladder_search,
          "n_finalists"
        ),
        seed = purrr::chuck(
          config_model_fitting,
          "cross_validation",
          "fit_seed"
        )
      )
    ),
    targets::tar_target(
      description = "Guarantee a branch for ladder round 1",
      name = "data_sjsdm_ladder_branch_work_items_round_1",
      command = build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = data_sjsdm_ladder_work_items_round_1
      ),
      iteration = "vector"
    ),
    targets::tar_target(
      description = "Run one fit of ladder round 1",
      name = "list_sjsdm_ladder_result_round_1",
      command = run_sjsdm_tuning_work_item(
        data_work_item = data_sjsdm_ladder_branch_work_items_round_1,
        list_prepared_folds = list_sjsdm_prepared_tuning_folds,
        fit_function = function(data_train_input, candidate, seed) {
          fit_sjsdm_cross_validation_candidate(
            data_train_input = data_train_input,
            candidate = candidate,
            sel_abiotic_formula = formula_jsdm_environment,
            config_sjsdm_cv_fitting = config_sjsdm_cv_fitting,
            seed = seed,
            repeat_id = purrr::chuck(
              data_sjsdm_ladder_branch_work_items_round_1,
              "repeat_id",
              1L
            ),
            fold_id = purrr::chuck(
              data_sjsdm_ladder_branch_work_items_round_1,
              "fold_id",
              1L
            ),
            device = purrr::chuck(
              config_sjsdm_cv_fitting,
              "cross_validation",
              "fit_device"
            )
          )
        },
        predict_function = predict_sjsdm_probability_matrix,
        score_function = score_sjsdm_joint_tuning_predictions,
        epsilon = 1e-6
      ),
      pattern = map(data_sjsdm_ladder_branch_work_items_round_1),
      iteration = "list"
    ),
    targets::tar_target(
      description = "Losses after ladder round 1",
      name = "data_sjsdm_ladder_summary_round_1",
      command = aggregate_sjsdm_ladder_results(
        list_round_results = base::list(
          list_sjsdm_ladder_result_round_1
        )
      ) |>
        purrr::chuck("data_tuning") |>
        summarise_sjsdm_tuning_candidates()
    ),
    # Round 2: best common strength and its neighbours
    targets::tar_target(
      description = "Fits of ladder round 2",
      name = "data_sjsdm_ladder_work_items_round_2",
      command = build_sjsdm_ladder_work_items(
        data_assignments = data_sjsdm_ladder_assignments,
        data_candidates = data_sjsdm_regularization_candidates,
        data_tuning_summary = data_sjsdm_ladder_summary_round_1,
        round_id = 2L,
        common_lambda_max = purrr::chuck(
          config_sjsdm_ladder_search,
          "common_lambda_max"
        ),
        n_finalists = purrr::chuck(
          config_sjsdm_ladder_search,
          "n_finalists"
        ),
        seed = purrr::chuck(
          config_model_fitting,
          "cross_validation",
          "fit_seed"
        )
      )
    ),
    targets::tar_target(
      description = "Guarantee a branch for ladder round 2",
      name = "data_sjsdm_ladder_branch_work_items_round_2",
      command = build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = data_sjsdm_ladder_work_items_round_2
      ),
      iteration = "vector"
    ),
    targets::tar_target(
      description = "Run one fit of ladder round 2",
      name = "list_sjsdm_ladder_result_round_2",
      command = run_sjsdm_tuning_work_item(
        data_work_item = data_sjsdm_ladder_branch_work_items_round_2,
        list_prepared_folds = list_sjsdm_prepared_tuning_folds,
        fit_function = function(data_train_input, candidate, seed) {
          fit_sjsdm_cross_validation_candidate(
            data_train_input = data_train_input,
            candidate = candidate,
            sel_abiotic_formula = formula_jsdm_environment,
            config_sjsdm_cv_fitting = config_sjsdm_cv_fitting,
            seed = seed,
            repeat_id = purrr::chuck(
              data_sjsdm_ladder_branch_work_items_round_2,
              "repeat_id",
              1L
            ),
            fold_id = purrr::chuck(
              data_sjsdm_ladder_branch_work_items_round_2,
              "fold_id",
              1L
            ),
            device = purrr::chuck(
              config_sjsdm_cv_fitting,
              "cross_validation",
              "fit_device"
            )
          )
        },
        predict_function = predict_sjsdm_probability_matrix,
        score_function = score_sjsdm_joint_tuning_predictions,
        epsilon = 1e-6
      ),
      pattern = map(data_sjsdm_ladder_branch_work_items_round_2),
      iteration = "list"
    ),
    targets::tar_target(
      description = "Losses after ladder round 2",
      name = "data_sjsdm_ladder_summary_round_2",
      command = aggregate_sjsdm_ladder_results(
        list_round_results = base::list(
          list_sjsdm_ladder_result_round_1,
          list_sjsdm_ladder_result_round_2
        )
      ) |>
        purrr::chuck("data_tuning") |>
        summarise_sjsdm_tuning_candidates()
    ),
    # Round 3: finalists
    targets::tar_target(
      description = "Fits of ladder round 3",
      name = "data_sjsdm_ladder_work_items_round_3",
      command = build_sjsdm_ladder_work_items(
        data_assignments = data_sjsdm_ladder_assignments,
        data_candidates = data_sjsdm_regularization_candidates,
        data_tuning_summary = data_sjsdm_ladder_summary_round_2,
        round_id = 3L,
        common_lambda_max = purrr::chuck(
          config_sjsdm_ladder_search,
          "common_lambda_max"
        ),
        n_finalists = purrr::chuck(
          config_sjsdm_ladder_search,
          "n_finalists"
        ),
        seed = purrr::chuck(
          config_model_fitting,
          "cross_validation",
          "fit_seed"
        )
      )
    ),
    targets::tar_target(
      description = "Guarantee a branch for ladder round 3",
      name = "data_sjsdm_ladder_branch_work_items_round_3",
      command = build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = data_sjsdm_ladder_work_items_round_3
      ),
      iteration = "vector"
    ),
    targets::tar_target(
      description = "Run one fit of ladder round 3",
      name = "list_sjsdm_ladder_result_round_3",
      command = run_sjsdm_tuning_work_item(
        data_work_item = data_sjsdm_ladder_branch_work_items_round_3,
        list_prepared_folds = list_sjsdm_prepared_tuning_folds,
        fit_function = function(data_train_input, candidate, seed) {
          fit_sjsdm_cross_validation_candidate(
            data_train_input = data_train_input,
            candidate = candidate,
            sel_abiotic_formula = formula_jsdm_environment,
            config_sjsdm_cv_fitting = config_sjsdm_cv_fitting,
            seed = seed,
            repeat_id = purrr::chuck(
              data_sjsdm_ladder_branch_work_items_round_3,
              "repeat_id",
              1L
            ),
            fold_id = purrr::chuck(
              data_sjsdm_ladder_branch_work_items_round_3,
              "fold_id",
              1L
            ),
            device = purrr::chuck(
              config_sjsdm_cv_fitting,
              "cross_validation",
              "fit_device"
            )
          )
        },
        predict_function = predict_sjsdm_probability_matrix,
        score_function = score_sjsdm_joint_tuning_predictions,
        epsilon = 1e-6
      ),
      pattern = map(data_sjsdm_ladder_branch_work_items_round_3),
      iteration = "list"
    ),
    targets::tar_target(
      description = "Losses after ladder round 3",
      name = "data_sjsdm_ladder_summary_round_3",
      command = aggregate_sjsdm_ladder_results(
        list_round_results = base::list(
          list_sjsdm_ladder_result_round_1,
          list_sjsdm_ladder_result_round_2,
          list_sjsdm_ladder_result_round_3
        )
      ) |>
        purrr::chuck("data_tuning") |>
        summarise_sjsdm_tuning_candidates()
    ),
    # Round 4: selected setting on the missing divisions
    targets::tar_target(
      description = "Fits of ladder round 4",
      name = "data_sjsdm_ladder_work_items_round_4",
      command = build_sjsdm_ladder_work_items(
        data_assignments = data_sjsdm_ladder_assignments,
        data_candidates = data_sjsdm_regularization_candidates,
        data_tuning_summary = data_sjsdm_ladder_summary_round_3,
        round_id = 4L,
        common_lambda_max = purrr::chuck(
          config_sjsdm_ladder_search,
          "common_lambda_max"
        ),
        n_finalists = purrr::chuck(
          config_sjsdm_ladder_search,
          "n_finalists"
        ),
        seed = purrr::chuck(
          config_model_fitting,
          "cross_validation",
          "fit_seed"
        )
      )
    ),
    targets::tar_target(
      description = "Guarantee a branch for ladder round 4",
      name = "data_sjsdm_ladder_branch_work_items_round_4",
      command = build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = data_sjsdm_ladder_work_items_round_4
      ),
      iteration = "vector"
    ),
    targets::tar_target(
      description = "Run one fit of ladder round 4",
      name = "list_sjsdm_ladder_result_round_4",
      command = run_sjsdm_tuning_work_item(
        data_work_item = data_sjsdm_ladder_branch_work_items_round_4,
        list_prepared_folds = list_sjsdm_prepared_tuning_folds,
        fit_function = function(data_train_input, candidate, seed) {
          fit_sjsdm_cross_validation_candidate(
            data_train_input = data_train_input,
            candidate = candidate,
            sel_abiotic_formula = formula_jsdm_environment,
            config_sjsdm_cv_fitting = config_sjsdm_cv_fitting,
            seed = seed,
            repeat_id = purrr::chuck(
              data_sjsdm_ladder_branch_work_items_round_4,
              "repeat_id",
              1L
            ),
            fold_id = purrr::chuck(
              data_sjsdm_ladder_branch_work_items_round_4,
              "fold_id",
              1L
            ),
            device = purrr::chuck(
              config_sjsdm_cv_fitting,
              "cross_validation",
              "fit_device"
            )
          )
        },
        predict_function = predict_sjsdm_probability_matrix,
        score_function = score_sjsdm_joint_tuning_predictions,
        epsilon = 1e-6
      ),
      pattern = map(data_sjsdm_ladder_branch_work_items_round_4),
      iteration = "list"
    ),
    # Results of all rounds, under the names the later steps read
    targets::tar_target(
      description = "Fits of all ladder rounds",
      name = "data_sjsdm_tuning_work_items",
      command = dplyr::bind_rows(
        data_sjsdm_ladder_work_items_round_1,
        data_sjsdm_ladder_work_items_round_2,
        data_sjsdm_ladder_work_items_round_3,
        data_sjsdm_ladder_work_items_round_4
      )
    ),
    targets::tar_target(
      description = "Record the rounds the unit ran",
      name = "data_sjsdm_tuning_schedule",
      command = build_sjsdm_ladder_schedule(
        list_work_items = base::list(
          data_sjsdm_ladder_work_items_round_1,
          data_sjsdm_ladder_work_items_round_2,
          data_sjsdm_ladder_work_items_round_3,
          data_sjsdm_ladder_work_items_round_4
        ),
        n_finalists = purrr::chuck(
          config_sjsdm_ladder_search,
          "n_finalists"
        )
      )
    ),
    targets::tar_target(
      description = "Combine the metrics and predictions of all rounds",
      name = "list_sjsdm_tuning_execution",
      command = aggregate_sjsdm_ladder_results(
        list_round_results = base::list(
          list_sjsdm_ladder_result_round_1,
          list_sjsdm_ladder_result_round_2,
          list_sjsdm_ladder_result_round_3,
          list_sjsdm_ladder_result_round_4
        )
      )
    ),
    targets::tar_target(
      description = "Record the number of fits of the ladder search",
      name = "data_sjsdm_tuning_execution_provenance",
      command = summarise_sjsdm_ladder_execution(
        data_tuning = data_sjsdm_candidate_fold_metrics,
        data_schedule = data_sjsdm_tuning_schedule,
        data_work_items = data_sjsdm_tuning_work_items,
        n_candidates = base::nrow(data_sjsdm_regularization_candidates)
      )
    ),
    targets::tar_target(
      description = "Select the penalties from the unit's own losses",
      name = "data_sjsdm_unit_regularization_selection",
      command = if (
        data_cross_validation_feasibility[["cv_strategy"]][[1L]] ==
          "none"
      ) {
        build_sjsdm_empty_unit_regularization_selection()
      } else {
        select_sjsdm_ladder_regularization(
          data_candidates = data_sjsdm_regularization_candidates,
          data_tuning_summary = data_sjsdm_candidate_repeat_summary,
          vec_repeat_ids = base::unique(
            data_cross_validation_assignments[["repeat_id"]]
          ),
          common_lambda_max = purrr::chuck(
            config_sjsdm_ladder_search,
            "common_lambda_max"
          ),
          n_finalists = purrr::chuck(
            config_sjsdm_ladder_search,
            "n_finalists"
          )
        )
      }
    )
  )
