#----------------------------------------------------------#
#
#                 Vegetation Co-occurrence
#
#         {targets} pipe: Trait QC and corrections
#
#                       O. Mottl
#                         2026
#
#----------------------------------------------------------#
# Resolves the trait-correction folder of the VegVault release, checks one
# approved unit per trait domain, applies version-guarded source scaling,
# builds the raw-stage review queue, enforces complete human approval,
# applies residual exact selectors, and exposes source- and decision-level
# audits.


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

pipe_segment_traits_qc <-
  list(
    # The reviewed correction files of each VegVault release live in their
    #   own folder; another release stops here until its folder exists
    targets::tar_target(
      description = "Resolve the trait-correction folder of the release",
      name = dir_trait_corrections,
      command = resolve_trait_correction_directory(
        vegvault_version = purrr::chuck(
          config_vegvault_release,
          "vegvault_version"
        ),
        dir_trait_corrections = here::here(
          "Data/Input/Trait_corrections"
        )
      )
    ),

    targets::tar_target(
      description = "Track the reviewed trait-domain unit table",
      name = file_trait_domain_units,
      command = base::file.path(
        dir_trait_corrections,
        "trait_domain_units.csv"
      ),
      format = "file"
    ),

    targets::tar_target(
      description = "Load the reviewed trait-domain unit table",
      name = data_trait_domain_units,
      command = load_trait_domain_units(
        path_trait_domain_units = file_trait_domain_units
      )
    ),

    targets::tar_target(
      description = "GUARD: one approved unit per trait domain",
      name = data_trait_domain_units_validated,
      command = validate_trait_domain_units(
        data_trait_domain_units = data_trait_domain_units,
        data_trait_records = data_traits_raw,
        path_vegvault = here::here("Data/Input/VegVault.sqlite"),
        data_vegvault_release = config_vegvault_release
      )
    ),

    targets::tar_target(
      description = "Track approved VegVault source-scale rules",
      name = file_trait_source_scale_rules,
      command = base::file.path(
        dir_trait_corrections,
        "trait_source_scale_rules.csv"
      ),
      format = "file"
    ),

    targets::tar_target(
      description = "Load VegVault source-scale rules",
      name = data_trait_source_scale_rules,
      command = load_trait_source_scale_rules(
        path_trait_source_scale_rules =
          file_trait_source_scale_rules
      )
    ),

    targets::tar_target(
      description = "GUARD: validate VegVault source-scale rules",
      name = data_trait_source_scale_rules_validated,
      command = validate_trait_source_scale_rules(
        data_trait_source_scale_rules =
          data_trait_source_scale_rules,
        data_trait_records = data_traits_raw,
        path_vegvault = here::here("Data/Input/VegVault.sqlite"),
        data_vegvault_release = config_vegvault_release
      )
    ),

    targets::tar_target(
      description = "Apply approved VegVault source-scale rules",
      name = list_trait_source_scale_application,
      command = prepare_trait_records_by_source_rules(
        data_trait_records = data_traits_raw,
        data_trait_source_scale_rules =
          data_trait_source_scale_rules_validated
      )
    ),

    targets::tar_target(
      description = "Expose source-scaled trait records",
      name = data_traits_source_scaled,
      command = purrr::chuck(
        list_trait_source_scale_application,
        "data_trait_records_source_scaled"
      )
    ),

    targets::tar_target(
      description = "Expose source-scale rule audit",
      name = data_trait_source_scale_rule_audit,
      command = purrr::chuck(
        list_trait_source_scale_application,
        "data_source_scale_rule_audit"
      )
    ),

    targets::tar_target(
      description = "Expose source-scale record audit",
      name = data_trait_source_scale_record_audit,
      command = purrr::chuck(
        list_trait_source_scale_application,
        "data_source_scale_record_audit"
      )
    ),

    targets::tar_target(
      description = "Expose records removed by source exclusion rules",
      name = data_trait_source_exclusion_record_audit,
      command = purrr::chuck(
        list_trait_source_scale_application,
        "data_source_exclusion_record_audit"
      )
    ),

    targets::tar_target(
      description = "Generate the durable raw trait QC report",
      name = list_trait_quality_control_report,
      command = write_trait_quality_control_report(
        data_trait_records = data_traits_source_scaled,
        path_trait_corrections = base::file.path(
          dir_trait_corrections,
          "trait_review_decisions_raw.csv"
        ),
        path_trait_quality_control_report = here::here(
          "Outputs/Reports/Trait_corrections/raw/",
          "trait_quality_control_report_raw.csv"
        )
      )
    ),

    targets::tar_target(
      description = "Track the immutable review submission CSV",
      name = file_review_submission,
      command = here::here(
        "Data/Input/Trait_corrections/Review_submission/",
        "trait_manual_corrections.csv"
      ),
      format = "file"
    ),

    targets::tar_target(
      description = "Recover submitted taxon-domain review keys",
      name = data_review_submission_candidates,
      command = load_review_submission_candidates(
        path_review_submission = file_review_submission
      )
    ),

    targets::tar_target(
      description = "Build raw trait review candidates",
      name = data_trait_review_candidates_raw,
      command = build_trait_review_candidates(
        data_trait_records = data_traits_source_scaled,
        data_source_candidates =
          dplyr::bind_rows(
            data_review_submission_candidates,
            data_trait_review_decisions_raw |>
              dplyr::transmute(
                taxon_name = .data[["taxon_name"]],
                trait_domain_name =
                  .data[["trait_domain_name"]],
                source_reference = stringr::str_c(
                  "canonical_decision:",
                  .data[["decision_id"]]
                )
              )
          ),
        review_stage = "raw"
      )
    ),

    targets::tar_target(
      description = "Write the generated raw trait review queue",
      name = file_trait_review_candidates_raw,
      command = save_trait_review_candidates(
        data_trait_review_candidates =
          data_trait_review_candidates_raw,
        path_trait_review_candidates = here::here(
          "Data/Temp/Trait_corrections/raw/",
          "trait_review_candidates.csv"
        )
      ),
      format = "file"
    ),

    targets::tar_target(
      description = "Track raw trait review decisions",
      name = file_trait_review_decisions_raw,
      command = base::file.path(
        dir_trait_corrections,
        "trait_review_decisions_raw.csv"
      ),
      format = "file"
    ),

    targets::tar_target(
      description = "Load raw trait review decisions",
      name = data_trait_review_decisions_raw,
      command = load_trait_review_decisions(
        path_trait_review_decisions =
          file_trait_review_decisions_raw
      )
    ),

    targets::tar_target(
      description = "GUARD: validate complete raw trait review",
      name = data_trait_review_decisions_raw_validated,
      command = validate_trait_review_decisions(
        data_trait_review_decisions =
          data_trait_review_decisions_raw,
        data_trait_records = data_traits_source_scaled,
        data_trait_review_candidates =
          data_trait_review_candidates_raw,
        data_trait_source_scale_record_audit =
          data_trait_source_scale_record_audit
      )
    ),

    targets::tar_target(
      description = "Apply approved raw trait review decisions",
      name = list_trait_review_application_raw,
      command = apply_trait_review_decisions(
        data_trait_records = data_traits_source_scaled,
        data_trait_review_decisions =
          data_trait_review_decisions_raw_validated,
        data_trait_source_scale_record_audit =
          data_trait_source_scale_record_audit
      )
    ),

    targets::tar_target(
      description = "Expose corrected raw trait records",
      name = data_traits_corrected,
      command = purrr::chuck(
        list_trait_review_application_raw,
        "data_trait_records_corrected"
      )
    ),

    targets::tar_target(
      description = "Expose the raw per-decision application audit",
      name = data_trait_review_application_audit_raw,
      command = purrr::chuck(
        list_trait_review_application_raw,
        "data_correction_audit"
      )
    ),

    targets::tar_target(
      description = "Write the durable source-scaling audit report",
      name = files_trait_source_scale_report,
      command = save_trait_source_scale_report(
        data_trait_source_scale_rule_audit =
          data_trait_source_scale_rule_audit,
        data_trait_source_scale_record_audit =
          data_trait_source_scale_record_audit,
        data_trait_review_application_audit =
          data_trait_review_application_audit_raw,
        vegvault_version = purrr::chuck(
          config_vegvault_release,
          "vegvault_version"
        ),
        path_report = here::here(
          "Outputs/Reports/Trait_corrections/raw/",
          "trait_source_scale_report.md"
        ),
        path_taxon_counts = here::here(
          "Outputs/Reports/Trait_corrections/raw/",
          "trait_source_scale_taxon_counts.csv"
        )
      ),
      format = "file"
    )
  )
