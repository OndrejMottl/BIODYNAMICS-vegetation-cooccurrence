#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   Analyse the cross-validation check of a ridge penalty
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Reads the store of run_association_ridge_cv.R and writes:
#   - the comparison per model: the out-of-fold score of the selected,
#     ridge and unpenalised candidates, their differences, the spread of
#     the selected score across repeats and the frozen decision flag,
#     with the continent, axis, age or unit, and size of each model;
#   - the summary per axis: models with a verdict, models where the ridge
#     penalty is supported, better than the selected candidate and better
#     than no penalty, and the median and range of the relative change;
#   - the control check: folds matched and the largest difference.
#   The profile is the first command-line argument (default
#   project_paleo_association_ridge_cv; the smoke profile checks the code
#   and writes to the scratch folder).


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)

vec_arguments <-
  base::commandArgs(trailingOnly = TRUE)

profile_id <-
  if (
    base::length(vec_arguments) == 0L
  ) {
    "project_paleo_association_ridge_cv"
  } else {
    vec_arguments[[1L]]
  }

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

path_store <-
  resolve_pipeline_store_path(
    pipeline_script = here::here(
      "R/Pipelines/pipeline_paleo_association_ridge_cv.R"
    ),
    target_store = load_active_config_value("target_store")
  )

flag_smoke <-
  stringr::str_detect(profile_id, "_smoke$")

# The smoke profile writes to the scratch folder, never to Outputs/.
path_output_tables <-
  if (
    flag_smoke
  ) {
    here::here("Data/Temp/association_ridge_cv_smoke")
  } else {
    here::here("Outputs/Tables")
  }

base::dir.create(
  path = path_output_tables,
  showWarnings = FALSE,
  recursive = TRUE
)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")


#----------------------------------------------------------#
# 1. Read the store -----
#----------------------------------------------------------#

data_design <-
  targets::tar_read(
    name = "data_association_ridge_cv_design",
    store = path_store
  )

data_comparison <-
  targets::tar_read(
    name = "data_association_ridge_cv_comparison",
    store = path_store
  )

data_control <-
  targets::tar_read(
    name = "data_association_ridge_cv_control",
    store = path_store
  )


#----------------------------------------------------------#
# 2. Comparison per model -----
#----------------------------------------------------------#

# The axis is the time series for temporal models and the tier for
#   spatial ones.
data_model_info <-
  data_design |>
  dplyr::filter(.data[["candidate_role"]] == "ridge") |>
  dplyr::select(
    "source_model_id",
    "model_family",
    "continent_id",
    "tier",
    "unit_id",
    "age",
    "n_taxa",
    "n_sites"
  ) |>
  dplyr::mutate(
    axis = dplyr::if_else(
      .data[["model_family"]] == "paleo_temporal",
      "temporal",
      .data[["tier"]]
    )
  )

data_comparison_table <-
  data_model_info |>
  dplyr::inner_join(
    data_comparison,
    by = dplyr::join_by("source_model_id"),
    relationship = "one-to-one"
  ) |>
  dplyr::mutate(
    difference_ridge_in_repeat_sd = .data[["difference_ridge"]] /
      .data[["sd_nll_selected"]]
  ) |>
  dplyr::arrange(
    .data[["axis"]],
    .data[["continent_id"]],
    .data[["age"]],
    .data[["unit_id"]]
  )

assertthat::assert_that(
  base::nrow(data_comparison_table) == base::nrow(data_model_info),
  msg = "Every ridge model must have a comparison row."
)


#----------------------------------------------------------#
# 3. Summary per axis -----
#----------------------------------------------------------#

data_axis_summary <-
  data_comparison_table |>
  dplyr::summarise(
    n_models = dplyr::n(),
    n_with_verdict = base::sum(
      !base::is.na(.data[["flag_ridge_supported"]])
    ),
    n_ridge_supported = base::sum(
      .data[["flag_ridge_supported"]],
      na.rm = TRUE
    ),
    n_ridge_better_than_selected = base::sum(
      .data[["difference_ridge"]] < 0,
      na.rm = TRUE
    ),
    n_with_no_penalty = base::sum(
      !base::is.na(.data[["nll_no_penalty"]])
    ),
    # Paired over the repeats in which all three candidates are complete.
    n_ridge_better_than_no_penalty = base::sum(
      .data[["difference_ridge_vs_no_penalty"]] < 0,
      na.rm = TRUE
    ),
    relative_difference_ridge_median = stats::median(
      .data[["relative_difference_ridge"]],
      na.rm = TRUE
    ),
    relative_difference_ridge_min = base::min(
      .data[["relative_difference_ridge"]],
      na.rm = TRUE
    ),
    relative_difference_ridge_max = base::max(
      .data[["relative_difference_ridge"]],
      na.rm = TRUE
    ),
    relative_difference_no_penalty_median = stats::median(
      .data[["relative_difference_no_penalty"]],
      na.rm = TRUE
    ),
    .by = "axis"
  ) |>
  dplyr::arrange(
    base::match(.data[["axis"]], base::c("temporal", "regional", "local"))
  )


#----------------------------------------------------------#
# 4. Write the tables -----
#----------------------------------------------------------#

list_tables <-
  base::list(
    paleo_association_ridge_cv_comparison = data_comparison_table,
    paleo_association_ridge_cv_axis_summary = data_axis_summary,
    paleo_association_ridge_cv_control = data_control
  )

vec_paths_written <-
  list_tables |>
  purrr::imap_chr(
    .f = ~ {
      path_file <-
        base::file.path(
          path_output_tables,
          stringr::str_glue("{.y}_{tag_date}.csv")
        )
      readr::write_csv(x = .x, file = path_file)
      path_file
    }
  )

print(data_axis_summary, width = Inf)

cli::cli_inform(
  c(
    "v" = "Ridge cross-validation tables written.",
    "i" = "{vec_paths_written}"
  )
)
