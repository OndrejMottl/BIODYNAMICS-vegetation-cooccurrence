#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#      Refits of temporal models on separate groups of sites
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Runs R/Pipelines/pipeline_paleo_association_site_groups.R in its own
#   store: the fossil temporal genus models of 1 to 11 cal ka BP (Europe,
#   North America) are refitted on two groups of sites that share no site,
#   and once more without each region of sites. The stage is the first
#   command-line argument:
#   - "manifest" (default): lists the targets and the design, fits nothing;
#   - "smoke": eight refits in the store of the smoke profile;
#   - "full": all 2112 refits, about 7 h on the GPU. Finished refits are
#     reused. 01_run_model_fitting.R calls this stage.
#   The production stores are only read: their metadata checksums are
#   taken before and after the run, also when a target fails, and any
#   change stops the script.
# Workflow contract:
#   The last component of stage 03. Requires the fitted temporal stores of
#   Europe and North America and the pinned association records of
#   19 December 2026 in Outputs/Data/. One GPU job at a time.
#
# Usage, from the repository root:
#   rig run -r 4.5.1 R/02_Main_analyses/03_Model_fitting/_components/
#     11_fit_paleo_association_site_groups.R smoke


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
    manifest = "project_paleo_association_site_groups",
    smoke = "project_paleo_association_site_groups_smoke",
    full = "project_paleo_association_site_groups"
  )

assertthat::assert_that(
  stage %in% base::names(vec_profile_by_stage),
  msg = stringr::str_c(
    "The stage must be one of ",
    stringr::str_c(base::names(vec_profile_by_stage), collapse = ", "),
    "."
  )
)

path_pipeline <-
  "R/Pipelines/pipeline_paleo_association_site_groups.R"


#----------------------------------------------------------#
# 1. Set active configuration and design -----
#----------------------------------------------------------#

profile_id <-
  vec_profile_by_stage[[stage]]

Sys.setenv(R_CONFIG_ACTIVE = profile_id)

list_config_site_groups <-
  load_active_config_value("association_site_groups")

data_design <-
  build_association_site_group_design(
    data_source_records = qs2::qs_read(
      file = here::here(
        purrr::chuck(list_config_site_groups, "source_records_file")
      )
    ),
    list_config = purrr::chuck(list_config_site_groups, "design")
  )

cli::cli_inform(
  c(
    "i" = "Profile {.val {profile_id}}: {base::nrow(data_design)} refits of
    {dplyr::n_distinct(data_design[['source_model_id']])} models."
  )
)

print(
  dplyr::count(
    data_design,
    .data[["continent_id"]],
    .data[["split_type"]],
    .data[["replicate_type"]]
  ),
  n = Inf
)


#----------------------------------------------------------#
# 2. Manifest or run -----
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
  path_store <-
    run_association_refit_pipeline(
      path_pipeline = path_pipeline,
      vec_production_store_paths = data_design |>
        dplyr::pull("store_path") |>
        base::unique() |>
        here::here()
    )

  targets::tar_read(
    name = "data_association_site_group_fit",
    store = path_store
  ) |>
    dplyr::summarise(
      n_fits = dplyr::n(),
      n_converged = base::sum(.data[["flag_converged"]]),
      n_taxa_min = base::min(.data[["n_taxa"]]),
      n_sites_min = base::min(.data[["n_sites"]]),
      seconds_median = stats::median(.data[["fit_seconds"]]),
      hours_total = base::sum(.data[["fit_seconds"]]) / 3600,
      .by = base::c("continent_id", "split_type", "replicate_type")
    ) |>
    print(n = Inf, width = Inf)
}
