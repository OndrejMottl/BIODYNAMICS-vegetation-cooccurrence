testthat::test_that(
  "classify_temporal_slice_coverage() validates inputs",
  {
    data_coverage <-
      tibble::tibble(
        model_source = "main",
        cv_feasibility_status = "grouped_kfold_feasible",
        n_locations = 500L,
        n_taxa_informative = 30L
      )

    testthat::expect_error(
      classify_temporal_slice_coverage(
        data_slice_coverage = "not a table",
        excellent_min_locations = 200,
        excellent_min_informative_taxa = 20
      ),
      regexp = "data_slice_coverage"
    )

    testthat::expect_error(
      classify_temporal_slice_coverage(
        data_slice_coverage = dplyr::select(data_coverage, -"model_source"),
        excellent_min_locations = 200,
        excellent_min_informative_taxa = 20
      ),
      regexp = "data_slice_coverage"
    )

    testthat::expect_error(
      classify_temporal_slice_coverage(
        data_slice_coverage = dplyr::mutate(
          data_coverage,
          model_source = "unknown"
        ),
        excellent_min_locations = 200,
        excellent_min_informative_taxa = 20
      ),
      regexp = "model_source"
    )

    testthat::expect_error(
      classify_temporal_slice_coverage(
        data_slice_coverage = data_coverage,
        excellent_min_locations = -1,
        excellent_min_informative_taxa = 20
      ),
      regexp = "excellent_min_locations"
    )

    testthat::expect_error(
      classify_temporal_slice_coverage(
        data_slice_coverage = data_coverage,
        excellent_min_locations = 200,
        excellent_min_informative_taxa = base::c(20, 30)
      ),
      regexp = "excellent_min_informative_taxa"
    )
  }
)

testthat::test_that(
  "classify_temporal_slice_coverage() assigns the four categories",
  {
    data_coverage <-
      tibble::tibble(
        slice_id = base::c("a", "b", "c", "d", "e", "f", "g"),
        model_source = base::c(
          "main",
          "main",
          "main",
          "main",
          "main",
          "low_coverage",
          "none"
        ),
        cv_feasibility_status = base::c(
          "grouped_kfold_feasible",
          "leave_one_location_out_required",
          "grouped_kfold_feasible",
          "grouped_kfold_feasible",
          "tier_pooled_regularization_required",
          "full_model_infeasible",
          "full_model_infeasible"
        ),
        n_locations = base::c(200L, 300L, 199L, 600L, 400L, 20L, 16L),
        n_taxa_informative = base::c(20L, 25L, 30L, 19L, 30L, 3L, 2L)
      )

    res <-
      classify_temporal_slice_coverage(
        data_slice_coverage = data_coverage,
        excellent_min_locations = 200,
        excellent_min_informative_taxa = 20
      )

    testthat::expect_equal(base::nrow(res), 7L)
    testthat::expect_equal(
      base::colnames(res),
      base::c(base::colnames(data_coverage), "coverage_category")
    )
    testthat::expect_equal(
      dplyr::pull(res, "coverage_category"),
      base::c(
        "excellent",
        "excellent",
        "good",
        "good",
        "low",
        "low",
        "not_possible"
      )
    )
    testthat::expect_equal(dplyr::pull(res, "slice_id"), base::letters[1:7])
  }
)

testthat::test_that(
  "classify_temporal_slice_coverage() follows the thresholds",
  {
    data_coverage <-
      tibble::tibble(
        model_source = "main",
        cv_feasibility_status = "grouped_kfold_feasible",
        n_locations = 150L,
        n_taxa_informative = 15L
      )

    res_strict <-
      classify_temporal_slice_coverage(
        data_slice_coverage = data_coverage,
        excellent_min_locations = 200,
        excellent_min_informative_taxa = 20
      )

    res_lenient <-
      classify_temporal_slice_coverage(
        data_slice_coverage = data_coverage,
        excellent_min_locations = 100,
        excellent_min_informative_taxa = 10
      )

    testthat::expect_equal(
      dplyr::pull(res_strict, "coverage_category"),
      "good"
    )
    testthat::expect_equal(
      dplyr::pull(res_lenient, "coverage_category"),
      "excellent"
    )
  }
)

testthat::test_that(
  "classify_temporal_slice_coverage() keeps an empty table",
  {
    res <-
      classify_temporal_slice_coverage(
        data_slice_coverage = tibble::tibble(
          model_source = base::character(),
          cv_feasibility_status = base::character(),
          n_locations = base::integer(),
          n_taxa_informative = base::integer()
        ),
        excellent_min_locations = 200,
        excellent_min_informative_taxa = 20
      )

    testthat::expect_equal(base::nrow(res), 0L)
    testthat::expect_true("coverage_category" %in% base::colnames(res))
    testthat::expect_type(dplyr::pull(res, "coverage_category"), "character")
  }
)
