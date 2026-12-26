#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#              Compare paleo and modern patterns
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Compares matched paleo and modern spatial stores for genus,
#   family, and functional-type outputs. The functional-type
#   comparison uses modern `ft_modern` against paleo
#   `functional_type`; modern `ft_paleo` is not part of the
#   current modern spatial pipeline.
# A paleo unit whose half-lasso covariance penalty is replaced by a ridge
#   refit in the association records takes its variance partition from that
#   refit, without the performance measures of the half-lasso fit. The
#   summary is computed per paleo penalty form and leaves out the units
#   that keep the half-lasso fit (production_kept).
# Workflow contract:
#   Run after both paleo and modern synthesis inputs have been rebuilt from
#   accepted production stores, and after
#   05_build_association_matrix_records.R. Target stores are read-only here.
#   Comparisons use an inner join on tier, unit, resolution, and component;
#   unmatched units are excluded and must be reviewed in the coverage table.
#   Writes dated matched-unit, summary, and compatibility CSV outputs.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)

path_output_tables <-
  here::here("Outputs/Tables")

base::dir.create(
  path = path_output_tables,
  showWarnings = FALSE,
  recursive = TRUE
)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")


#----------------------------------------------------------#
# 1. Read model results -----
#----------------------------------------------------------#

data_modern_results <-
  build_spatial_model_store_index(
    data_source = "modern"
  ) |>
  load_spatial_model_results(
    resolution_ids = c("genus", "family", "ft_modern"),
    require_non_empty = TRUE
  )

data_association_matrix_records <-
  RUtilpol::get_latest_file(
    file_name = "data_association_matrix_records",
    dir = here::here("Outputs/Data")
  )

list_ridge_refits <-
  load_association_ridge_refits(
    store_path = resolve_pipeline_store_path(
      pipeline_script = here::here(
        "R/Pipelines/pipeline_paleo_penalised_ridge.R"
      ),
      target_store = load_config_value(
        config_id = "project_paleo_penalised_ridge",
        value = "target_store"
      )
    ),
    vec_regularization_variants = "ridge"
  )

data_paleo_results_production <-
  build_spatial_model_store_index(
    data_source = "paleo"
  ) |>
  load_spatial_model_results(
    resolution_ids = c("genus", "family", "functional_type"),
    require_non_empty = TRUE
  ) |>
  dplyr::mutate(
    record_id = stringr::str_c(
      "paleo_spatial",
      .data[["scale_id"]],
      .data[["resolution_id"]],
      sep = "__"
    )
  )

data_paleo_results <-
  build_association_ridge_variance_table(
    data_variance = data_paleo_results_production,
    data_penalty_form = data_association_matrix_records,
    data_ridge_refits = purrr::chuck(list_ridge_refits, "data_refits"),
    # Fitted and predictive performance describe the half-lasso fit.
    vec_columns_not_refitted = base::c(
      "fitted_auc_mean",
      "fitted_auc_median",
      "fitted_auc_n",
      "predictive_tjur_r2_mean",
      "predictive_auc_mean",
      "predictive_log_loss_mean"
    )
  )


#----------------------------------------------------------#
# 2. Standardise resolution labels -----
#----------------------------------------------------------#

data_modern_compare <-
  data_modern_results |>
  dplyr::mutate(
    comparison_id = dplyr::case_when(
      .data$resolution_id == "genus" ~ "genus",
      .data$resolution_id == "family" ~ "family",
      .data$resolution_id == "ft_modern" ~ "functional_type",
      .default = NA_character_
    ),
    comparison_resolution = dplyr::case_when(
      .data$comparison_id == "genus" ~ "Genus",
      .data$comparison_id == "family" ~ "Family",
      .data$comparison_id == "functional_type" ~ "Functional type",
      .default = NA_character_
    )
  ) |>
  dplyr::filter(
    !base::is.na(.data$comparison_id)
  ) |>
  dplyr::select(
    scale,
    scale_id,
    comparison_id,
    comparison_resolution,
    resolution_id_modern = resolution_id,
    component,
    R2_Nagelkerke_percentage_modern = R2_Nagelkerke_percentage,
    fitted_auc_mean_modern = fitted_auc_mean,
    predictive_auc_mean_modern = predictive_auc_mean
  )

data_paleo_compare <-
  data_paleo_results |>
  dplyr::mutate(
    comparison_id = dplyr::case_when(
      .data$resolution_id == "genus" ~ "genus",
      .data$resolution_id == "family" ~ "family",
      .data$resolution_id == "functional_type" ~ "functional_type",
      .default = NA_character_
    ),
    comparison_resolution = dplyr::case_when(
      .data$comparison_id == "genus" ~ "Genus",
      .data$comparison_id == "family" ~ "Family",
      .data$comparison_id == "functional_type" ~ "Functional type",
      .default = NA_character_
    )
  ) |>
  dplyr::filter(
    !base::is.na(.data$comparison_id)
  ) |>
  dplyr::select(
    scale,
    scale_id,
    comparison_id,
    comparison_resolution,
    resolution_id_paleo = resolution_id,
    penalty_form_paleo = penalty_form,
    component,
    R2_Nagelkerke_percentage_paleo = R2_Nagelkerke_percentage,
    fitted_auc_mean_paleo = fitted_auc_mean,
    predictive_auc_mean_paleo = predictive_auc_mean
  )


#----------------------------------------------------------#
# 3. Record matched-unit coverage -----
#----------------------------------------------------------#

data_paleo_coverage <-
  data_paleo_compare |>
  dplyr::distinct(
    .data$scale,
    .data$scale_id,
    .data$comparison_id,
    .data$comparison_resolution
  ) |>
  dplyr::mutate(paleo_available = TRUE)

data_modern_coverage <-
  data_modern_compare |>
  dplyr::distinct(
    .data$scale,
    .data$scale_id,
    .data$comparison_id,
    .data$comparison_resolution
  ) |>
  dplyr::mutate(modern_available = TRUE)

data_paleo_modern_coverage <-
  data_paleo_coverage |>
  dplyr::full_join(
    data_modern_coverage,
    by = dplyr::join_by(
      scale,
      scale_id,
      comparison_id,
      comparison_resolution
    )
  ) |>
  dplyr::mutate(
    paleo_available = tidyr::replace_na(.data$paleo_available, FALSE),
    modern_available = tidyr::replace_na(.data$modern_available, FALSE)
  ) |>
  dplyr::group_by(
    .data$scale,
    .data$comparison_id,
    .data$comparison_resolution
  ) |>
  dplyr::summarise(
    n_paleo_units = base::sum(.data$paleo_available),
    n_modern_units = base::sum(.data$modern_available),
    n_matched_units = base::sum(
      .data$paleo_available & .data$modern_available
    ),
    n_paleo_unmatched = base::sum(
      .data$paleo_available & !.data$modern_available
    ),
    n_modern_unmatched = base::sum(
      !.data$paleo_available & .data$modern_available
    ),
    .groups = "drop"
  ) |>
  dplyr::arrange(
    .data$scale,
    .data$comparison_id
  )


#----------------------------------------------------------#
# 4. Paleo vs modern comparison -----
#----------------------------------------------------------#

data_paleo_modern_unit <-
  data_paleo_compare |>
  dplyr::inner_join(
    y = data_modern_compare,
    by = dplyr::join_by(
      scale,
      scale_id,
      comparison_id,
      comparison_resolution,
      component
    ),
    multiple = "error"
  ) |>
  dplyr::mutate(
    R2_delta_modern_minus_paleo =
      .data$R2_Nagelkerke_percentage_modern -
        .data$R2_Nagelkerke_percentage_paleo,
    fitted_auc_delta_modern_minus_paleo =
      .data$fitted_auc_mean_modern -
        .data$fitted_auc_mean_paleo,
    predictive_auc_delta_modern_minus_paleo =
      .data$predictive_auc_mean_modern -
        .data$predictive_auc_mean_paleo
  ) |>
  dplyr::arrange(
    .data$scale,
    .data$scale_id,
    .data$comparison_id,
    .data$component
  )

if (
  base::nrow(data_paleo_modern_unit) == 0L
) {
  cli::cli_abort("No matched paleo-modern spatial results were found.")
}

data_paleo_modern_summary <-
  data_paleo_modern_unit |>
  dplyr::filter(!.data[["penalty_form_paleo"]] %in% "production_kept") |>
  dplyr::group_by(
    .data$scale,
    .data$comparison_id,
    .data$comparison_resolution,
    .data$penalty_form_paleo,
    .data$component
  ) |>
  dplyr::summarise(
    n_units = dplyr::n_distinct(.data$scale_id),
    R2_paleo_mean = base::mean(
      .data$R2_Nagelkerke_percentage_paleo,
      na.rm = TRUE
    ),
    R2_modern_mean = base::mean(
      .data$R2_Nagelkerke_percentage_modern,
      na.rm = TRUE
    ),
    R2_delta_modern_minus_paleo_mean = base::mean(
      .data$R2_delta_modern_minus_paleo,
      na.rm = TRUE
    ),
    R2_delta_modern_minus_paleo_median = stats::median(
      .data$R2_delta_modern_minus_paleo,
      na.rm = TRUE
    ),
    R2_delta_modern_minus_paleo_lwr_95 = stats::quantile(
      .data$R2_delta_modern_minus_paleo,
      probs = 0.025,
      na.rm = TRUE,
      names = FALSE
    ),
    R2_delta_modern_minus_paleo_upr_95 = stats::quantile(
      .data$R2_delta_modern_minus_paleo,
      probs = 0.975,
      na.rm = TRUE,
      names = FALSE
    ),
    fitted_auc_delta_modern_minus_paleo_mean = if (
      base::all(
        base::is.na(.data$fitted_auc_delta_modern_minus_paleo)
      )
    ) {
      NA_real_
    } else {
      base::mean(
        .data$fitted_auc_delta_modern_minus_paleo,
        na.rm = TRUE
      )
    },
    fitted_auc_delta_modern_minus_paleo_median = if (
      base::all(
        base::is.na(.data$fitted_auc_delta_modern_minus_paleo)
      )
    ) {
      NA_real_
    } else {
      stats::median(
        .data$fitted_auc_delta_modern_minus_paleo,
        na.rm = TRUE
      )
    },
    predictive_auc_delta_modern_minus_paleo_mean = if (
      base::all(
        base::is.na(.data$predictive_auc_delta_modern_minus_paleo)
      )
    ) {
      NA_real_
    } else {
      base::mean(
        .data$predictive_auc_delta_modern_minus_paleo,
        na.rm = TRUE
      )
    },
    predictive_auc_delta_modern_minus_paleo_median = if (
      base::all(
        base::is.na(.data$predictive_auc_delta_modern_minus_paleo)
      )
    ) {
      NA_real_
    } else {
      stats::median(
        .data$predictive_auc_delta_modern_minus_paleo,
        na.rm = TRUE
      )
    },
    .groups = "drop"
  ) |>
  dplyr::arrange(
    .data$scale,
    .data$comparison_id,
    .data$penalty_form_paleo,
    .data$component
  )

file_paleo_modern_unit <-
  base::file.path(
    path_output_tables,
    stringr::str_glue(
      "paleo_modern_patterns_comparison_unit_{tag_date}.csv"
    )
  )

file_paleo_modern_summary <-
  base::file.path(
    path_output_tables,
    stringr::str_glue(
      "paleo_modern_patterns_comparison_summary_{tag_date}.csv"
    )
  )

file_paleo_modern_legacy <-
  base::file.path(
    path_output_tables,
    stringr::str_glue("paleo_modern_patterns_comparison_{tag_date}.csv")
  )

file_paleo_modern_coverage <-
  base::file.path(
    path_output_tables,
    stringr::str_glue(
      "paleo_modern_patterns_comparison_coverage_{tag_date}.csv"
    )
  )

readr::write_csv(
  x = data_paleo_modern_unit,
  file = file_paleo_modern_unit
)

readr::write_csv(
  x = data_paleo_modern_summary,
  file = file_paleo_modern_summary
)

readr::write_csv(
  x = data_paleo_modern_summary,
  file = file_paleo_modern_legacy
)

readr::write_csv(
  x = data_paleo_modern_coverage,
  file = file_paleo_modern_coverage
)

base::message(
  "Saved paleo-modern comparison unit table: ",
  file_paleo_modern_unit
)
base::message(
  "Saved paleo-modern comparison summary: ",
  file_paleo_modern_summary
)
base::message(
  "Saved paleo-modern comparison coverage: ",
  file_paleo_modern_coverage
)
