testthat::test_that(
  "source scaling changes all and only selected source records",
  {
    data_records <-
      tibble::tibble(
        dataset_id = base::c(1L, 2L, 3L),
        sample_id = base::c(11L, 12L, 13L),
        trait_id = base::c(21L, 22L, 23L),
        taxon_id = base::c(31L, 32L, 33L),
        taxon_name = base::c("A", "B", "C"),
        data_source_id = base::c(294L, 294L, 500L),
        trait_domain_name = "Leaf Area",
        trait_name = "leaf area",
        trait_value = base::c(1, 2, 3)
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = "rule-294",
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "",
        scale_factor = 100,
        review_status = "approved"
      )

    list_result <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules
      )
    data_corrected <-
      list_result[["data_trait_records_source_scaled"]]
    data_record_audit <-
      list_result[["data_source_scale_record_audit"]]

    testthat::expect_equal(
      data_corrected[["trait_value"]],
      base::c(100, 200, 3)
    )
    testthat::expect_equal(base::nrow(data_record_audit), 2L)
    testthat::expect_equal(
      data_record_audit[["trait_value_before"]],
      base::c(1, 2)
    )
    testthat::expect_equal(
      data_record_audit[["trait_value_after"]],
      base::c(100, 200)
    )
  }
)

testthat::test_that(
  "source scaling leaves records without a data source unchanged",
  {
    data_records <-
      tibble::tibble(
        dataset_id = base::c(1L, 2L),
        sample_id = base::c(11L, 12L),
        trait_id = base::c(21L, 22L),
        taxon_id = base::c(31L, 32L),
        taxon_name = base::c("A", "B"),
        data_source_id = base::c(294L, NA_integer_),
        trait_domain_name = "Leaf Area",
        trait_name = "leaf area",
        trait_value = base::c(1, 2)
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = "rule-294",
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "",
        scale_factor = 100,
        review_status = "approved"
      )

    list_result <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules
      )

    testthat::expect_equal(
      dplyr::pull(
        list_result[["data_trait_records_source_scaled"]],
        trait_value
      ),
      base::c(100, 2)
    )
    testthat::expect_equal(
      base::nrow(list_result[["data_source_scale_record_audit"]]),
      1L
    )
  }
)

testthat::test_that(
  "source scaling without approved rules returns typed empty audits",
  {
    data_records <-
      tibble::tibble(
        dataset_id = base::c(1L, 2L),
        sample_id = base::c(11L, 12L),
        trait_id = base::c(21L, 22L),
        taxon_id = base::c(31L, 32L),
        taxon_name = base::c("A", "B"),
        data_source_id = base::c(294L, NA_integer_),
        trait_domain_name = "Leaf Area",
        trait_name = "leaf area",
        trait_value = base::c(1, 2)
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = "rule-294",
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "",
        scale_factor = 100,
        review_status = "approved"
      )

    list_reference <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules
      )
    list_no_rules <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules[0L, ]
      )
    list_unapproved <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules |>
          dplyr::mutate(review_status = "proposed")
      )

    purrr::walk(
      .x = base::list(list_no_rules, list_unapproved),
      .f = ~ {
        testthat::expect_identical(
          .x[["data_trait_records_source_scaled"]],
          data_records
        )
        testthat::expect_identical(
          .x[["data_source_scale_rule_audit"]],
          list_reference[["data_source_scale_rule_audit"]][0L, ]
        )
        testthat::expect_identical(
          .x[["data_source_scale_record_audit"]],
          list_reference[["data_source_scale_record_audit"]][0L, ]
        )
        testthat::expect_identical(
          .x[["data_source_exclusion_record_audit"]],
          list_reference[["data_source_exclusion_record_audit"]][0L, ]
        )
      }
    )
  }
)

testthat::test_that(
  "source scaling rejects non-unique record identifiers",
  {
    data_records <-
      tibble::tibble(
        dataset_id = base::rep(1L, 2L),
        sample_id = base::rep(11L, 2L),
        trait_id = base::rep(21L, 2L),
        taxon_id = base::rep(31L, 2L),
        taxon_name = base::rep("A", 2L),
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "leaf area",
        trait_value = base::c(1, 2)
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = "rule-294",
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "",
        scale_factor = 100,
        review_status = "approved"
      )

    testthat::expect_error(
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules
      ),
      regexp = "unique record identifiers"
    )
  }
)

testthat::test_that(
  "exclusion rules remove only the selected source and dataset records",
  {
    data_records <-
      tibble::tibble(
        dataset_id = base::c(1L, 2L, 2L, 3L),
        sample_id = base::c(11L, 12L, 13L, 14L),
        trait_id = base::c(21L, 22L, 23L, 24L),
        taxon_id = base::c(31L, 32L, 33L, 34L),
        taxon_name = base::c("A", "B", "C", "D"),
        data_source_id = base::c(137L, 137L, 137L, 500L),
        trait_domain_name = "Leaf Area",
        trait_name = "leaf area",
        trait_value = base::c(1, 12.5, 125, 3)
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = "rule-137-2",
        data_source_id = 137L,
        dataset_id = 2L,
        trait_domain_name = "Leaf Area",
        trait_name = "",
        rule_action = "exclude",
        scale_factor = NA_real_,
        review_status = "approved"
      )

    list_result <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules
      )
    data_kept <-
      list_result[["data_trait_records_source_scaled"]]
    data_exclusion_audit <-
      list_result[["data_source_exclusion_record_audit"]]
    data_rule_audit <-
      list_result[["data_source_scale_rule_audit"]]

    testthat::expect_equal(data_kept[["sample_id"]], base::c(11L, 14L))
    testthat::expect_equal(data_kept[["trait_value"]], base::c(1, 3))
    testthat::expect_equal(
      data_exclusion_audit[["sample_id"]],
      base::c(12L, 13L)
    )
    testthat::expect_equal(
      data_exclusion_audit[["trait_value"]],
      base::c(12.5, 125)
    )
    testthat::expect_equal(
      base::nrow(list_result[["data_source_scale_record_audit"]]),
      0L
    )
    testthat::expect_equal(data_rule_audit[["rule_action"]], "exclude")
    testthat::expect_equal(data_rule_audit[["n_matched"]], 2L)
    testthat::expect_equal(data_rule_audit[["n_excluded"]], 2L)
    testthat::expect_equal(data_rule_audit[["n_scaled"]], 0L)
  }
)

testthat::test_that(
  "scale and exclusion rules apply together and keep scale audits",
  {
    data_records <-
      tibble::tibble(
        dataset_id = base::c(1L, 2L, 3L),
        sample_id = base::c(11L, 12L, 13L),
        trait_id = base::c(21L, 22L, 23L),
        taxon_id = base::c(31L, 32L, 33L),
        taxon_name = base::c("A", "B", "C"),
        data_source_id = base::c(294L, 122L, 122L),
        trait_domain_name = base::c(
          "Leaf Area",
          "Leaf mass per area",
          "Leaf Area"
        ),
        trait_name = "trait",
        trait_value = base::c(1, 2, 3)
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = base::c("rule-294", "rule-122"),
        data_source_id = base::c(294L, 122L),
        dataset_id = NA_integer_,
        trait_domain_name = base::c("Leaf Area", "Leaf mass per area"),
        trait_name = "",
        rule_action = base::c("scale", "exclude"),
        scale_factor = base::c(100, NA_real_),
        review_status = "approved"
      )

    list_result <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules
      )
    data_kept <-
      list_result[["data_trait_records_source_scaled"]]

    testthat::expect_equal(data_kept[["sample_id"]], base::c(11L, 13L))
    testthat::expect_equal(data_kept[["trait_value"]], base::c(100, 3))
    testthat::expect_equal(
      list_result[["data_source_scale_record_audit"]][["sample_id"]],
      11L
    )
    testthat::expect_equal(
      list_result[["data_source_exclusion_record_audit"]][["sample_id"]],
      12L
    )
    testthat::expect_equal(
      list_result[["data_source_scale_rule_audit"]][["n_scaled"]],
      base::c(1L, 0L)
    )
  }
)

testthat::test_that(
  "rules without action or dataset columns scale whole sources",
  {
    data_records <-
      tibble::tibble(
        dataset_id = base::c(1L, 2L),
        sample_id = base::c(11L, 12L),
        trait_id = base::c(21L, 22L),
        taxon_id = base::c(31L, 32L),
        taxon_name = base::c("A", "B"),
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "leaf area",
        trait_value = base::c(1, 2)
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = "rule-294",
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "",
        scale_factor = 100,
        review_status = "approved"
      )

    list_result <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules
      )

    testthat::expect_equal(
      list_result[["data_trait_records_source_scaled"]][["trait_value"]],
      base::c(100, 200)
    )
    testthat::expect_equal(
      list_result[["data_source_scale_rule_audit"]][["rule_action"]],
      "scale"
    )
    testthat::expect_equal(
      base::nrow(list_result[["data_source_exclusion_record_audit"]]),
      0L
    )
  }
)

testthat::test_that(
  "a scale rule with a dataset scales only that dataset",
  {
    data_records <-
      tibble::tibble(
        dataset_id = base::c(1L, 2L, 2L),
        sample_id = base::c(11L, 12L, 13L),
        trait_id = base::c(21L, 22L, 23L),
        taxon_id = base::c(31L, 32L, 33L),
        taxon_name = base::c("A", "B", "C"),
        data_source_id = 137L,
        trait_domain_name = "Leaf Area",
        trait_name = "leaf area",
        trait_value = base::c(1, 2, 3)
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = "rule-137-2",
        data_source_id = 137L,
        dataset_id = 2L,
        trait_domain_name = "Leaf Area",
        trait_name = "",
        rule_action = "scale",
        scale_factor = 10,
        review_status = "approved"
      )

    list_result <-
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules
      )

    testthat::expect_equal(
      list_result[["data_trait_records_source_scaled"]][["trait_value"]],
      base::c(1, 20, 30)
    )
    testthat::expect_equal(
      list_result[["data_source_scale_record_audit"]][["sample_id"]],
      base::c(12L, 13L)
    )
    testthat::expect_equal(
      list_result[["data_source_scale_rule_audit"]][["dataset_id"]],
      2L
    )
    testthat::expect_equal(
      list_result[["data_source_scale_rule_audit"]][["n_scaled"]],
      2L
    )
  }
)

testthat::test_that(
  "source rule preparation rejects invalid inputs",
  {
    data_records <-
      tibble::tibble(
        dataset_id = 1L,
        sample_id = 11L,
        trait_id = 21L,
        taxon_id = 31L,
        taxon_name = "A",
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "leaf area",
        trait_value = 1
      )
    data_rules <-
      tibble::tibble(
        source_scale_rule_id = "rule-294",
        data_source_id = 294L,
        trait_domain_name = "Leaf Area",
        trait_name = "",
        scale_factor = 100,
        review_status = "approved"
      )

    testthat::expect_error(
      prepare_trait_records_by_source_rules(
        data_trait_records = base::as.list(data_records),
        data_trait_source_scale_rules = data_rules
      ),
      regexp = "must be data frames"
    )
    testthat::expect_error(
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records,
        data_trait_source_scale_rules = data_rules |>
          dplyr::select(-"scale_factor")
      ),
      regexp = "missing required columns"
    )
    testthat::expect_error(
      prepare_trait_records_by_source_rules(
        data_trait_records = data_records |>
          dplyr::select(-"trait_value"),
        data_trait_source_scale_rules = data_rules
      ),
      regexp = "missing required columns"
    )
  }
)
