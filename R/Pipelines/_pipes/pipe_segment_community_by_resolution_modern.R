#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#     {targets} pipe: Modern community resolution routing
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Pipe segment that collapses modern community data to a target
#   taxonomic or functional-type resolution.
#
# Taxonomic resolutions are classified from the Plantae records with
#   their original names (see resolve_modern_community_resolution()).


#----------------------------------------------------------#
# 1. Setup -----
#----------------------------------------------------------#

library(
  "here",
  quietly = TRUE,
  warn.conflicts = FALSE,
  verbose = FALSE
)

suppressMessages(
  suppressWarnings(
    source(
      here::here("R/___setup_project___.R")
    )
  )
)


#----------------------------------------------------------#
# 2. Pipe definition -----
#----------------------------------------------------------#

pipe_segment_community_by_resolution_modern <-
  list(
    targets::tar_target(
      description = stringr::str_c(
        "Resolve modern community taxa to the target taxonomic ",
        "or FT resolution (resolution_id injected by tar_map())"
      ),
      name = "data_community_by_resolution",
      command = resolve_modern_community_resolution(
        resolution_id = resolution_id,
        data_community_plantae = data_community_plantae,
        data_community_classified = data_community_classified,
        data_combined_classification_table =
          data_combined_classification_table,
        file_functional_type_classification_modern =
          file_functional_type_classification_modern
      )
    ),
    make_community_filter_targets(
      input_name = "data_community_by_resolution",
      minimum_proportion_expr = quote(
        config_minimal_relative_abundance_plots
      )
    )
  )
