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
# Defines the configuration target that holds the low-coverage taxon rule,
#   the regularisation donor profile, and the coverage-category thresholds
#   of the temporal pipeline (temporal_slices.coverage).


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
        "Low-coverage taxon rule, regularisation donor, and coverage ",
        "category thresholds"
      ),
      name = "config_temporal_slice_coverage",
      command = load_active_config_value(
        value = base::c("temporal_slices", "coverage")
      ),
      cue = targets::tar_cue(mode = "always")
    )
  )
