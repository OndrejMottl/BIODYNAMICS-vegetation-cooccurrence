testthat::test_that(
  "diagnose_association_penalised_ridge_control() validates its inputs",
  {
    testthat::expect_error(
      diagnose_association_penalised_ridge_control(
        data_refit_records = "records",
        data_production_records = tibble::tibble(),
        data_production_partitions = tibble::tibble()
      ),
      regexp = "data_refit_records"
    )

    testthat::expect_error(
      diagnose_association_penalised_ridge_control(
        data_refit_records = tibble::tibble(
          source_model_id = "a",
          regularization_variant = "production",
          vec_taxon_names = base::list("x"),
          mat_residual_correlation = base::list(base::diag(1L)),
          list_variance_partition = base::list(NULL)
        ),
        data_production_records = tibble::tibble(source_model_id = "a"),
        data_production_partitions = tibble::tibble(source_model_id = "a")
      ),
      regexp = "data_production_records"
    )

    testthat::expect_error(
      diagnose_association_penalised_ridge_control(
        data_refit_records = tibble::tibble(
          source_model_id = "a",
          regularization_variant = "production",
          vec_taxon_names = base::list("x"),
          mat_residual_correlation = base::list(base::diag(1L)),
          list_variance_partition = base::list(NULL)
        ),
        data_production_records = tibble::tibble(
          source_model_id = "a",
          vec_taxon_names = base::list("x"),
          mat_residual_correlation = base::list(base::diag(1L))
        ),
        data_production_partitions = tibble::tibble(
          source_model_id = "a",
          list_variance_partition = base::list(NULL)
        ),
        tolerance_correlation = -1
      ),
      regexp = "tolerance"
    )

    testthat::expect_error(
      diagnose_association_penalised_ridge_control(
        data_refit_records = tibble::tibble(
          source_model_id = "a",
          regularization_variant = "production",
          vec_taxon_names = base::list("x"),
          mat_residual_correlation = base::list(base::diag(1L)),
          list_variance_partition = base::list(NULL)
        ),
        data_production_records = tibble::tibble(
          source_model_id = "a",
          vec_taxon_names = base::list("x"),
          mat_residual_correlation = base::list(base::diag(1L))
        ),
        data_production_partitions = tibble::tibble(source_model_id = "a")
      ),
      regexp = "data_production_partitions"
    )

    testthat::expect_error(
      diagnose_association_penalised_ridge_control(
        data_refit_records = tibble::tibble(
          source_model_id = "a",
          regularization_variant = "production",
          vec_taxon_names = base::list("x"),
          mat_residual_correlation = base::list(base::diag(1L)),
          list_variance_partition = base::list(NULL)
        ),
        data_production_records = tibble::tibble(
          source_model_id = "a",
          vec_taxon_names = base::list("x"),
          mat_residual_correlation = base::list(base::diag(1L))
        ),
        data_production_partitions = tibble::tibble(
          source_model_id = "a",
          list_variance_partition = base::list(NULL)
        ),
        tolerance_partition = "small"
      ),
      regexp = "tolerance"
    )
  }
)

testthat::test_that(
  "diagnose_association_penalised_ridge_control() compares each control",
  {
    vec_taxa <-
      base::c("taxon_a", "taxon_b", "taxon_c")

    mat_production <-
      base::matrix(
        data = base::c(1, 0.2, -0.1, 0.2, 1, 0.3, -0.1, 0.3, 1),
        nrow = 3L,
        dimnames = base::list(vec_taxa, vec_taxa)
      )

    mat_shifted <-
      mat_production + 0.01 - base::diag(0.01, nrow = 3L)

    data_results <-
      base::data.frame(
        models = base::c("F_A", "Full"),
        ll = base::c(-10, -5),
        `R2 Nagelkerke` = base::c(0.2, 0.6),
        check.names = FALSE
      )

    data_results_shifted <-
      dplyr::mutate(data_results, ll = .data[["ll"]] + 0.5)

    anova_production <-
      base::structure(
        base::list(results = data_results),
        class = "sjSDManova"
      )

    anova_shifted <-
      base::structure(
        base::list(results = data_results_shifted),
        class = "sjSDManova"
      )

    data_refit_records <-
      tibble::tibble(
        source_model_id = base::c("model_a", "model_b", "model_a"),
        regularization_variant = base::c("production", "production", "ridge"),
        vec_taxon_names = base::list(vec_taxa, vec_taxa, vec_taxa),
        mat_residual_correlation = base::list(
          mat_production,
          mat_shifted,
          mat_shifted
        ),
        list_variance_partition = base::list(
          anova_production,
          anova_shifted,
          anova_shifted
        )
      )

    data_production_records <-
      tibble::tibble(
        source_model_id = base::c("model_a", "model_b"),
        vec_taxon_names = base::list(vec_taxa, vec_taxa),
        mat_residual_correlation = base::list(mat_production, mat_production)
      )

    data_production_partitions <-
      tibble::tibble(
        source_model_id = base::c("model_a", "model_b"),
        list_variance_partition = base::list(
          anova_production,
          anova_production
        )
      )

    res <-
      diagnose_association_penalised_ridge_control(
        data_refit_records = data_refit_records,
        data_production_records = data_production_records,
        data_production_partitions = data_production_partitions
      )

    testthat::expect_equal(base::nrow(res), 2L)
    testthat::expect_named(
      res,
      base::c(
        "source_model_id",
        "flag_same_taxa",
        "max_abs_difference_correlation",
        "max_abs_difference_partition",
        "flag_correlation_reproduced",
        "flag_partition_reproduced",
        "flag_reproduced"
      )
    )

    data_a <-
      dplyr::filter(res, .data[["source_model_id"]] == "model_a")

    data_b <-
      dplyr::filter(res, .data[["source_model_id"]] == "model_b")

    testthat::expect_equal(
      dplyr::pull(data_a, "max_abs_difference_correlation"),
      0
    )
    testthat::expect_equal(
      dplyr::pull(data_a, "max_abs_difference_partition"),
      0
    )
    testthat::expect_true(dplyr::pull(data_a, "flag_reproduced"))

    testthat::expect_equal(
      dplyr::pull(data_b, "max_abs_difference_correlation"),
      0.01,
      tolerance = 1e-8
    )
    testthat::expect_equal(
      dplyr::pull(data_b, "max_abs_difference_partition"),
      0.5,
      tolerance = 1e-8
    )
    testthat::expect_false(dplyr::pull(data_b, "flag_correlation_reproduced"))
    testthat::expect_false(dplyr::pull(data_b, "flag_partition_reproduced"))
    testthat::expect_false(dplyr::pull(data_b, "flag_reproduced"))
  }
)

testthat::test_that(
  "diagnose_association_penalised_ridge_control() flags other taxa",
  {
    vec_taxa <-
      base::c("taxon_a", "taxon_b")

    mat_identity <-
      base::diag(2L)

    base::dimnames(mat_identity) <-
      base::list(vec_taxa, vec_taxa)

    mat_other <-
      base::diag(2L)

    base::dimnames(mat_other) <-
      base::list(base::c("taxon_a", "taxon_z"), base::c("taxon_a", "taxon_z"))

    res <-
      diagnose_association_penalised_ridge_control(
        data_refit_records = tibble::tibble(
          source_model_id = "model_a",
          regularization_variant = "production",
          vec_taxon_names = base::list(base::c("taxon_a", "taxon_z")),
          mat_residual_correlation = base::list(mat_other),
          list_variance_partition = base::list(NULL)
        ),
        data_production_records = tibble::tibble(
          source_model_id = "model_a",
          vec_taxon_names = base::list(vec_taxa),
          mat_residual_correlation = base::list(mat_identity)
        ),
        data_production_partitions = tibble::tibble(
          source_model_id = "model_a",
          list_variance_partition = base::list(NULL)
        )
      )

    testthat::expect_false(dplyr::pull(res, "flag_same_taxa"))
    testthat::expect_true(
      base::is.na(dplyr::pull(res, "max_abs_difference_correlation"))
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(res, "max_abs_difference_partition"))
    )
    testthat::expect_false(dplyr::pull(res, "flag_reproduced"))
  }
)

testthat::test_that(
  "diagnose_association_penalised_ridge_control() needs a whole partition",
  {
    vec_taxa <-
      base::c("taxon_a", "taxon_b")

    mat_identity <-
      base::diag(2L)

    base::dimnames(mat_identity) <-
      base::list(vec_taxa, vec_taxa)

    data_results <-
      base::data.frame(
        models = base::c("F_A", "Full"),
        ll = base::c(-10, -5)
      )

    vec_models <-
      base::c("missing", "other_rows", "missing_value", "same")

    # Same taxa and matrix everywhere, so only the partition decides.
    res <-
      diagnose_association_penalised_ridge_control(
        data_refit_records = tibble::tibble(
          source_model_id = vec_models,
          regularization_variant = "production",
          vec_taxon_names = base::list(vec_taxa),
          mat_residual_correlation = base::list(mat_identity),
          list_variance_partition = base::list(
            NULL,
            base::list(results = data_results[1L, ]),
            base::list(
              results = dplyr::mutate(data_results, ll = base::c(NA, -5))
            ),
            base::list(results = data_results)
          )
        ),
        data_production_records = tibble::tibble(
          source_model_id = vec_models,
          vec_taxon_names = base::list(vec_taxa),
          mat_residual_correlation = base::list(mat_identity)
        ),
        data_production_partitions = tibble::tibble(
          source_model_id = vec_models,
          list_variance_partition = base::list(
            base::list(results = data_results)
          )
        )
      )

    testthat::expect_true(
      base::all(dplyr::pull(res, "flag_correlation_reproduced"))
    )
    testthat::expect_equal(
      dplyr::pull(res, "max_abs_difference_partition"),
      base::c(NA, NA, NA, 0)
    )
    testthat::expect_equal(
      dplyr::pull(res, "flag_reproduced"),
      base::c(FALSE, FALSE, FALSE, TRUE)
    )
  }
)

testthat::test_that(
  "diagnose_association_penalised_ridge_control() uses each tolerance",
  {
    mat_identity <-
      base::matrix(
        data = 1,
        dimnames = base::list("taxon_a", "taxon_a")
      )

    res <-
      diagnose_association_penalised_ridge_control(
        data_refit_records = tibble::tibble(
          source_model_id = "model_a",
          regularization_variant = "production",
          vec_taxon_names = base::list("taxon_a"),
          mat_residual_correlation = base::list(mat_identity),
          list_variance_partition = base::list(
            base::list(results = base::data.frame(models = "Full", ll = -5.5))
          )
        ),
        data_production_records = tibble::tibble(
          source_model_id = "model_a",
          vec_taxon_names = base::list("taxon_a"),
          mat_residual_correlation = base::list(mat_identity)
        ),
        data_production_partitions = tibble::tibble(
          source_model_id = "model_a",
          list_variance_partition = base::list(
            base::list(results = base::data.frame(models = "Full", ll = -5))
          )
        ),
        tolerance_partition = 0.5
      )

    testthat::expect_true(dplyr::pull(res, "flag_partition_reproduced"))
  }
)
