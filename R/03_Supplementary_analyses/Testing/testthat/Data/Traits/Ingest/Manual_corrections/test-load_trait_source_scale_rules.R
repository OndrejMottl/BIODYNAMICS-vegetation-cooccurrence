testthat::test_that(
  "source scale rule loading enforces the canonical header",
  {
    path_rules <-
      base::tempfile(fileext = ".csv")
    readr::write_csv(
      tibble::tibble(wrong_column = "value"),
      file = path_rules
    )

    testthat::expect_error(
      load_trait_source_scale_rules(
        path_trait_source_scale_rules = path_rules
      ),
      regexp = "canonical columns"
    )
  }
)

testthat::test_that(
  "source scale rule loading returns canonical types",
  {
    path_rules <-
      base::tempfile(fileext = ".csv")
    readr::write_csv(
      tibble::tibble(
        source_scale_rule_id = character(),
        vegvault_version = character(),
        data_source_id = integer(),
        expected_data_source_desc = character(),
        trait_domain_name = character(),
        trait_name = character(),
        scale_factor = double(),
        expected_match_count = integer(),
        rationale = character(),
        evidence_reference = character(),
        review_status = character(),
        reviewer = character(),
        reviewed_at = character()
      ),
      file = path_rules
    )

    data_rules <-
      load_trait_source_scale_rules(
        path_trait_source_scale_rules = path_rules
      )

    testthat::expect_s3_class(data_rules, "tbl_df")
    testthat::expect_type(data_rules[["data_source_id"]], "integer")
    testthat::expect_type(data_rules[["scale_factor"]], "double")
  }
)

testthat::test_that(
  "source rule loading reads action and dataset columns",
  {
    path_rules <-
      base::tempfile(fileext = ".csv")
    readr::write_csv(
      tibble::tibble(
        source_scale_rule_id = "hash",
        vegvault_version = "2.0.0",
        data_source_id = 137L,
        expected_data_source_desc = "Leaf sizes",
        dataset_id = 2L,
        trait_domain_name = "Leaf Area",
        trait_name = NA_character_,
        rule_action = "exclude",
        scale_factor = NA_real_,
        expected_match_count = 2L,
        rationale = "Class values.",
        evidence_reference = "report",
        review_status = "approved",
        reviewer = "Reviewer",
        reviewed_at = "2026-12-02"
      ),
      file = path_rules,
      na = ""
    )

    data_rules <-
      load_trait_source_scale_rules(
        path_trait_source_scale_rules = path_rules
      )

    testthat::expect_type(data_rules[["dataset_id"]], "integer")
    testthat::expect_identical(data_rules[["dataset_id"]], 2L)
    testthat::expect_identical(data_rules[["rule_action"]], "exclude")
    testthat::expect_true(base::is.na(data_rules[["scale_factor"]]))
  }
)

testthat::test_that(
  "source rule loading reads the earlier header as whole-source scaling",
  {
    path_rules <-
      base::tempfile(fileext = ".csv")
    readr::write_csv(
      tibble::tibble(
        source_scale_rule_id = "hash",
        vegvault_version = "1.0.0",
        data_source_id = 294L,
        expected_data_source_desc = "BE_LOW",
        trait_domain_name = "Leaf Area",
        trait_name = NA_character_,
        scale_factor = 100,
        expected_match_count = 2L,
        rationale = "Units.",
        evidence_reference = "report",
        review_status = "approved",
        reviewer = "Reviewer",
        reviewed_at = "2026-08-28"
      ),
      file = path_rules,
      na = ""
    )

    data_rules <-
      load_trait_source_scale_rules(
        path_trait_source_scale_rules = path_rules
      )

    testthat::expect_identical(
      base::names(data_rules),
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
    )
    testthat::expect_identical(data_rules[["rule_action"]], "scale")
    testthat::expect_identical(data_rules[["dataset_id"]], NA_integer_)
  }
)
