#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     Check mixed models of the speed of change on invented data
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Would a mixed model of the pairs of slices give valid 95% intervals for
#   the speed of change by itself, so that no region of sites must be left
#   out? Three models (the curve alone, with one random effect per slice,
#   and with a correlation in time in addition) are fitted to the real
#   pairs and to the invented worlds of run_association_interval_check.R,
#   with the same truth. Processor only, about 3 min.
# Run run_association_interval_check.R with the same stage first.
# The stage is the first command-line argument: "smoke" (four runs per
#   scenario, written to Data/Temp/) or "full" (default).
#
# Usage, from the repository root:
#   rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/
#     Association_change_checks/run_association_mixed_model_check.R full


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

library(here)

source(
  here::here("R/___setup_project___.R")
)

vec_arguments <-
  base::commandArgs(trailingOnly = TRUE)

stage <-
  if (
    base::length(vec_arguments) == 0L
  ) {
    "full"
  } else {
    vec_arguments[[1L]]
  }

vec_profile_by_stage <-
  base::c(
    smoke = "project_paleo_association_change_checks_smoke",
    full = "project_paleo_association_change_checks"
  )

assertthat::assert_that(
  stage %in% base::names(vec_profile_by_stage),
  msg = "The stage must be 'smoke' or 'full'."
)

Sys.setenv(R_CONFIG_ACTIVE = vec_profile_by_stage[[stage]])

config_checks <-
  load_active_config_value("association_change_checks")

config_interval_check <-
  purrr::chuck(config_checks, "interval_check")

config_invented_data <-
  purrr::chuck(config_checks, "invented_data")

path_output <-
  if (
    stage == "smoke"
  ) {
    here::here("Data/Temp/association_change_checks_smoke")
  } else {
    here::here("Outputs/Tables")
  }

base::dir.create(
  path = path_output,
  showWarnings = FALSE,
  recursive = TRUE
)

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")


#----------------------------------------------------------#
# 1. Prepare the real sites, slices and prevalences -----
#----------------------------------------------------------#

list_design <-
  purrr::chuck(config_checks, "design")

data_source_records <-
  qs2::qs_read(
    file = here::here(purrr::chuck(config_checks, "source_records_file"))
  ) |>
  dplyr::filter(
    .data[["model_family"]] == purrr::chuck(list_design, "model_family"),
    .data[["resolution_id"]] == purrr::chuck(list_design, "resolution_id"),
    .data[["continent_id"]] %in% purrr::chuck(list_design, "continents"),
    .data[["age"]] %in% purrr::chuck(list_design, "ages")
  )

data_site_groups <-
  build_association_site_group_table(
    data_source_records = data_source_records,
    list_config = list_design
  )

list_presence_slices <-
  purrr::chuck(list_design, "continents") |>
  rlang::set_names() |>
  purrr::map(
    .f = ~ prepare_association_presence_slices(
      data_source_records = data_source_records,
      data_site_groups = data_site_groups,
      continent_id = .x
    )
  )


#----------------------------------------------------------#
# 2. Fit the models to the real pairs -----
#----------------------------------------------------------#

min_lag <-
  purrr::chuck(config_checks, "measures", "min_lag")

data_pairs_real <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_association_change_pairs",
    path_directory = here::here("Outputs/Tables"),
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE) |>
  dplyr::filter(.data[["analysis_role"]] == "main")

vec_ages <-
  purrr::chuck(list_design, "ages")

data_real <-
  purrr::chuck(list_design, "continents") |>
  rlang::set_names() |>
  purrr::map(
    .f = ~ {
      data_continent <-
        dplyr::filter(data_pairs_real, .data[["continent_id"]] == .x)

      mat_index <-
        base::cbind(
          base::match(dplyr::pull(data_continent, "age_younger"), vec_ages),
          base::match(dplyr::pull(data_continent, "age_older"), vec_ages)
        )

      mat_similarity <-
        base::matrix(
          data = NA_real_,
          nrow = base::length(vec_ages),
          ncol = base::length(vec_ages)
        )

      mat_similarity[mat_index] <-
        dplyr::pull(data_continent, "similarity_between_groups")

      mat_similarity[mat_index[, 2:1]] <-
        dplyr::pull(data_continent, "similarity_between_groups")

      fit_association_change_mixed_models(
        mat_similarity = mat_similarity,
        vec_ages = vec_ages,
        min_lag = min_lag
      )
    }
  ) |>
  purrr::list_rbind(names_to = "continent_id")


#----------------------------------------------------------#
# 3. Fit the models to the invented worlds -----
#----------------------------------------------------------#

# The truth and the seeds come from the interval check.
data_truth <-
  resolve_latest_dated_file_path(
    file_name_base = "paleo_association_change_interval_check_runs",
    path_directory = path_output,
    file_extension = "csv"
  ) |>
  readr::read_csv(show_col_types = FALSE) |>
  dplyr::filter(.data[["measure"]] == "speed") |>
  dplyr::select(
    "scenario_id",
    "continent_id",
    "run_index",
    "seed",
    "truth",
    estimate_interval_check = "estimate"
  )

future::plan(
  strategy = future::multisession,
  workers = base::min(
    purrr::chuck(config_interval_check, "max_workers"),
    future::availableCores(omit = 2L)
  )
)

data_runs <-
  data_truth |>
  dplyr::mutate(
    data_check = furrr::future_pmap(
      .l = base::list(
        .data[["scenario_id"]],
        .data[["continent_id"]],
        .data[["seed"]]
      ),
      .f = ~ {
        list_scenario <-
          purrr::chuck(config_interval_check, "scenarios", ..1)

        # The sites that define the truth are not used here; their number
        #   does not change the invented data.
        compute_association_mixed_model_check(
          list_presence_slices = purrr::chuck(list_presence_slices, ..2),
          seed = ..3,
          list_world = base::list(
            change_rate = purrr::chuck(list_scenario, "change_rate")[[..2]],
            loading_floor = purrr::chuck(list_scenario, "loading_floor"),
            spatial_share = purrr::chuck(list_scenario, "spatial_share"),
            spatial_range = purrr::chuck(
              config_invented_data,
              "spatial_range"
            ),
            persistence = purrr::chuck(config_invented_data, "persistence"),
            loading_strength = purrr::chuck(
              config_invented_data,
              "loading_strength"
            ),
            n_factors = purrr::chuck(config_invented_data, "n_factors"),
            n_sites_truth = 200L
          ),
          min_lag = min_lag,
          min_n_minority = purrr::chuck(config_checks, "min_n_minority")
        ) |>
          dplyr::select(-"seed")
      },
      .options = furrr::furrr_options(seed = NULL)
    )
  ) |>
  tidyr::unnest("data_check")

future::plan(strategy = future::sequential)

max_difference <-
  data_runs |>
  dplyr::filter(.data[["model_id"]] == "curve") |>
  dplyr::mutate(
    difference = base::abs(
      .data[["estimate"]] - .data[["estimate_interval_check"]]
    )
  ) |>
  dplyr::pull("difference") |>
  base::max()

if (
  !base::isTRUE(max_difference < 1e-6)
) {
  cli::cli_abort(
    c(
      "The invented worlds are not those of the interval check.",
      "i" = "Rerun {.file run_association_interval_check.R} with the
      argument {.val {stage}}."
    )
  )
}


#----------------------------------------------------------#
# 4. Apply the pass rule and save the tables -----
#----------------------------------------------------------#

list_pass_rule <-
  purrr::chuck(config_interval_check, "pass_rule")

min_share_usable <-
  purrr::chuck(config_checks, "mixed_model_check", "min_share_usable")

data_share_usable <-
  data_runs |>
  dplyr::summarise(
    share_usable = base::mean(.data[["flag_usable"]]),
    .by = base::c("scenario_id", "continent_id", "model_id")
  )

vec_models <-
  base::unique(dplyr::pull(data_runs, "model_id"))

# A run without a usable fit is left out of the coverage and counted in
#   the share of usable fits. The rule applies to the two continents.
data_coverage <-
  data_runs |>
  dplyr::filter(.data[["flag_usable"]]) |>
  dplyr::rename(measure = "model_id") |>
  summarise_association_interval_coverage(
    min_coverage = purrr::chuck(list_pass_rule, "min_coverage"),
    max_relative_error = purrr::chuck(list_pass_rule, "max_relative_error"),
    vec_max_absolute_error = base::rep(
      purrr::chuck(list_pass_rule, "max_absolute_error", "speed"),
      times = base::length(vec_models)
    ) |>
      rlang::set_names(vec_models)
  ) |>
  dplyr::rename(model_id = "measure") |>
  dplyr::filter(.data[["continent_id"]] != "difference") |>
  dplyr::left_join(
    data_share_usable,
    by = dplyr::join_by("scenario_id", "continent_id", "model_id"),
    relationship = "one-to-one"
  ) |>
  dplyr::mutate(
    flag_passed = .data[["flag_passed"]] &
      .data[["share_usable"]] >= min_share_usable
  )

base::list(
  paleo_association_change_mixed_models = data_real,
  paleo_association_change_mixed_model_check_runs = data_runs,
  paleo_association_change_mixed_model_check = data_coverage
) |>
  purrr::iwalk(
    .f = ~ readr::write_csv(
      x = .x,
      file = base::file.path(
        path_output,
        stringr::str_glue("{.y}_{tag_date}.csv")
      )
    )
  )

print(data_real, n = Inf, width = Inf)

print(
  dplyr::summarise(
    data_coverage,
    n_passed = base::sum(.data[["flag_passed"]]),
    n_judged = dplyr::n(),
    coverage_min = base::min(.data[["coverage"]]),
    coverage_max = base::max(.data[["coverage"]]),
    share_usable_min = base::min(.data[["share_usable"]]),
    .by = "model_id"
  ),
  width = Inf
)
