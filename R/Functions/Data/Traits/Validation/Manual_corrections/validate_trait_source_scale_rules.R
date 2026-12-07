#' @title Validate Trait Source Scale Rules
#' @description
#' Stops with an error unless source rules match the VegVault release,
#' source metadata, selectors, and expected record counts exactly. A rule
#' either scales or excludes the records it selects.
#' @param data_trait_source_scale_rules
#' Rules loaded by [load_trait_source_scale_rules()]. A rule set with no
#' rows is valid. Without the `dataset_id` and `rule_action` columns, every
#' rule scales a whole source.
#' @param data_trait_records
#' Untouched extracted trait records containing `data_source_id`, and
#' `dataset_id` when a rule selects a dataset. Records without a data
#' source (`NA`) match no rule.
#' @param path_vegvault
#' Character scalar path to the VegVault SQLite database.
#' @param data_vegvault_release
#' A one-row data frame with the VegVault release record the pipeline
#' built from the same file (the `config_vegvault_release` target), as
#' returned by [load_vegvault_database_version()].
#' @return
#' The validated source-scale rule tibble.
#' @details
#' [validate_vegvault_release()] first confirms that the file holds the
#' release in `data_vegvault_release`. Every rule must then name that
#' release in `vegvault_version`. The source descriptions are read from
#' the file with a read-only connection.
#'
#' A `"scale"` rule needs a positive finite `scale_factor`; an
#' `"exclude"` rule must leave it blank. `dataset_id`, when given,
#' restricts the rule to one dataset of the source. The rule identifier is
#' the SHA-256 of `vegvault_version|data_source_id|trait_domain_name|`
#' `trait_name|scale_factor`; for an exclusion rule or a rule with a
#' dataset selector, `|rule_action|dataset_id` is appended, so the
#' identifiers of earlier whole-source scale rules are unchanged.
#' @seealso [load_trait_source_scale_rules()],
#'   [prepare_trait_records_by_source_rules()], [validate_vegvault_release()]
#' @export
validate_trait_source_scale_rules <- function(
    data_trait_source_scale_rules,
    data_trait_records,
    path_vegvault,
    data_vegvault_release) {
  assertthat::assert_that(
    base::is.data.frame(data_trait_source_scale_rules),
    base::is.data.frame(data_trait_records),
    base::is.character(path_vegvault),
    base::length(path_vegvault) == 1L,
    base::file.exists(path_vegvault),
    msg = "Source rules, records, and VegVault path are invalid."
  )
  rule_columns <-
    base::c(
      "source_scale_rule_id",
      "vegvault_version",
      "data_source_id",
      "expected_data_source_desc",
      "trait_domain_name",
      "trait_name",
      "scale_factor",
      "expected_match_count",
      "rationale",
      "evidence_reference",
      "review_status",
      "reviewer",
      "reviewed_at"
    )
  record_columns <-
    base::c(
      "data_source_id",
      "trait_domain_name",
      "trait_value"
    )
  assertthat::assert_that(
    base::all(rule_columns %in% base::names(data_trait_source_scale_rules)),
    base::all(record_columns %in% base::names(data_trait_records)),
    msg = "Source-scale inputs are missing required columns."
  )

  # Rule files without the dataset and action columns scale whole sources
  list_rule_defaults <-
    base::list(
      dataset_id = NA_integer_,
      rule_action = "scale"
    )
  vec_missing_rule_columns <-
    base::setdiff(
      x = base::names(list_rule_defaults),
      y = base::names(data_trait_source_scale_rules)
    )
  data_rules_checked <-
    data_trait_source_scale_rules |>
    dplyr::mutate(
      !!!list_rule_defaults[vec_missing_rule_columns]
    )

  validate_vegvault_release(
    path_to_vegvault = path_vegvault,
    data_vegvault_release = data_vegvault_release
  )

  character_columns <-
    base::c(
      "source_scale_rule_id",
      "vegvault_version",
      "expected_data_source_desc",
      "trait_domain_name",
      "trait_name",
      "rule_action",
      "rationale",
      "evidence_reference",
      "review_status",
      "reviewer",
      "reviewed_at"
    )
  has_edge_whitespace <-
    data_rules_checked[character_columns] |>
    purrr::map_lgl(
      .f = ~ {
        base::any(
          !base::is.na(.x) &
            .x != stringr::str_trim(.x),
          na.rm = TRUE
        )
      }
    )
  if (
    base::any(has_edge_whitespace)
  ) {
    cli::cli_abort("Trait source scale rules contain edge whitespace.")
  }

  required_text_columns <-
    base::c(
      "source_scale_rule_id",
      "vegvault_version",
      "expected_data_source_desc",
      "trait_domain_name",
      "rule_action",
      "rationale",
      "evidence_reference",
      "review_status"
    )
  has_missing_text <-
    data_rules_checked[required_text_columns] |>
    purrr::map_lgl(
      .f = ~ {
        base::any(base::is.na(.x) | .x == "")
      }
    )
  if (
    base::any(has_missing_text)
  ) {
    cli::cli_abort("Required source-scale rule text cannot be blank.")
  }

  allowed_statuses <- base::c("proposed", "approved", "rejected")
  if (
    base::any(
      !data_rules_checked[["review_status"]] %in%
        allowed_statuses
    )
  ) {
    cli::cli_abort("Source-scale review status is invalid.")
  }
  needs_human_metadata <-
    data_rules_checked[["review_status"]] %in%
      base::c("approved", "rejected")
  reviewer <- data_rules_checked[["reviewer"]]
  reviewed_at <- data_rules_checked[["reviewed_at"]]
  invalid_human_metadata <-
    needs_human_metadata &
    (
      base::is.na(reviewer) |
        reviewer == "" |
        base::is.na(reviewed_at) |
        !stringr::str_detect(reviewed_at, "^\\d{4}-\\d{2}-\\d{2}$") |
        base::is.na(
          base::suppressWarnings(base::as.Date(reviewed_at))
        )
    )
  if (
    base::any(invalid_human_metadata)
  ) {
    cli::cli_abort(
      "Human-reviewed source rules require reviewer and review date."
    )
  }
  if (
    base::any(
      !data_rules_checked[["rule_action"]] %in%
        base::c("scale", "exclude")
    )
  ) {
    cli::cli_abort("Source rule action must be scale or exclude.")
  }
  vec_is_scale_rule <-
    data_rules_checked[["rule_action"]] == "scale"
  vec_scale_factor <-
    data_rules_checked[["scale_factor"]]
  if (
    base::any(
      vec_is_scale_rule &
        (
          base::is.na(vec_scale_factor) |
            !base::is.finite(vec_scale_factor) |
            vec_scale_factor <= 0
        )
    )
  ) {
    cli::cli_abort("Source rules require a positive finite scale factor.")
  }
  if (
    base::any(!vec_is_scale_rule & !base::is.na(vec_scale_factor))
  ) {
    cli::cli_abort("Exclusion rules must leave the scale factor blank.")
  }
  vec_dataset_id <-
    data_rules_checked[["dataset_id"]]
  if (
    base::any(!base::is.na(vec_dataset_id) & vec_dataset_id <= 0L)
  ) {
    cli::cli_abort("Source rule dataset selectors must be positive.")
  }
  if (
    base::any(!base::is.na(vec_dataset_id)) &&
      !"dataset_id" %in% base::names(data_trait_records)
  ) {
    cli::cli_abort(
      "A source rule dataset selector needs records with dataset_id."
    )
  }
  if (
    base::any(
      base::is.na(
        data_rules_checked[["expected_match_count"]]
      ) |
        data_rules_checked[["expected_match_count"]] <= 0L
    )
  ) {
    cli::cli_abort("Source rules require a positive expected count.")
  }

  connection_vegvault <-
    DBI::dbConnect(
      drv = RSQLite::SQLite(),
      dbname = path_vegvault,
      flags = RSQLite::SQLITE_RO
    )
  base::on.exit(
    DBI::dbDisconnect(connection_vegvault),
    add = TRUE
  )
  release_version <- data_vegvault_release[["vegvault_version"]][[1L]]
  if (
    base::any(
      data_rules_checked[["vegvault_version"]] !=
        release_version
    )
  ) {
    cli::cli_abort(
      c(
        "Source-scale rule version does not match the VegVault release.",
        "i" = "The release is {.val {release_version}}."
      )
    )
  }
  data_source_lookup <-
    DBI::dbGetQuery(
      connection_vegvault,
      "SELECT data_source_id, data_source_desc FROM DatasetSourcesID"
    )
  source_index <-
    base::match(
      data_rules_checked[["data_source_id"]],
      data_source_lookup[["data_source_id"]]
    )
  invalid_source <-
    base::is.na(source_index) |
    data_rules_checked[["expected_data_source_desc"]] !=
      data_source_lookup[["data_source_desc"]][source_index]
  if (
    base::any(invalid_source)
  ) {
    cli::cli_abort(
      "A source-scale rule does not match the exact source description."
    )
  }

  valid_hash <- "^[0-9a-f]{64}$"
  if (
    base::any(
      !stringr::str_detect(
        data_rules_checked[["source_scale_rule_id"]],
        valid_hash
      )
    ) ||
      base::anyDuplicated(
        data_rules_checked[["source_scale_rule_id"]]
      ) > 0L
  ) {
    cli::cli_abort("Source-scale rule identifiers must be unique hashes.")
  }
  vec_rule_keys_whole_source_scale <-
    stringr::str_c(
      data_rules_checked[["vegvault_version"]],
      data_rules_checked[["data_source_id"]],
      data_rules_checked[["trait_domain_name"]],
      tidyr::replace_na(
        data = data_rules_checked[["trait_name"]],
        replace = ""
      ),
      tidyr::replace_na(
        data = base::as.character(vec_scale_factor),
        replace = ""
      ),
      sep = "|"
    )
  vec_rule_keys <-
    dplyr::if_else(
      condition = vec_is_scale_rule & base::is.na(vec_dataset_id),
      true = vec_rule_keys_whole_source_scale,
      false = stringr::str_c(
        vec_rule_keys_whole_source_scale,
        data_rules_checked[["rule_action"]],
        tidyr::replace_na(
          data = base::as.character(vec_dataset_id),
          replace = ""
        ),
        sep = "|"
      )
    )
  vec_expected_hashes <-
    purrr::map_chr(
      vec_rule_keys,
      ~ digest::digest(
        .x,
        algo = "sha256",
        serialize = FALSE
      )
    )
  if (
    !base::identical(
      x = data_rules_checked[["source_scale_rule_id"]],
      y = vec_expected_hashes
    )
  ) {
    cli::cli_abort("Source-scale rule hashes do not match their contract.")
  }

  # Records without a trait-name or dataset column match only rules that
  #   select any trait name or dataset
  vec_record_trait_name <-
    purrr::pluck(
      data_trait_records,
      "trait_name",
      .default = NA_character_
    )
  vec_record_dataset_id <-
    purrr::pluck(
      data_trait_records,
      "dataset_id",
      .default = NA_integer_
    )
  matched_record_ids <-
    base::vector(
      "list",
      base::nrow(data_rules_checked)
    )
  for (
    rule_index in
      base::seq_len(base::nrow(data_rules_checked))
  ) {
    rule <-
      data_rules_checked[rule_index, , drop = FALSE]
    trait_name <- rule[["trait_name"]][[1L]]
    dataset_id <- rule[["dataset_id"]][[1L]]
    flag_any_trait_name <-
      base::is.na(trait_name) || trait_name == ""
    flag_any_dataset <-
      base::is.na(dataset_id)
    if (
      !flag_any_trait_name
    ) {
      assertthat::assert_that(
        "trait_name" %in% base::names(data_trait_records),
        msg = "A source trait-name selector cannot match records."
      )
    }
    # A rule without a trait name or dataset matches every one of them
    is_match_raw <-
      data_trait_records[["data_source_id"]] ==
        rule[["data_source_id"]][[1L]] &
      data_trait_records[["trait_domain_name"]] ==
        rule[["trait_domain_name"]][[1L]] &
      (
        flag_any_trait_name |
          vec_record_trait_name == trait_name
      ) &
      (
        flag_any_dataset |
          vec_record_dataset_id == dataset_id
      )
    matched_record_ids[[rule_index]] <-
      base::which(is_match_raw)
  }
  vec_match_counts <- base::lengths(matched_record_ids)
  if (
    base::any(vec_match_counts == 0L)
  ) {
    cli::cli_abort("Every source-scale rule must match current records.")
  }
  if (
    base::any(
      vec_match_counts !=
        data_rules_checked[["expected_match_count"]]
    )
  ) {
    cli::cli_abort("A source-scale rule has an unexpected count.")
  }
  approved_rules <-
    data_rules_checked[["review_status"]] == "approved"
  approved_record_ids <-
    base::unlist(matched_record_ids[approved_rules])
  if (
    base::anyDuplicated(approved_record_ids) > 0L
  ) {
    cli::cli_abort("Approved source-scale rules overlap.")
  }

  return(data_trait_source_scale_rules)
}
