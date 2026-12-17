#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     {targets} pipe: Low-coverage results and coverage by age
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Defines the targets that combine the per-slice low-coverage variance
#   partitions and the per-slice coverage descriptors across time slices.
#   Source this segment after targets_models_by_age exists, because
#   tarchetypes::tar_combine() indexes it at source time.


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
# 1. Pipe definition -----
#----------------------------------------------------------#

pipe_segment_model_low_coverage_by_age <-
  base::list(
    tarchetypes::tar_combine(
      description = stringr::str_c(
        "Combine per-slice low-coverage anova objects into a list"
      ),
      name = "list_low_coverage_jsdm_variance_partition_by_age",
      targets_models_by_age[["list_low_coverage_jsdm_variance_partition"]],
      command = base::list(!!!.x)
    ),
    targets::tar_target(
      description = stringr::str_c(
        "Long-format table of low-coverage anova variance components ",
        "by age slice"
      ),
      name = "data_low_coverage_anova_components_by_age",
      command = aggregate_jsdm_variance_components(
        list_model_anova = list_low_coverage_jsdm_variance_partition_by_age
      )
    ),
    tarchetypes::tar_combine(
      description = "Combine per-slice coverage descriptors into one table",
      name = "data_temporal_slice_coverage_by_age",
      targets_models_by_age[["data_temporal_slice_coverage"]],
      command = dplyr::bind_rows(!!!.x)
    )
  )
