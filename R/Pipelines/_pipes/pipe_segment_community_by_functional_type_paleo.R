#----------------------------------------------------------#
#
#
#                 Vegetation Co-occurrence
#
#    {targets} pipe: Community functional-type resolution
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Pipe segment that collapses fossil community data to functional
#   types. It is the "functional_type" counterpart of
#   pipe_segment_community_by_resolution_paleo.R and produces the same
#   target names, so the downstream per-resolution segments are shared.
#
# It receives:
#
#   - data_community_classified  (produced by the community data
#       segment at the config-level resolution, typically "genus")
#   - file_functional_type_classification_paleo  (tar_file target;
#       tracked path to the FT classification for this continent)
#
# Only this segment reads the functional-type classification file. The
#   genus and family branches therefore do not depend on it.
#
# Use it inside tarchetypes::tar_map() with
#   resolution_id = "functional_type"; tar_map() renames every target
#   with that suffix, e.g. data_community_analysis_subset_functional_type.
#
# NOTE: the community extract, taxonomy classification, and paleo
#   preprocess segments and the functional-type classification targets
#   must be sourced BEFORE this segment.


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

pipe_segment_community_by_functional_type_paleo <-
  list(

    # 1. Assign community taxa to functional types
    targets::tar_target(
      description = stringr::str_c(
        "Assign community taxa to the functional types of the ",
        "tracked FT classification file"
      ),
      name = "data_community_by_resolution",
      command = classify_to_functional_type(
        data_source = data_community_classified,
        data_functional_type_classification = qs2::qs_read(
          file_functional_type_classification_paleo
        )
      )
    ),

    # Same filter targets as the taxonomic segment, so that the downstream
    #   segments find data_community_analysis_subset_functional_type.
    make_community_filter_targets("data_community_by_resolution")
  )
