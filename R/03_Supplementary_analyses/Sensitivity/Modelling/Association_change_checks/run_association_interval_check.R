#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     Check the intervals of the speed of change on invented data
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Do the 95% intervals of the change of plant associations hold the true
#   value? Invented presence data at the real sites, slices and
#   prevalences, with associations that change at a known speed, are
#   analysed as the real data are (two groups of sites, ten regions left
#   out in turn). The associations come from a fast stand-in, not from
#   sjSDM. The scenarios and the pass rule are in the profile. Processor
#   only, about 20 min.
# The stage is the first command-line argument: "smoke" (four runs per
#   scenario, written to Data/Temp/) or "full" (default).
#
# Usage, from the repository root:
#   rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/
#     Association_change_checks/run_association_interval_check.R full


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
# 2. Run the check -----
#----------------------------------------------------------#

future::plan(
  strategy = future::multisession,
  workers = base::min(
    purrr::chuck(config_interval_check, "max_workers"),
    future::availableCores(omit = 2L)
  )
)

data_run_design <-
  tidyr::expand_grid(
    scenario_id = base::names(
      purrr::chuck(config_interval_check, "scenarios")
    ),
    continent_id = purrr::chuck(list_design, "continents"),
    run_index = base::seq_len(purrr::chuck(config_interval_check, "n_runs"))
  ) |>
  dplyr::mutate(
    seed = purrr::map2_int(
      .x = .data[["continent_id"]],
      .y = .data[["run_index"]],
      .f = ~ base::as.integer(
        purrr::chuck(config_interval_check, "seed_first", .x) + .y - 1L
      )
    )
  )

time_start <-
  base::Sys.time()

data_runs <-
  data_run_design |>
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

        compute_association_interval_check(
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
            n_sites_truth = purrr::chuck(
              config_interval_check,
              "n_sites_truth"
            )
          ),
          list_measures = purrr::chuck(config_checks, "measures"),
          min_n_minority = purrr::chuck(config_checks, "min_n_minority")
        ) |>
          dplyr::select(-"seed")
      },
      .options = furrr::furrr_options(seed = NULL)
    )
  ) |>
  tidyr::unnest("data_check")

future::plan(strategy = future::sequential)

cli::cli_inform(
  c(
    "i" = "{base::nrow(data_run_design)} runs in
    {base::round(base::as.numeric(
      base::difftime(base::Sys.time(), time_start, units = 'mins')
    ), 1)} min."
  )
)


#----------------------------------------------------------#
# 3. Apply the pass rule and save the tables -----
#----------------------------------------------------------#

list_pass_rule <-
  purrr::chuck(config_interval_check, "pass_rule")

data_coverage <-
  summarise_association_interval_coverage(
    data_runs = data_runs,
    min_coverage = purrr::chuck(list_pass_rule, "min_coverage"),
    max_relative_error = purrr::chuck(list_pass_rule, "max_relative_error"),
    vec_max_absolute_error = purrr::chuck(
      list_pass_rule,
      "max_absolute_error"
    )
  )

base::list(
  paleo_association_change_interval_check_runs = data_runs,
  paleo_association_change_interval_check = data_coverage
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

print(
  dplyr::summarise(
    data_coverage,
    n_passed = base::sum(.data[["flag_passed"]]),
    n_judged = dplyr::n(),
    coverage_min = base::min(.data[["coverage"]]),
    .by = "measure"
  )
)

print(
  dplyr::filter(data_coverage, .data[["flag_passed"]] %in% FALSE),
  n = Inf,
  width = Inf
)
