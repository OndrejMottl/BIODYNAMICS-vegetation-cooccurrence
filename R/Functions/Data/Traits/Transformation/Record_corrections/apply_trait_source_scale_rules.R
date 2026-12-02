#' @title Apply Trait Source Scale Rules
#' @description
#' Applies approved source rules once: `"scale"` rules multiply the
#' selected trait values, `"exclude"` rules remove the selected records.
#' Each changed or removed record is recorded with its stable VegVault
#' identifiers.
#' @param data_trait_records
#' Untouched trait records containing source and record identifiers.
#' Records without a data source (`NA`) match no rule.
#' @param data_trait_source_scale_rules
#' Validated source rules. Rules that are not `approved` are ignored,
#' and the rule set may have no rows. Without the `rule_action` and
#' `dataset_id` columns, every rule scales a whole source.
#' @return
#' A named list with the source-corrected records
#' (`data_trait_records_source_scaled`), a rule-level audit
#' (`data_source_scale_rule_audit`), a record-level audit of scaled records
#' (`data_source_scale_record_audit`) and a record-level audit of excluded
#' records (`data_source_exclusion_record_audit`). Without approved rules,
#' the records are returned unchanged and the audits have no rows but the
#' same columns and types as when rules apply.
#' @details
#' Every rule selects records from the untouched input, so the order of
#' the rules does not matter; [validate_trait_source_scale_rules()]
#' rejects approved rules that select the same record.
#' @seealso [validate_trait_source_scale_rules()],
#'   [save_trait_source_scale_report()]
#' @export
apply_trait_source_scale_rules <- function(
    data_trait_records,
    data_trait_source_scale_rules) {
  assertthat::assert_that(
    base::is.data.frame(data_trait_records),
    base::is.data.frame(data_trait_source_scale_rules),
    msg = "Trait records and source rules must be data frames."
  )
  record_id_columns <-
    base::c("dataset_id", "sample_id", "trait_id", "taxon_id")
  required_record_columns <-
    base::c(
      record_id_columns,
      "taxon_name",
      "data_source_id",
      "trait_domain_name",
      "trait_name",
      "trait_value"
    )
  required_rule_columns <-
    base::c(
      "source_scale_rule_id",
      "data_source_id",
      "trait_domain_name",
      "trait_name",
      "scale_factor",
      "review_status"
    )
  assertthat::assert_that(
    base::all(required_record_columns %in% base::names(data_trait_records)),
    base::all(
      required_rule_columns %in%
        base::names(data_trait_source_scale_rules)
    ),
    msg = "Trait records or source rules are missing required columns."
  )
  vec_record_keys <-
    data_trait_records |>
    dplyr::transmute(
      record_key = stringr::str_c(
        .data[["dataset_id"]],
        .data[["sample_id"]],
        .data[["trait_id"]],
        .data[["taxon_id"]],
        sep = "|"
      )
    ) |>
    dplyr::pull("record_key")
  assertthat::assert_that(
    !base::any(base::is.na(vec_record_keys)),
    !base::anyDuplicated(vec_record_keys),
    msg = "Source scaling requires unique record identifiers."
  )

  # Rules written before exclusion rules existed scale whole sources
  data_rules <- data_trait_source_scale_rules
  if (
    !"dataset_id" %in% base::names(data_rules)
  ) {
    data_rules[["dataset_id"]] <- NA_integer_
  }
  if (
    !"rule_action" %in% base::names(data_rules)
  ) {
    data_rules[["rule_action"]] <- "scale"
  }
  data_approved_rules <-
    data_rules |>
    dplyr::filter(.data[["review_status"]] == "approved")
  data_corrected <- data_trait_records
  is_excluded <- base::rep(FALSE, base::nrow(data_trait_records))

  # Typed templates give the audits the same columns and types when no
  #   approved rule applies, so later steps never see a column-less table
  data_rule_audit_template <-
    tibble::tibble(
      source_scale_rule_id = base::character(),
      data_source_id =
        data_trait_source_scale_rules[["data_source_id"]][0L],
      dataset_id = base::integer(),
      trait_domain_name = base::character(),
      trait_name = base::character(),
      rule_action = base::character(),
      scale_factor = base::numeric(),
      n_matched = base::integer(),
      n_scaled = base::integer(),
      n_excluded = base::integer(),
      value_min_before = base::numeric(),
      value_max_before = base::numeric(),
      value_min_after = base::numeric(),
      value_max_after = base::numeric()
    )
  data_record_columns_template <-
    data_trait_records[
      0L,
      base::c(
        record_id_columns,
        "taxon_name",
        "data_source_id",
        "trait_domain_name",
        "trait_name"
      ),
      drop = FALSE
    ] |>
    tibble::as_tibble()
  data_record_audit_template <-
    tibble::tibble(
      source_scale_record_id = base::character(),
      source_scale_rule_id = base::character()
    ) |>
    dplyr::bind_cols(data_record_columns_template) |>
    dplyr::mutate(
      trait_value_before = base::numeric(),
      trait_value_after = base::numeric(),
      scale_factor = base::numeric()
    )
  data_exclusion_audit_template <-
    tibble::tibble(
      source_scale_record_id = base::character(),
      source_scale_rule_id = base::character()
    ) |>
    dplyr::bind_cols(data_record_columns_template) |>
    dplyr::mutate(
      trait_value = base::numeric()
    )

  rule_audit_rows <-
    base::vector("list", base::nrow(data_approved_rules))
  record_audit_rows <-
    base::vector("list", base::nrow(data_approved_rules))
  exclusion_audit_rows <-
    base::vector("list", base::nrow(data_approved_rules))

  for (
    rule_index in base::seq_len(base::nrow(data_approved_rules))
  ) {
    rule <- data_approved_rules[rule_index, , drop = FALSE]
    is_match <-
      data_trait_records[["data_source_id"]] ==
        rule[["data_source_id"]][[1L]] &
      data_trait_records[["trait_domain_name"]] ==
        rule[["trait_domain_name"]][[1L]]
    trait_name <- rule[["trait_name"]][[1L]]
    if (
      !base::is.na(trait_name) && trait_name != ""
    ) {
      is_match <-
        is_match & data_trait_records[["trait_name"]] == trait_name
    }
    dataset_id <- rule[["dataset_id"]][[1L]]
    if (
      !base::is.na(dataset_id)
    ) {
      is_match <-
        is_match & data_trait_records[["dataset_id"]] == dataset_id
    }
    is_match[base::is.na(is_match)] <- FALSE
    rule_action <- rule[["rule_action"]][[1L]]
    flag_exclude <- base::identical(rule_action, "exclude")
    values_before <- data_trait_records[["trait_value"]][is_match]
    vec_audit_record_ids <-
      purrr::map_chr(
        vec_record_keys[is_match],
        ~ digest::digest(
          .x,
          algo = "sha256",
          serialize = FALSE
        )
      )
    data_matched_columns <-
      data_trait_records[is_match, , drop = FALSE] |>
      dplyr::transmute(
        source_scale_rule_id =
          rule[["source_scale_rule_id"]][[1L]],
        dplyr::across(dplyr::all_of(record_id_columns)),
        taxon_name = .data[["taxon_name"]],
        data_source_id = .data[["data_source_id"]],
        trait_domain_name = .data[["trait_domain_name"]],
        trait_name = .data[["trait_name"]]
      ) |>
      dplyr::mutate(
        source_scale_record_id = vec_audit_record_ids,
        .before = 1L
      )

    if (
      flag_exclude
    ) {
      scale_factor <- NA_real_
      values_after <- base::rep(NA_real_, base::length(values_before))
      is_excluded <- is_excluded | is_match
      exclusion_audit_rows[[rule_index]] <-
        data_matched_columns |>
        dplyr::mutate(trait_value = values_before)
    } else {
      scale_factor <- rule[["scale_factor"]][[1L]]
      values_after <- values_before * scale_factor
      data_corrected[["trait_value"]][is_match] <- values_after
      record_audit_rows[[rule_index]] <-
        data_matched_columns |>
        dplyr::mutate(
          trait_value_before = values_before,
          trait_value_after = values_after,
          scale_factor = scale_factor
        )
    }

    n_matched <- base::as.integer(base::sum(is_match))
    rule_audit_rows[[rule_index]] <-
      tibble::tibble(
        source_scale_rule_id =
          rule[["source_scale_rule_id"]][[1L]],
        data_source_id = rule[["data_source_id"]][[1L]],
        dataset_id = base::as.integer(dataset_id),
        trait_domain_name = rule[["trait_domain_name"]][[1L]],
        trait_name = rule[["trait_name"]][[1L]],
        rule_action = rule_action,
        scale_factor = scale_factor,
        n_matched = n_matched,
        n_scaled = if (flag_exclude) 0L else n_matched,
        n_excluded = if (flag_exclude) n_matched else 0L,
        value_min_before = base::min(values_before),
        value_max_before = base::max(values_before),
        value_min_after = if (flag_exclude) {
          NA_real_
        } else {
          base::min(values_after)
        },
        value_max_after = if (flag_exclude) {
          NA_real_
        } else {
          base::max(values_after)
        }
      )
  }

  data_corrected <- data_corrected[!is_excluded, , drop = FALSE]
  data_rule_audit <-
    dplyr::bind_rows(
      data_rule_audit_template,
      rule_audit_rows
    )
  data_record_audit <-
    dplyr::bind_rows(
      data_record_audit_template,
      record_audit_rows
    )
  data_exclusion_audit <-
    dplyr::bind_rows(
      data_exclusion_audit_template,
      exclusion_audit_rows
    )
  return(
    base::list(
      data_trait_records_source_scaled = data_corrected,
      data_source_scale_rule_audit = data_rule_audit,
      data_source_scale_record_audit = data_record_audit,
      data_source_exclusion_record_audit = data_exclusion_audit
    )
  )
}
