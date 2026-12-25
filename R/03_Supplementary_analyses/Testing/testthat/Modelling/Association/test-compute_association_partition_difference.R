testthat::test_that(
  "compute_association_partition_difference() validates its inputs",
  {
    list_partition <-
      base::list(results = base::data.frame(models = "Full", ll = -5))

    testthat::expect_error(
      compute_association_partition_difference(
        anova_refit = "partition",
        anova_production = list_partition
      ),
      regexp = "anova_refit"
    )

    testthat::expect_error(
      compute_association_partition_difference(
        anova_refit = list_partition,
        anova_production = base::list(results = "table")
      ),
      regexp = "anova_production"
    )

    testthat::expect_error(
      compute_association_partition_difference(
        anova_refit = list_partition,
        anova_production = base::list(
          results = base::data.frame(ll = -5)
        )
      ),
      regexp = "models"
    )
  }
)

testthat::test_that(
  "compute_association_partition_difference() returns the largest difference",
  {
    data_production <-
      base::data.frame(
        models = base::c("F_A", "Full"),
        ll = base::c(-10, -5),
        `R2 Nagelkerke` = base::c(0.2, 0.6),
        check.names = FALSE
      )

    # Rows in another order are matched through `models`.
    data_refit <-
      base::data.frame(
        models = base::c("Full", "F_A"),
        ll = base::c(-5.25, -10),
        `R2 Nagelkerke` = base::c(0.6, 0.3),
        check.names = FALSE
      )

    testthat::expect_equal(
      compute_association_partition_difference(
        anova_refit = base::list(results = data_production),
        anova_production = base::list(results = data_production)
      ),
      0
    )

    testthat::expect_equal(
      compute_association_partition_difference(
        anova_refit = base::list(results = data_refit),
        anova_production = base::list(results = data_production)
      ),
      0.25
    )
  }
)

testthat::test_that(
  "compute_association_partition_difference() is NA for other tables",
  {
    data_production <-
      base::data.frame(
        models = base::c("F_A", "Full"),
        ll = base::c(-10, -5),
        deviance = base::c(20, 10)
      )

    list_production <-
      base::list(results = data_production)

    testthat::expect_true(
      base::is.na(
        compute_association_partition_difference(
          anova_refit = NULL,
          anova_production = list_production
        )
      )
    )

    testthat::expect_true(
      base::is.na(
        compute_association_partition_difference(
          anova_refit = list_production,
          anova_production = NULL
        )
      )
    )

    testthat::expect_true(
      base::is.na(
        compute_association_partition_difference(
          anova_refit = base::list(results = data_production[1L, ]),
          anova_production = list_production
        )
      )
    )

    testthat::expect_true(
      base::is.na(
        compute_association_partition_difference(
          anova_refit = base::list(
            results = dplyr::select(data_production, -"deviance")
          ),
          anova_production = list_production
        )
      )
    )
  }
)

testthat::test_that(
  "compute_association_partition_difference() compares non-finite values",
  {
    data_finite <-
      base::data.frame(
        models = base::c("F_A", "Full"),
        ll = base::c(-10, -5)
      )

    data_missing <-
      dplyr::mutate(data_finite, ll = base::c(NA_real_, -5))

    data_infinite <-
      dplyr::mutate(data_finite, ll = base::c(Inf, -5))

    data_infinite_negative <-
      dplyr::mutate(data_finite, ll = base::c(-Inf, -5))

    data_all_missing <-
      dplyr::mutate(data_finite, ll = NA_real_)

    # A value that is finite in one table only is a difference.
    base::list(
      base::list(data_missing, data_finite),
      base::list(data_finite, data_missing),
      base::list(data_infinite, data_finite),
      base::list(data_infinite, data_missing),
      base::list(data_infinite, data_infinite_negative),
      base::list(data_all_missing, data_all_missing)
    ) |>
      purrr::walk(
        .f = ~ testthat::expect_true(
          base::is.na(
            compute_association_partition_difference(
              anova_refit = base::list(results = .x[[1L]]),
              anova_production = base::list(results = .x[[2L]])
            )
          )
        )
      )

    # The same non-finite value in both tables is not a difference.
    base::list(data_missing, data_infinite) |>
      purrr::walk(
        .f = ~ testthat::expect_equal(
          compute_association_partition_difference(
            anova_refit = base::list(results = .x),
            anova_production = base::list(results = .x)
          ),
          0
        )
      )
  }
)
