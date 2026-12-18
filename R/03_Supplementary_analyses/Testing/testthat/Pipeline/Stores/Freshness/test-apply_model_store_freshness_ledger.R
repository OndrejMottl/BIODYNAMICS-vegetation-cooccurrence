testthat::test_that(
  "apply_model_store_freshness_ledger() covers matching targets only",
  {
    res <-
      apply_model_store_freshness_ledger(
        data_findings = build_test_findings(),
        data_ledger = build_test_ledger("list_jsdm_variance_partition_.*"),
        vec_inspected_store_paths = "Data/targets/a/pipeline"
      )

    testthat::expect_equal(
      res[["resolution_status"]],
      base::c("ledger_covered", "blocking", "informational")
    )
  }
)

testthat::test_that(
  "apply_model_store_freshness_ledger() matches whole target names",
  {
    res <-
      apply_model_store_freshness_ledger(
        data_findings = build_test_findings(),
        data_ledger = build_test_ledger("mod_jsdm"),
        vec_inspected_store_paths = "Data/targets/a/pipeline"
      )

    testthat::expect_equal(
      res[["resolution_status"]][res[["target_name"]] == "mod_jsdm_genus"],
      "blocking"
    )
    testthat::expect_true("stale_ledger_row" %in% res[["finding_type"]])
  }
)

testthat::test_that(
  "apply_model_store_freshness_ledger() reports stale rows of inspected stores",
  {
    res <-
      apply_model_store_freshness_ledger(
        data_findings = build_test_findings(),
        data_ledger = build_test_ledger(
          vec_patterns = base::c("data_never_.*", "data_other_.*"),
          vec_stores = base::c(
            "Data/targets/a/pipeline",
            "Data/targets/not_inspected/pipeline"
          )
        ),
        vec_inspected_store_paths = "Data/targets/a/pipeline"
      )

    data_stale <-
      res |>
      dplyr::filter(.data[["finding_type"]] == "stale_ledger_row")

    testthat::expect_equal(base::nrow(data_stale), 1L)
    testthat::expect_equal(data_stale[["target_name"]], "data_never_.*")
    testthat::expect_equal(data_stale[["resolution_status"]], "blocking")
  }
)

testthat::test_that(
  "apply_model_store_freshness_ledger() validates its inputs",
  {
    testthat::expect_error(
      apply_model_store_freshness_ledger(
        data_findings = tibble::tibble(target_name = "a"),
        data_ledger = build_test_ledger("a"),
        vec_inspected_store_paths = "Data/targets/a/pipeline"
      ),
      "findings schema"
    )
    testthat::expect_error(
      apply_model_store_freshness_ledger(
        data_findings = build_test_findings(),
        data_ledger = tibble::tibble(store_path = "a"),
        vec_inspected_store_paths = "Data/targets/a/pipeline"
      ),
      "ledger schema"
    )
  }
)

testthat::test_that(
  "apply_model_store_freshness_ledger() covers a missing store",
  {
    data_findings_missing <-
      tibble::tibble(
        store_path = "/abs/Data/targets/b/pipeline",
        store_path_relative = "Data/targets/b/pipeline",
        target_name = NA_character_,
        finding_type = "store_missing",
        flag_blocking = TRUE,
        detail = NA_character_
      )

    res <-
      apply_model_store_freshness_ledger(
        data_findings = data_findings_missing,
        data_ledger = build_test_ledger(
          vec_patterns = ".*",
          vec_stores = "Data/targets/b/pipeline"
        ),
        vec_inspected_store_paths = "Data/targets/b/pipeline"
      )

    testthat::expect_equal(res[["resolution_status"]], "ledger_covered")

    res_named <-
      apply_model_store_freshness_ledger(
        data_findings = data_findings_missing,
        data_ledger = build_test_ledger(
          vec_patterns = "mod_.*",
          vec_stores = "Data/targets/b/pipeline"
        ),
        vec_inspected_store_paths = "Data/targets/b/pipeline"
      )

    testthat::expect_equal(
      res_named[["resolution_status"]][
        res_named[["finding_type"]] == "store_missing"
      ],
      "blocking"
    )

    # A pattern matching only the empty string covers the missing store but
    #   no named target once the store is built.
    data_ledger_empty <-
      build_test_ledger(
        vec_patterns = "(?:)",
        vec_stores = "Data/targets/b/pipeline"
      )
    res_empty <-
      apply_model_store_freshness_ledger(
        data_findings = data_findings_missing,
        data_ledger = data_ledger_empty,
        vec_inspected_store_paths = "Data/targets/b/pipeline"
      )
    res_empty_named <-
      apply_model_store_freshness_ledger(
        data_findings = data_findings_missing |>
          dplyr::mutate(
            target_name = "mod_jsdm_genus",
            finding_type = "outdated"
          ),
        data_ledger = data_ledger_empty,
        vec_inspected_store_paths = "Data/targets/b/pipeline"
      )

    testthat::expect_equal(res_empty[["resolution_status"]], "ledger_covered")
    testthat::expect_true(
      "blocking" %in% res_empty_named[["resolution_status"]]
    )
  }
)
