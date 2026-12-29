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
# Refits production fossil temporal sjSDM models on two groups of sites that
#   share no site, and once more without each region of sites, with
#   identical regularisation, seed and fitting budget. The refits give the
#   speed at which plant associations change (synthesis component 07). The
#   production stores are only read; every refit is stored here.


#----------------------------------------------------------#
# 0. Setup -----
#----------------------------------------------------------#

base::suppressWarnings(
  library(
    "here",
    quietly = TRUE,
    warn.conflicts = FALSE,
    verbose = FALSE
  )
)

base::suppressMessages(
  base::suppressWarnings(
    base::source(
      here::here("R/___setup_project___.R")
    )
  )
)

vec_function_files <-
  base::list.files(
    path = here::here("R/Functions/"),
    pattern = "*.R",
    recursive = TRUE,
    full.names = TRUE
  ) |>
  purrr::discard(
    ~ stringr::str_detect(.x, "_outdated|_legacy")
  )

targets::tar_source(files = vec_function_files)

# A failed refit is recorded and the other refits go on; the runner
#   reports the failed targets after the run.
targets::tar_option_set(
  seed = load_active_config_value("seed"),
  format = "qs",
  error = "continue"
)


#----------------------------------------------------------#
# 1. Targets -----
#----------------------------------------------------------#

base::list(
  # The design of the active profile; read on every run so that a
  #   configuration change reaches the targets below.
  targets::tar_target(
    name = "config_association_site_groups",
    command = load_active_config_value("association_site_groups"),
    cue = targets::tar_cue(mode = "always")
  ),
  # The parts of the configuration, so that a change of one part does not
  #   invalidate the targets that use the other.
  targets::tar_target(
    name = "config_association_site_groups_design",
    command = purrr::chuck(config_association_site_groups, "design")
  ),
  targets::tar_target(
    name = "config_association_site_groups_convergence",
    command = purrr::chuck(
      config_association_site_groups,
      "fitting",
      "convergence"
    )
  ),
  # The pinned file of production association records.
  targets::tar_target(
    name = "file_association_site_groups_source_records",
    command = here::here(
      purrr::chuck(config_association_site_groups, "source_records_file")
    ),
    format = "file"
  ),
  # The pinned production records read into memory, so that the design
  #   reruns when the pinned file changes.
  targets::tar_target(
    name = "data_association_site_groups_source_records",
    command = qs2::qs_read(
      file = file_association_site_groups_source_records
    )
  ),
  # The group and the region of every site, per continent and division.
  targets::tar_target(
    name = "data_association_site_groups",
    command = build_association_site_group_table(
      data_source_records = data_association_site_groups_source_records,
      list_config = config_association_site_groups_design
    )
  ),
  # One row per refit.
  targets::tar_target(
    name = "data_association_site_group_design",
    command = build_association_site_group_design(
      data_source_records = data_association_site_groups_source_records,
      list_config = config_association_site_groups_design
    )
  ),
  # One branch per refit, so that a failed fit does not stop the others
  #   and a run can resume. The fits run one after another on the GPU.
  targets::tar_target(
    name = "data_association_site_group_fit",
    command = fit_association_site_group_model(
      data_design_row = data_association_site_group_design,
      data_site_groups = data_association_site_groups,
      max_linear_trend_slope = purrr::chuck(
        config_association_site_groups_convergence,
        "max_linear_trend_slope"
      ),
      max_median_diff = purrr::chuck(
        config_association_site_groups_convergence,
        "max_median_diff"
      )
    ),
    pattern = map(data_association_site_group_design)
  )
)
