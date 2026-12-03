#' @title Prepare Trait Records by Source Rules
#' @description
#' Prepares trait records with the approved source rules: `"scale"` rules
#' multiply the selected trait values, `"exclude"` rules remove the
#' selected records. Each changed or removed record is recorded with its
#' stable VegVault identifiers.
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
#' rejects approved rules that select the same record. The list element
#' names keep the word "scale" because the pipeline targets that expose
#' them are persisted under those names; they hold scaled and excluded
#' records alike.
#' @seealso [validate_trait_source_scale_rules()],
#'   [save_trait_source_scale_report()]
#' @export
prepare_trait_records_by_source_rules <- function(
    data_trait_records,
    data_trait_source_scale_rules) {
  assertthat::assert_that(
    base::is.data.frame(data_trait_records),
    base::is.data.frame(data_trait_source_scale_rules),
    msg = "Trait records and source rules must be data frames."
  )
  record_id_columns <-
    base::c("dataset_id", "sample_id", "trait_id", "taxon_id")
  vec_record_audit_columns <-
    base::c(
      record_id_columns,
      "taxon_name",
      "data_source_id",
      "trait_domain_name",
      "trait_name"
    )
  required_record_columns <-
    base::c(vec_record_audit_columns, "trait_value")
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
    stringr::str_c(
      data_trait_records[["dataset_id"]],
      data_trait_records[["sample_id"]],
      data_trait_records[["trait_id"]],
      data_trait_records[["taxon_id"]],
      sep = "|"
    )
  assertthat::assert_that(
    !base::any(base::is.na(vec_record_keys)),
    !base::anyDuplicated(vec_record_keys),
    msg = "Source scaling requires unique record identifiers."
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
  data_approved_rules <-
    data_trait_source_scale_rules |>
    dplyr::mutate(
      !!!list_rule_defaults[vec_missing_rule_columns]
    ) |>
    dplyr::filter(.data[["review_status"]] == "approved")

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
    data_trait_records[0L, vec_record_audit_columns, drop = FALSE] |>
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

  # Each rule selects its records from the untouched input; a rule without
  #   a trait name or dataset matches every trait name or dataset
  list_rule_results <-
    base::seq_len(base::nrow(data_approved_rules)) |>
    purrr::map(
      .f = ~ {
        data_rule <-
          data_approved_rules[.x, , drop = FALSE]
        rule_id <-
          data_rule[["source_scale_rule_id"]][[1L]]
        trait_name <-
          data_rule[["trait_name"]][[1L]]
        dataset_id <-
          data_rule[["dataset_id"]][[1L]]
        rule_action <-
          data_rule[["rule_action"]][[1L]]
        flag_any_trait_name <-
          base::is.na(trait_name) || trait_name == ""
        flag_any_dataset <-
          base::is.na(dataset_id)
        flag_exclude <-
          base::identical(x = rule_action, y = "exclude")
        vec_is_match_raw <-
          data_trait_records[["data_source_id"]] ==
            data_rule[["data_source_id"]][[1L]] &
          data_trait_records[["trait_domain_name"]] ==
            data_rule[["trait_domain_name"]][[1L]] &
          (
            flag_any_trait_name |
              data_trait_records[["trait_name"]] == trait_name
          ) &
          (
            flag_any_dataset |
              data_trait_records[["dataset_id"]] == dataset_id
          )
        vec_is_match <-
          dplyr::coalesce(vec_is_match_raw, FALSE)
        scale_factor <-
          dplyr::if_else(
            condition = flag_exclude,
            true = NA_real_,
            false = base::as.double(data_rule[["scale_factor"]][[1L]])
          )
        vec_values_before <-
          data_trait_records[["trait_value"]][vec_is_match]
        vec_values_after <-
          vec_values_before * scale_factor
        vec_audit_record_ids <-
          vec_record_keys[vec_is_match] |>
          purrr::map_chr(
            .f = ~ digest::digest(
              object = .x,
              algo = "sha256",
              serialize = FALSE
            )
          )
        data_matched_columns <-
          data_trait_records[vec_is_match, , drop = FALSE] |>
          dplyr::select(dplyr::all_of(vec_record_audit_columns)) |>
          dplyr::mutate(
            source_scale_record_id = vec_audit_record_ids,
            source_scale_rule_id = rule_id,
            .before = 1L
          )
        n_matched <-
          base::as.integer(base::sum(vec_is_match))
        n_excluded <-
          base::as.integer(base::sum(vec_is_match & flag_exclude))
        value_min_after <-
          dplyr::if_else(
            condition = flag_exclude,
            true = NA_real_,
            false = base::min(vec_values_after)
          )
        value_max_after <-
          dplyr::if_else(
            condition = flag_exclude,
            true = NA_real_,
            false = base::max(vec_values_after)
          )
        res <-
          base::list(
            is_excluded = vec_is_match & flag_exclude,
            is_scaled = vec_is_match & !flag_exclude,
            scale_factor = scale_factor,
            data_rule_audit = tibble::tibble(
              source_scale_rule_id = rule_id,
              data_source_id = data_rule[["data_source_id"]][[1L]],
              dataset_id = base::as.integer(dataset_id),
              trait_domain_name = data_rule[["trait_domain_name"]][[1L]],
              trait_name = trait_name,
              rule_action = rule_action,
              scale_factor = scale_factor,
              n_matched = n_matched,
              n_scaled = n_matched - n_excluded,
              n_excluded = n_excluded,
              value_min_before = base::min(vec_values_before),
              value_max_before = base::max(vec_values_before),
              value_min_after = value_min_after,
              value_max_after = value_max_after
            ),
            data_record_audit = data_matched_columns |>
              dplyr::mutate(
                trait_value_before = vec_values_before,
                trait_value_after = vec_values_after,
                scale_factor = scale_factor
              ) |>
              dplyr::filter(!flag_exclude),
            data_exclusion_audit = data_matched_columns |>
              dplyr::mutate(trait_value = vec_values_before) |>
              dplyr::filter(flag_exclude)
          )
        res
      }
    )

  vec_is_excluded <-
    list_rule_results |>
    purrr::map(.f = "is_excluded") |>
    purrr::reduce(
      .f = ~ .x | .y,
      .init = base::rep(
        x = FALSE,
        times = base::nrow(data_trait_records)
      )
    )
  vec_record_scale_factor <-
    list_rule_results |>
    purrr::reduce(
      .f = ~ base::replace(
        x = .x,
        list = purrr::chuck(.y, "is_scaled"),
        values = purrr::chuck(.y, "scale_factor")
      ),
      .init = base::rep(
        x = 1,
        times = base::nrow(data_trait_records)
      )
    )
  data_corrected <-
    data_trait_records |>
    dplyr::mutate(
      trait_value = .data[["trait_value"]] * vec_record_scale_factor
    ) |>
    dplyr::filter(!vec_is_excluded)
  data_rule_audit <-
    dplyr::bind_rows(
      data_rule_audit_template,
      list_rule_results |> purrr::map(.f = "data_rule_audit")
    )
  data_record_audit <-
    dplyr::bind_rows(
      data_record_audit_template,
      list_rule_results |> purrr::map(.f = "data_record_audit")
    )
  data_exclusion_audit <-
    dplyr::bind_rows(
      data_exclusion_audit_template,
      list_rule_results |> purrr::map(.f = "data_exclusion_audit")
    )

  res <-
    base::list(
      data_trait_records_source_scaled = data_corrected,
      data_source_scale_rule_audit = data_rule_audit,
      data_source_scale_record_audit = data_record_audit,
      data_source_exclusion_record_audit = data_exclusion_audit
    )
  return(res)
}
