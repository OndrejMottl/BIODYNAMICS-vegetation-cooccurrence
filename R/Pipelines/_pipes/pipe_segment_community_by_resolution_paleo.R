#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#        {targets} pipe: Community resolution routing
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Pipe segment that collapses community data to a taxonomic
#   resolution ("genus" or "family").
#
# This segment sits downstream of the community extract, taxonomy
#   classification, and paleo preprocess segments. It receives:
#
#   - data_community_plantae  (Plantae records with their original
#       taxon names; source of the "genus" and "family" resolutions)
#   - data_combined_classification_table  (shared)
#   - resolution_id  (injected by tarchetypes::tar_map())
#
# The "functional_type" resolution has its own segment,
#   pipe_segment_community_by_functional_type_paleo.R. Keeping the two
#   commands apart means the genus and family branches do not depend on
#   the functional-type classification file, so they can be built while
#   that classification is outdated or missing.
#
# All targets produced here are renamed by tar_map() with a
#   resolution suffix, e.g. data_community_analysis_subset_genus.
#
# NOTE: the community extract, taxonomy classification, and paleo
#   preprocess segments must be sourced BEFORE this segment so that
#   data_community_plantae and data_combined_classification_table are
#   already declared.


#----------------------------------------------------------#
# 0. Setup -----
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
# 1. Pipe definition -----
#----------------------------------------------------------#

pipe_segment_community_by_resolution_paleo <-
  list(

    # 1. Resolve community taxa to the target resolution
    # Taxonomic resolutions are classified from the Plantae records with
    #   their original names: the classification table maps original
    #   names only, so classifying the genus-level records again would
    #   drop every genus whose name was never recorded as such. For
    #   "genus" the result equals data_community_classified; the target
    #   is kept so that all resolutions have consistent target names
    #   after tar_map().
    targets::tar_target(
      description = stringr::str_c(
        "Resolve community taxa to the target taxonomic ",
        "resolution (resolution_id injected by tar_map())"
      ),
      name = "data_community_by_resolution",
      command = classify_taxonomic_resolution(
        data_source = data_community_plantae,
        data_classification_table = data_combined_classification_table,
        vec_taxonomic_resolution = resolution_id,
        verbose = FALSE
      )
    ),

    # This target name (data_community_analysis_subset) is the same as the
    #   one produced by pipe_segment_community_filter.R.  When used
    #   inside tar_map() it becomes data_community_analysis_subset_genus,
    #   data_community_analysis_subset_family, etc., and the downstream
    #   segments (alignment -> list_jsdm_variance_partition) reference the
    #   correct branch-suffixed version automatically.
    make_community_filter_targets("data_community_by_resolution")
  )
