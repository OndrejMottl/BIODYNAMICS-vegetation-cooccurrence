#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#              Publish sjSDM CV fit budgets
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Publish accepted calibration budgets as one validated publication step to
#   spatial tuning tables and paleo temporal profiles.
# Workflow contract:
#   Requires accepted, timed calibration evidence for every representative
#   and a calibrated assignment for every production unit.
#   Mutates six model-tuning CSVs and the paleo temporal profile fragment;
#   it does not mutate target stores or final-model fitting budgets.
#   Regenerate and validate config.yml immediately after this script succeeds.
#   BIODYNAMICS_CALIBRATION_GROUP_IDS limits publication to the named
#   analysis x resolution groups: only their evidence is required, only the
#   cv_n_* columns of their tuning tables change, temporal.yml changes only
#   for paleo_temporal_genus, and rows of other groups in the shared CSVs
#   stay unchanged. Provenance is kept as one row per group.

#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)
source(here::here("R/___setup_project___.R"))

# A dry run applies to the inventory component only. With the flag set, a
#   full run would calibrate and publish against the unchanged inventory.
if (
  base::identical(
    base::tolower(base::Sys.getenv("BIODYNAMICS_CALIBRATION_DRY_RUN")),
    "true"
  )
) {
  cli::cli_abort(
    base::c(
      "BIODYNAMICS_CALIBRATION_DRY_RUN is set to true.",
      "i" = stringr::str_c(
        "A dry run applies to the inventory component only. Remove the ",
        "variable before a calibration or publication run."
      )
    )
  )
}

# Unset, every group is in scope, which is the unscoped behaviour.
vec_group_ids <-
  resolve_sjsdm_cv_calibration_group_ids()
flag_temporal_in_scope <-
  "paleo_temporal_genus" %in% vec_group_ids
cli::cli_inform(
  "Calibration groups in scope: {.val {vec_group_ids}}."
)

path_report <-
  here::here(
    "Documentation",
    "Reports",
    "Model_calibration",
    "sjsdm_cv_fit_budget"
  )
file_inventory <-
  fs::path(path_report, "calibration_unit_inventory.csv")
file_representatives <-
  fs::path(path_report, "calibration_representatives.csv")

assertthat::assert_that(
  base::file.exists(file_inventory),
  base::file.exists(file_representatives),
  msg = paste(
    "Calibration runner 03 cannot publish because runner 01 outputs are",
    "missing. Complete preparation-only production runs, then run",
    "01_build_sjsdm_cv_calibration_inventory.R before publication."
  )
)

#----------------------------------------------------------#
# 1. Load accepted calibration evidence -----
#----------------------------------------------------------#

data_units <-
  readr::read_csv(
    file = file_inventory,
    show_col_types = FALSE
  ) |>
  filter_sjsdm_cv_calibration_groups(vec_group_ids = vec_group_ids)
data_representatives <-
  readr::read_csv(
    file = file_representatives,
    show_col_types = FALSE
  ) |>
  filter_sjsdm_cv_calibration_groups(vec_group_ids = vec_group_ids)
assertthat::assert_that(
  base::all(
    base::c(
      "cv_strategy",
      "cv_feasibility_status",
      "effective_folds"
    ) %in% base::colnames(data_units)
  ),
  msg = "Rebuild the calibration inventory before publication."
)

#----------------------------------------------------------#
# 2. Assign budgets to all production units -----
#----------------------------------------------------------#

for (
  index_representative in base::seq_len(base::nrow(data_representatives))
) {
  data_representative <-
    data_representatives[index_representative, , drop = FALSE]
  profile_id <-
    if (
      data_representative[["is_temporal"]][[1L]]
    ) {
      stringr::str_c("project_paleo_temporal_",
        data_representative[["continent_id"]][[1L]])
    } else {
      stringr::str_c("project_",
        data_representative[["analysis_id"]][[1L]], "_",
        data_representative[["tier_id"]][[1L]])
    }
  pipeline_id <-
    if (
      data_representative[["is_temporal"]][[1L]]
    ) {
      "pipeline_paleo_temporal"
    } else {
      stringr::str_c("pipeline_",
        data_representative[["analysis_id"]][[1L]], "_resolution")
    }
  withr::with_envvar(
    new = base::c(R_CONFIG_ACTIVE = profile_id),
    code = validate_sjsdm_cv_preparation_freshness(
      pipeline_script = here::here("R", "Pipelines",
        stringr::str_c(pipeline_id, ".R")),
      store_path = data_representative[["store_path"]][[1L]],
      target_names = stringr::str_c("list_sjsdm_prepared_tuning_folds_",
        data_representative[["target_suffix"]][[1L]])
    )
  )
}

data_accepted <-
  data_representatives |>
  dplyr::rowwise() |>
  dplyr::mutate(
    profile_id = dplyr::if_else(
      .data[["is_temporal"]],
      stringr::str_c(
        "project_paleo_temporal_",
        .data[["continent_id"]]
      ),
      stringr::str_c(
        "project_",
        .data[["analysis_id"]],
        "_",
        .data[["tier_id"]]
      )
    ),
    file_result = fs::path(
      here::here("Data", "Temp", "Sjsdm_cv_calibration"),
      .data[["profile_id"]],
      .data[["scale_id"]],
      .data[["resolution_id"]],
      "calibration_result.qs"
    ),
    list_result = base::list(
      if (
        base::file.exists(.data[["file_result"]])
      ) {
        qs2::qs_read(file = .data[["file_result"]])
      } else {
        NULL
      }
    ),
    result_contract_version = purrr::pluck(
      .data[["list_result"]],
      "calibration_contract_version",
      .default = NA_character_
    ),
    list_input_check = base::list(
      base::tryCatch(
        validate_sjsdm_cv_calibration_evidence(
          list_result = .data[["list_result"]],
          list_prepared_folds = targets::tar_read_raw(
            name = stringr::str_c(
              "list_sjsdm_prepared_tuning_folds_", .data[["target_suffix"]]
            ),
            store = .data[["store_path"]]
          ),
          config_model_fitting = targets::tar_read_raw(
            name = if (
              .data[["is_temporal"]]
            ) {
              "config_model_fitting"
            } else {
              stringr::str_c(
                "config_model_fitting_", .data[["target_suffix"]]
              )
            },
            store = .data[["store_path"]]
          )
        ),
        error = function(error_condition) {
          base::list(
            status = "unreadable_inputs",
            error_message = base::conditionMessage(error_condition)
          )
        }
      )
    ),
    calibration_status = purrr::chuck(.data[["list_input_check"]], "status"),
    input_error = purrr::pluck(
      .data[["list_input_check"]], "error_message", .default = NA_character_
    ),
    list_budget = base::list(
      purrr::pluck(
        .data[["list_result"]],
        "data_accepted_budget",
        .default = NULL
      )
    ),
    list_runtime = base::list(
      {
        data_attempts <-
          purrr::pluck(
            .data[["list_result"]],
            "data_fit_attempts",
            .default = NULL
          )
        accepted_order <-
          purrr::pluck(
            .data[["list_budget"]],
            "budget_order",
            1L,
            .default = NA_integer_
          )
        data_accepted_attempts <-
          if (
            base::is.null(data_attempts) ||
              !base::is.finite(accepted_order)
          ) {
            tibble::tibble()
          } else {
            data_attempts |>
              dplyr::filter(
                .data[["budget_order"]] == accepted_order,
                .data[["fit_status"]] == "ok"
              )
          }
        tibble::tibble(
          measured_seconds_per_fit = if (
            base::nrow(data_accepted_attempts) == 0L
          ) {
            NA_real_
          } else {
            stats::median(data_accepted_attempts[["runtime_seconds"]])
          },
          measured_seconds_per_epoch = if (
            base::nrow(data_accepted_attempts) == 0L
          ) {
            NA_real_
          } else {
            stats::median(
              data_accepted_attempts[["runtime_seconds"]] /
                data_accepted_attempts[["epochs_run"]]
            )
          }
        )
      }
    )
  ) |>
  dplyr::ungroup()

if (
  base::any(data_accepted[["calibration_status"]] != "accepted")
) {
  # Blockers of groups out of scope stay recorded unchanged.
  save_sjsdm_cv_calibration_group_rows(
    data_rows = data_accepted |>
      dplyr::filter(.data[["calibration_status"]] != "accepted") |>
      dplyr::select(
        "analysis_id",
        "tier_id",
        "continent_id",
        "resolution_id",
        "scale_id",
        "selection_reason",
        "result_contract_version",
        "calibration_status",
        "input_error",
        "file_result"
      ),
    file = fs::path(path_report, "budget_publication_blockers.csv"),
    vec_group_ids = vec_group_ids
  )
  cli::cli_abort(
    base::c(
      "Calibration runner 03 cannot publish incomplete evidence.",
      "x" = "See budget_publication_blockers.csv for exact representatives.",
      "1" = paste(
        "Run R/02_Main_analyses/02_Model_calibration/",
        "01_run_model_calibration.R. It verifies or recalibrates each",
        "representative; content-matched legacy results need no GPU rerun."
      ),
      "2" = "Rerun this publication runner only after all blockers clear."
    )
  )
}

data_accepted_budgets <-
  data_accepted |>
  dplyr::select(
    "analysis_id",
    "tier_id",
    "continent_id",
    "resolution_id",
    "scale_id",
    "selection_reason",
    "list_budget",
    "list_runtime"
  ) |>
  tidyr::unnest(base::c("list_budget", "list_runtime"))
assertthat::assert_that(
  base::all(
    base::is.finite(
      data_accepted_budgets[["measured_seconds_per_fit"]]
    )
  ),
  base::all(
    base::is.finite(
      data_accepted_budgets[["measured_seconds_per_epoch"]]
    )
  ),
  msg = "Accepted calibrations require finite measured runtimes."
)

#----------------------------------------------------------#
# 3. Prepare spatial and temporal production updates -----
#----------------------------------------------------------#

data_assigned <-
  resolve_sjsdm_cv_calibration_budgets(
    data_units = data_units,
    data_accepted = data_accepted_budgets
  )

assertthat::assert_that(
  base::all(data_assigned[["cv_budget_status"]] == "calibrated"),
  msg = "Production budget assignment is incomplete."
)

# Without paleo_temporal_genus in scope, no temporal row is assigned, the
#   profile loop below does nothing, and temporal.yml is not rewritten.
data_temporal <-
  data_assigned |>
  dplyr::filter(.data[["analysis_id"]] == "paleo_temporal")
assertthat::assert_that(
  !flag_temporal_in_scope || base::nrow(data_temporal) == 3L,
  msg = "All three temporal budgets are required for publication."
)

file_temporal <-
  here::here("Configuration", "Profiles", "Main", "Paleo", "temporal.yml")
vec_temporal_lines <-
  base::readLines(file_temporal, warn = FALSE)

for (
  temporal_row in base::seq_len(base::nrow(data_temporal))
) {
  continent_id <-
    data_temporal[["continent_id"]][[temporal_row]]
  profile_line <-
    base::grep(
      stringr::str_c("^project_paleo_temporal_", continent_id, ":$"),
      vec_temporal_lines
    )
  next_profile <-
    base::grep(
      "^project_paleo_temporal_[a-z]+:$",
      vec_temporal_lines
    )
  next_profile <-
    next_profile[next_profile > profile_line]
  block_end <-
    if (
      base::length(next_profile) == 0L
    ) {
      base::length(vec_temporal_lines)
    } else {
      next_profile[[1L]] - 1L
    }
  block_rows <-
    base::seq.int(profile_line, block_end)

  for (
    field_id in base::c(
      "n_iter_initial",
      "n_iter_max",
      "n_sampling"
    )
  ) {
    field_line <-
      block_rows[
        base::grepl(
          stringr::str_c("^        ", field_id, ":"),
          vec_temporal_lines[block_rows]
        )
      ]
    assertthat::assert_that(
      base::length(field_line) == 1L,
      msg = stringr::str_glue(
        "Could not resolve {field_id} for temporal {continent_id}."
      )
    )
    value <-
      data_temporal[[stringr::str_c("cv_", field_id)]][[temporal_row]]
    vec_temporal_lines[[field_line]] <-
      stringr::str_glue("        {field_id}: {value}")
  }

  status_line <-
    block_rows[
      base::grepl(
        "^        calibration_status:",
        vec_temporal_lines[block_rows]
      )
    ]
  assertthat::assert_that(
    base::length(status_line) == 1L,
    msg = stringr::str_glue(
      "Could not resolve calibration_status for temporal {continent_id}."
    )
  )
  vec_temporal_lines[[status_line]] <-
    "        calibration_status: \"calibrated\""
}

#----------------------------------------------------------#
# 4. Publish budgets and provenance -----
#----------------------------------------------------------#

# Only the cv_n_* columns of in-scope tuning tables change. Every table is
#   checked before any is written, and the originals are backed up.
data_spatial_publication <-
  save_sjsdm_cv_spatial_fit_budgets(
    data_assigned = data_assigned,
    vec_group_ids = vec_group_ids,
    path_model_tuning = here::here("Data", "Input", "Model_tuning"),
    path_backup = here::here(
      "Data",
      "Temp",
      "Sjsdm_cv_fit_budget_publication",
      base::format(base::Sys.time(), "%Y%m%d_%H%M%S")
    )
  )

if (
  flag_temporal_in_scope
) {
  base::writeLines(
    text = vec_temporal_lines,
    con = file_temporal,
    useBytes = TRUE
  )
}
save_sjsdm_cv_calibration_group_rows(
  data_rows = data_assigned,
  file = fs::path(path_report, "assigned_production_budgets.csv"),
  vec_group_ids = vec_group_ids
)

vec_unit_keys <-
  base::c(
    "analysis_id",
    "tier_id",
    "continent_id",
    "resolution_id",
    "scale_id"
  )
data_cost <-
  data_assigned |>
  dplyr::left_join(
    data_units |>
      dplyr::select(
        dplyr::all_of(vec_unit_keys),
        "cv_strategy",
        "cv_feasibility_status",
        "effective_folds"
      ),
    by = vec_unit_keys
  ) |>
  dplyr::mutate(
    scheduled_candidate_fold_fits = dplyr::case_when(
      .data[["cv_strategy"]] == "none" |
        .data[["cv_feasibility_status"]] ==
          "full_model_infeasible" ~ 0L,
      base::is.finite(.data[["effective_folds"]]) ~
        base::as.integer(.data[["effective_folds"]] * 14L),
      .default = NA_integer_
    ),
    estimated_initial_gpu_hours =
      .data[["scheduled_candidate_fold_fits"]] *
        .data[["cv_measured_seconds_per_fit"]] / 3600,
    estimated_escalation_ceiling_gpu_hours =
      .data[["scheduled_candidate_fold_fits"]] *
        .data[["cv_measured_seconds_per_epoch"]] *
        .data[["cv_n_iter_max"]] / 3600,
    estimate_scope = "regularization_tuning_only"
  )
file_cost_by_unit <-
  fs::path(path_report, "estimated_production_tuning_cost_by_unit.csv")
save_sjsdm_cv_calibration_group_rows(
  data_rows = data_cost,
  file = file_cost_by_unit,
  vec_group_ids = vec_group_ids
)
# The tier summary spans resolutions, so it is rebuilt from every group's
#   unit rows, including the unchanged rows of groups out of scope.
data_cost_summary <-
  readr::read_csv(
    file = file_cost_by_unit,
    show_col_types = FALSE
  ) |>
  dplyr::group_by(.data[["analysis_id"]], .data[["tier_id"]]) |>
  dplyr::summarise(
    n_units = dplyr::n(),
    scheduled_candidate_fold_fits = base::sum(
      .data[["scheduled_candidate_fold_fits"]],
      na.rm = TRUE
    ),
    estimated_initial_gpu_hours = base::sum(
      .data[["estimated_initial_gpu_hours"]],
      na.rm = TRUE
    ),
    estimated_escalation_ceiling_gpu_hours = base::sum(
      .data[["estimated_escalation_ceiling_gpu_hours"]],
      na.rm = TRUE
    ),
    n_units_missing_estimate = base::sum(
      !base::is.finite(.data[["estimated_initial_gpu_hours"]])
    ),
    estimate_scope = "regularization_tuning_only",
    .groups = "drop"
  )
readr::write_csv(
  data_cost_summary,
  fs::path(path_report, "estimated_production_tuning_cost_summary.csv"),
  na = "NA"
)
# Provenance has one row per group, so a scoped publication records its own
#   groups and keeps the rows of the others. The single global row of an
#   earlier publication is first expanded to every group, with the unit and
#   representative counts unknown for each group.
file_provenance <-
  fs::path(path_report, "budget_publication_provenance.csv")
vec_all_group_ids <-
  resolve_sjsdm_cv_calibration_group_ids(group_ids_text = "")
if (
  base::file.exists(file_provenance)
) {
  data_provenance_existing <-
    readr::read_csv(
      file_provenance,
      col_types = readr::cols(.default = readr::col_character()),
      na = base::character()
    )
  if (
    !"group_id" %in% base::colnames(data_provenance_existing)
  ) {
    data_provenance_existing |>
      dplyr::select("commit", "published_at") |>
      tidyr::crossing(group_id = vec_all_group_ids) |>
      dplyr::mutate(
        analysis_id = stringr::str_extract(
          .data[["group_id"]],
          "^(paleo|modern)_(spatial|temporal)"
        ),
        resolution_id = stringr::str_remove(
          .data[["group_id"]],
          "^(paleo|modern)_(spatial|temporal)_"
        ),
        n_units = "NA",
        n_representatives = "NA"
      ) |>
      dplyr::arrange(base::match(.data[["group_id"]], vec_all_group_ids)) |>
      dplyr::select(
        "group_id", "analysis_id", "resolution_id", "commit",
        "published_at", "n_units", "n_representatives"
      ) |>
      readr::write_csv(
        file = file_provenance,
        na = "NA"
      )
  }
}
data_provenance <-
  tibble::tibble(group_id = vec_group_ids) |>
  dplyr::mutate(
    analysis_id = stringr::str_extract(
      .data[["group_id"]],
      "^(paleo|modern)_(spatial|temporal)"
    ),
    resolution_id = stringr::str_remove(
      .data[["group_id"]],
      "^(paleo|modern)_(spatial|temporal)_"
    ),
    commit = system2("git", base::c("rev-parse", "HEAD"), stdout = TRUE),
    published_at = base::Sys.time(),
    n_units = purrr::map_int(
      .data[["group_id"]],
      ~ base::sum(
        stringr::str_c(
          data_assigned[["analysis_id"]], "_", data_assigned[["resolution_id"]]
        ) == .x
      )
    ),
    n_representatives = purrr::map_int(
      .data[["group_id"]],
      ~ base::sum(
        stringr::str_c(
          data_accepted_budgets[["analysis_id"]], "_",
          data_accepted_budgets[["resolution_id"]]
        ) == .x
      )
    )
  )
save_sjsdm_cv_calibration_group_rows(
  data_rows = data_provenance,
  file = file_provenance,
  vec_group_ids = vec_group_ids
)

cli::cli_inform(
  base::c(
    "v" = "Accepted CV fit budgets published to production inputs.",
    "i" = "Regenerate and validate config.yml before production."
  )
)
