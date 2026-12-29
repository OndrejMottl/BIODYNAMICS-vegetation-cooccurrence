#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#      Diagnose the selection of the sjSDM penalties
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Compares, for every fossil slice or spatial unit with its own
#   cross-validation, the penalty setting with the lowest held-out loss in
#   the first tuning round with the two settings that were left for the
#   last round. The settings that stay after a round are common to a tier
#   (a continent or an extent) and are ranked by the mean loss over its
#   units, so units with a high loss weigh most. Only the first round
#   holds all settings for every unit, so the comparison uses that round.
# Reads the model stores only and writes two tables to the report folder.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)

path_report <-
  here::here(
    "Documentation/Reports/Model_evaluation/penalty_selection_2026-12"
  )

prefix_summary <- "data_sjsdm_candidate_repeat_summary"

vec_store_groups <-
  base::c(
    "paleo_temporal_europe",
    "paleo_temporal_america",
    "paleo_spatial_continental",
    "paleo_spatial_regional",
    "paleo_spatial_local"
  )


#----------------------------------------------------------#
# 1. Load the tuning losses -----
#----------------------------------------------------------#

# The tier-tuning stores keep no unit-level summaries and drop out here.
data_summary_targets <-
  vec_store_groups |>
  rlang::set_names() |>
  purrr::map(
    .f = ~ {
      vec_files <-
        here::here("Data/targets", .x) |>
        fs::dir_ls(
          recurse = TRUE,
          type = "file",
          regexp = stringr::str_c("objects/", prefix_summary, "[^/]*$")
        )

      tibble::tibble(
        store_path = fs::path_dir(fs::path_dir(vec_files)),
        target_name = base::as.character(fs::path_file(vec_files))
      )
    }
  ) |>
  purrr::list_rbind(names_to = "store_group")

data_tuning_loss <-
  data_summary_targets |>
  purrr::pmap(
    .f = ~ {
      data_summary <-
        targets::tar_read_raw(name = ..3, store = ..2)

      # A unit without a cross-validation has no rows to compare
      if (
        !base::is.data.frame(data_summary) ||
          base::nrow(data_summary) == 0L
      ) {
        return(NULL)
      }

      data_summary |>
        dplyr::mutate(
          store_group = ..1,
          unit_id = stringr::str_c(
            fs::path_rel(..2, here::here("Data/targets", ..1)),
            ..3,
            sep = "/"
          ),
          age = stringr::str_extract(..3, "(?<=timeslice_)[0-9]+$") |>
            base::as.integer(),
          loss = .data[["negative_log_likelihood_per_response"]]
        )
    }
  ) |>
  purrr::list_rbind()


#----------------------------------------------------------#
# 2. Compare the best setting with the finalists -----
#----------------------------------------------------------#

vec_group_columns <-
  base::c("store_group", "taxonomic_resolution")

data_finalists <-
  data_tuning_loss |>
  dplyr::filter(.data[["repeat_id"]] == 3L) |>
  dplyr::distinct(
    dplyr::pick(dplyr::all_of(vec_group_columns)),
    .data[["candidate_id"]]
  ) |>
  dplyr::mutate(flag_finalist = TRUE)

data_unit_selection <-
  data_tuning_loss |>
  dplyr::filter(
    .data[["repeat_id"]] == 1L,
    .data[["summary_status"]] == "ok"
  ) |>
  dplyr::left_join(
    y = data_finalists,
    by = dplyr::join_by(
      "store_group",
      "taxonomic_resolution",
      "candidate_id"
    )
  ) |>
  tidyr::replace_na(replace = base::list(flag_finalist = FALSE)) |>
  dplyr::summarise(
    .by = dplyr::all_of(
      base::c(vec_group_columns, "unit_id", "age")
    ),
    best_candidate_id =
      .data[["candidate_id"]][base::which.min(.data[["loss"]])],
    best_lambda_cov =
      .data[["lambda_cov"]][base::which.min(.data[["loss"]])],
    best_lambda_coef =
      .data[["lambda_coef"]][base::which.min(.data[["loss"]])],
    best_lambda_spatial =
      .data[["lambda_spatial"]][base::which.min(.data[["loss"]])],
    flag_best_dropped =
      !.data[["flag_finalist"]][base::which.min(.data[["loss"]])],
    loss_best = base::min(.data[["loss"]]),
    loss_best_finalist =
      base::min(.data[["loss"]][.data[["flag_finalist"]]]),
    excess_loss =
      .data[["loss_best_finalist"]] / .data[["loss_best"]] - 1,
    auc_best =
      .data[["auc_macro_test"]][base::which.min(.data[["loss"]])],
    auc_best_finalist =
      .data[["auc_macro_test"]][.data[["flag_finalist"]]][
        base::which.min(.data[["loss"]][.data[["flag_finalist"]]])
      ]
  ) |>
  dplyr::arrange(
    .data[["store_group"]],
    .data[["taxonomic_resolution"]],
    .data[["age"]],
    .data[["unit_id"]]
  )

# The main analysis of the speed of change uses 1 to 11 cal ka BP
data_selection_summary <-
  data_unit_selection |>
  dplyr::mutate(
    age_window = dplyr::case_when(
      base::is.na(.data[["age"]]) ~ "all ages",
      dplyr::between(.data[["age"]], 1000L, 11000L) ~ "1-11 cal ka BP",
      .default = "other ages"
    )
  ) |>
  dplyr::summarise(
    .by = dplyr::all_of(base::c(vec_group_columns, "age_window")),
    n_units = dplyr::n(),
    n_best_dropped = base::sum(.data[["flag_best_dropped"]]),
    median_excess_loss = stats::median(.data[["excess_loss"]]),
    max_excess_loss = base::max(.data[["excess_loss"]]),
    mean_auc_best = base::mean(.data[["auc_best"]], na.rm = TRUE),
    mean_auc_best_finalist =
      base::mean(.data[["auc_best_finalist"]], na.rm = TRUE)
  )


#----------------------------------------------------------#
# 3. Save -----
#----------------------------------------------------------#

fs::dir_create(path_report)

readr::write_csv(
  x = data_unit_selection,
  file = fs::path(path_report, "penalty_selection_by_unit.csv")
)

readr::write_csv(
  x = data_selection_summary,
  file = fs::path(path_report, "penalty_selection_summary.csv")
)

base::print(data_selection_summary, n = Inf, width = Inf)
