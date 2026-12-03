#' @title Load Trait Source Scale Rules
#' @description
#' Strictly loads the VegVault source-rule CSV of one release. A rule
#' either scales (`rule_action = "scale"`) or excludes (`"exclude"`) the
#' records of one data source and trait domain, optionally of one dataset.
#' @param path_trait_source_scale_rules
#' Character scalar path to a source-rule CSV.
#' @return
#' A typed tibble with the source-rule columns in their reference order,
#' including `dataset_id` and `rule_action`.
#' @details
#' A file may also leave out the `dataset_id` and `rule_action` columns,
#' as the VegVault 1.0.0 rule file does. Every rule of such a file scales
#' a whole source (`dataset_id = NA`, `rule_action = "scale"`).
#' @export
load_trait_source_scale_rules <- function(
    path_trait_source_scale_rules) {
  assertthat::assert_that(
    base::is.character(path_trait_source_scale_rules) &&
      base::length(path_trait_source_scale_rules) == 1L &&
      base::file.exists(path_trait_source_scale_rules),
    msg = "'path_trait_source_scale_rules' must identify an existing file."
  )

  canonical_columns <-
    base::c(
      "source_scale_rule_id",
      "vegvault_version",
      "data_source_id",
      "expected_data_source_desc",
      "dataset_id",
      "trait_domain_name",
      "trait_name",
      "rule_action",
      "scale_factor",
      "expected_match_count",
      "rationale",
      "evidence_reference",
      "review_status",
      "reviewer",
      "reviewed_at"
    )
  vec_earlier_columns <-
    canonical_columns[
      !canonical_columns %in% base::c("dataset_id", "rule_action")
    ]
  data_header <-
    readr::read_csv(
      path_trait_source_scale_rules,
      n_max = 0L,
      name_repair = "minimal",
      show_col_types = FALSE,
      progress = FALSE,
      trim_ws = FALSE
    )
  flag_canonical_header <-
    base::identical(
      x = base::names(data_header),
      y = canonical_columns
    )
  flag_earlier_header <-
    base::identical(
      x = base::names(data_header),
      y = vec_earlier_columns
    )
  if (
    !flag_canonical_header && !flag_earlier_header
  ) {
    cli::cli_abort(
      "Trait source scale rules must use canonical columns in order."
    )
  }

  list_rule_column_types <-
    base::list(
      source_scale_rule_id = readr::col_character(),
      vegvault_version = readr::col_character(),
      data_source_id = readr::col_integer(),
      expected_data_source_desc = readr::col_character(),
      dataset_id = readr::col_integer(),
      trait_domain_name = readr::col_character(),
      trait_name = readr::col_character(),
      rule_action = readr::col_character(),
      scale_factor = readr::col_double(),
      expected_match_count = readr::col_integer(),
      rationale = readr::col_character(),
      evidence_reference = readr::col_character(),
      review_status = readr::col_character(),
      reviewer = readr::col_character(),
      reviewed_at = readr::col_character()
    )
  rule_column_types <-
    rlang::exec(
      .fn = readr::cols,
      !!!list_rule_column_types[base::names(data_header)]
    )
  data_rules_read <-
    readr::read_csv(
      path_trait_source_scale_rules,
      col_types = rule_column_types,
      name_repair = "minimal",
      na = "",
      progress = FALSE,
      trim_ws = FALSE
    )
  if (
    base::nrow(readr::problems(data_rules_read)) > 0L
  ) {
    cli::cli_abort("Trait source scale rules contain parsing problems.")
  }

  # A file without the dataset and action columns scales whole sources
  list_rule_defaults <-
    base::list(
      dataset_id = NA_integer_,
      rule_action = "scale"
    )
  vec_missing_rule_columns <-
    base::setdiff(
      x = base::names(list_rule_defaults),
      y = base::names(data_rules_read)
    )
  res <-
    data_rules_read |>
    dplyr::mutate(
      !!!list_rule_defaults[vec_missing_rule_columns]
    ) |>
    dplyr::select(dplyr::all_of(canonical_columns))

  return(res)
}
