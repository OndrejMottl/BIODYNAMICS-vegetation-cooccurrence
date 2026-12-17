#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#      {targets} pipe: Temporal-slice coverage configuration
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Defines the configuration target that holds the low-coverage taxon rule
#   and the regularisation donor profile of the temporal pipeline
#   (temporal_slices.coverage). The coverage-category thresholds in the same
#   block are read by the Stage 04 synthesis only, so changing them leaves
#   the model stores current.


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

pipe_segment_config_temporal_slice_coverage <-
  base::list(
    targets::tar_target(
      description = stringr::str_c(
        "Low-coverage taxon rule and regularisation donor; ",
        "without the coverage-category thresholds"
      ),
      name = "config_temporal_slice_coverage",
      command = load_active_config_value(
        value = base::c("temporal_slices", "coverage")
      ) |>
        purrr::keep_at(
          at = base::c(
            "low_coverage_min_taxon_samples",
            "low_coverage_regularization_donor_profile"
          )
        ),
      cue = targets::tar_cue(mode = "always")
    )
  )
