#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#       Check whether sjSDM finds change where there is none
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Runs R/Pipelines/pipeline_paleo_association_change_checks.R in its own
#   store: sjSDM refits of invented communities whose associations are the
#   same in every slice, analysed as the real data are. The stage is the
#   first command-line argument:
#   - "manifest" (default): lists the targets, fits nothing;
#   - "smoke": two data sets per continent (88 refits, about 20 min) in the
#     store of the smoke profile;
#   - "full": ten data sets per continent (440 refits, about 1.5 h on the
#     GPU), then the tables in Outputs/Tables/. Finished refits are reused.
#   The production stores are only read, which is checked.
#
# Usage, from the repository root:
#   rig run -r 4.5.1 R/03_Supplementary_analyses/Sensitivity/Modelling/
#     Association_change_checks/run_association_unchanged_check.R full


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
    "manifest"
  } else {
    vec_arguments[[1L]]
  }

vec_profile_by_stage <-
  base::c(
    manifest = "project_paleo_association_change_checks",
    smoke = "project_paleo_association_change_checks_smoke",
    full = "project_paleo_association_change_checks"
  )

assertthat::assert_that(
  stage %in% base::names(vec_profile_by_stage),
  msg = "The stage must be 'manifest', 'smoke' or 'full'."
)

Sys.setenv(R_CONFIG_ACTIVE = vec_profile_by_stage[[stage]])

path_pipeline <-
  "R/Pipelines/pipeline_paleo_association_change_checks.R"

config_checks <-
  load_active_config_value("association_change_checks")

tag_date <-
  base::format(base::Sys.Date(), "%Y-%m-%d")


#----------------------------------------------------------#
# 1. Manifest or run -----
#----------------------------------------------------------#

if (
  stage == "manifest"
) {
  targets::tar_manifest(
    script = here::here(path_pipeline),
    callr_function = NULL
  ) |>
    dplyr::select("name", "pattern") |>
    print(n = Inf)

  cli::cli_inform(
    c("v" = "Manifest only: nothing was fitted.")
  )
} else {
  vec_production_store_paths <-
    build_association_site_group_design(
      data_source_records = qs2::qs_read(
        file = here::here(
          purrr::chuck(config_checks, "source_records_file")
        )
      ),
      list_config = purrr::chuck(config_checks, "design")
    ) |>
    dplyr::pull("store_path") |>
    base::unique() |>
    here::here()

  path_store <-
    run_association_refit_pipeline(
      path_pipeline = path_pipeline,
      vec_production_store_paths = vec_production_store_paths
    )

  targets::tar_read(
    name = "data_association_unchanged_fit",
    store = path_store
  ) |>
    dplyr::summarise(
      n_fits = dplyr::n(),
      n_converged = base::sum(.data[["flag_converged"]]),
      hours_total = base::sum(.data[["fit_seconds"]]) / 3600,
      .by = "continent_id"
    ) |>
    print()

  list_summary <-
    targets::tar_read(
      name = "list_association_unchanged_summary",
      store = path_store
    )

  print(purrr::chuck(list_summary, "summary"), n = Inf)

  if (
    stage == "full"
  ) {
    base::list(
      paleo_association_change_unchanged_check = purrr::chuck(
        list_summary,
        "summary"
      ),
      paleo_association_change_unchanged_check_data_sets = purrr::chuck(
        list_summary,
        "data_sets"
      )
    ) |>
      purrr::iwalk(
        .f = ~ readr::write_csv(
          x = .x,
          file = here::here(
            "Outputs/Tables",
            stringr::str_glue("{.y}_{tag_date}.csv")
          )
        )
      )
  }
}
