#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#   {targets} pipe: Tuning branch work items per time slice
#
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Defines the temporal pipeline's own version of the tuning branch target of
#   pipe_segment_model_cross_validation_execution. A time slice whose data
#   stop upstream (for example too few samples) reaches this target as NULL,
#   because the pipeline stores errored targets as NULL. Mapping over NULL
#   would stop the whole build, so the slice gets one non-fitting sentinel
#   branch instead and the other slices are still built.
# The spatial pipelines keep the shared definition, so their stores are not
#   affected.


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

pipe_segment_model_cross_validation_branch_for_slice <-
  base::list(
    targets::tar_target(
      description = stringr::str_c(
        "Guarantee a branch without materializing a model fit, ",
        "also for a slice whose data stopped upstream"
      ),
      name = "data_sjsdm_tuning_branch_work_items",
      command = build_sjsdm_tuning_branch_work_items_for_slice(
        data_work_items = data_sjsdm_tuning_work_items
      ),
      iteration = "vector"
    )
  )
