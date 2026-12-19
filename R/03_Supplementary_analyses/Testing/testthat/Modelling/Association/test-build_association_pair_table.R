testthat::test_that(
  "build_association_pair_table() pairs records within groups only",
  {
    data_records <-
      build_association_records_fixture()

    res <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age",
        min_shared_taxa = 10L
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 4L)
    testthat::expect_equal(
      dplyr::pull(res, continent_id),
      base::c("america", "europe", "europe", "europe")
    )
    testthat::expect_equal(
      dplyr::pull(res, pair_index),
      base::c(1L, 1L, 2L, 3L)
    )
    testthat::expect_equal(
      dplyr::pull(res, pair_id),
      base::c(
        "am_500__am_1000",
        "eu_0__eu_1000",
        "eu_0__eu_2500",
        "eu_1000__eu_2500"
      )
    )
    testthat::expect_equal(dplyr::pull(res, age_1), base::c(500, 0, 0, 1000))
    testthat::expect_equal(
      dplyr::pull(res, age_2),
      base::c(1000, 1000, 2500, 2500)
    )
    testthat::expect_equal(
      dplyr::pull(res, separation),
      base::c(500, 1000, 2500, 1500)
    )
  }
)

testthat::test_that(
  "build_association_pair_table() numbers pairs within each group",
  {
    data_records <-
      build_association_records_fixture()

    res_all <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age"
      )

    res_without_america_slice <-
      build_association_pair_table(
        data_records = dplyr::filter(data_records, record_id != "am_1000"),
        vec_group_columns = "continent_id",
        separation_column = "age"
      )

    testthat::expect_equal(
      dplyr::filter(res_without_america_slice, continent_id == "europe") |>
        dplyr::pull(pair_index),
      dplyr::filter(res_all, continent_id == "europe") |>
        dplyr::pull(pair_index)
    )
    testthat::expect_equal(
      dplyr::filter(res_all, continent_id == "europe") |>
        dplyr::pull(pair_index),
      base::c(1L, 2L, 3L)
    )
  }
)

testthat::test_that(
  "build_association_pair_table() returns the documented columns",
  {
    res <-
      build_association_pair_table(
        data_records = build_association_records_fixture(),
        vec_group_columns = "continent_id",
        separation_column = "age"
      )

    testthat::expect_named(
      res,
      base::c(
        "pair_index",
        "pair_id",
        "continent_id",
        "record_id_1",
        "record_id_2",
        "age_1",
        "age_2",
        "separation",
        "n_taxa_1",
        "n_taxa_2",
        "n_taxa_min",
        "n_shared_taxa",
        "n_union_taxa",
        "turnover_share",
        "n_sites_1",
        "n_sites_2",
        "n_sites_min",
        "lambda_cov_1",
        "lambda_cov_2",
        "covariance_penalty_class",
        "coverage_category_1",
        "coverage_category_2",
        "model_source_1",
        "model_source_2",
        "flag_low_coverage_in_pair",
        "flag_comparable"
      )
    )
  }
)

testthat::test_that(
  "build_association_pair_table() counts shared and union taxa",
  {
    res <-
      build_association_pair_table(
        data_records = build_association_records_fixture(),
        vec_group_columns = "continent_id",
        separation_column = "age",
        min_shared_taxa = 11L
      )

    testthat::expect_equal(
      dplyr::pull(res, n_shared_taxa),
      base::c(11L, 12L, 11L, 10L)
    )
    testthat::expect_equal(
      dplyr::pull(res, n_union_taxa),
      base::c(12L, 15L, 18L, 20L)
    )
    testthat::expect_equal(
      dplyr::pull(res, turnover_share),
      1 - base::c(11, 12, 11, 10) / base::c(12, 15, 18, 20)
    )
    testthat::expect_equal(
      dplyr::pull(res, n_taxa_min),
      base::c(11L, 13L, 13L, 14L)
    )
    testthat::expect_equal(
      dplyr::pull(res, flag_comparable),
      base::c(TRUE, TRUE, TRUE, FALSE)
    )
  }
)

testthat::test_that(
  "build_association_pair_table() classifies penalty, coverage and sites",
  {
    res <-
      build_association_pair_table(
        data_records = build_association_records_fixture(),
        vec_group_columns = "continent_id",
        separation_column = "age"
      )

    testthat::expect_equal(
      dplyr::pull(res, covariance_penalty_class),
      base::c("mixed", "mixed", "mixed", "both_unpenalised")
    )
    testthat::expect_equal(
      dplyr::pull(res, flag_low_coverage_in_pair),
      base::c(FALSE, TRUE, TRUE, FALSE)
    )
    testthat::expect_equal(
      dplyr::pull(res, n_sites_min),
      base::c(180L, 20L, 20L, 150L)
    )
  }
)

testthat::test_that(
  "build_association_pair_table() marks pairs of two penalised models",
  {
    data_records <-
      build_association_records_fixture() |>
      dplyr::mutate(lambda_cov = 0.1)

    res <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age"
      )

    testthat::expect_true(
      base::all(dplyr::pull(res, covariance_penalty_class) == "both_penalised")
    )
  }
)

testthat::test_that(
  "build_association_pair_table() leaves the penalty class of NA unknown",
  {
    data_records <-
      build_association_records_fixture() |>
      dplyr::mutate(
        lambda_cov = dplyr::if_else(
          .data[["record_id"]] == "eu_2500",
          NA_real_,
          .data[["lambda_cov"]]
        )
      )

    res <-
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "age"
      )

    testthat::expect_equal(
      dplyr::pull(res, covariance_penalty_class),
      base::c("mixed", "mixed", NA_character_, NA_character_)
    )
  }
)

testthat::test_that(
  "build_association_pair_table() gives n(n - 1) / 2 pairs per group",
  {
    data_records <-
      build_association_records_fixture() |>
      dplyr::filter(.data[["continent_id"]] == "europe")

    data_records_many <-
      purrr::map(
        .x = base::seq_len(10L),
        .f = ~ data_records |>
          dplyr::slice(1L) |>
          dplyr::mutate(
            record_id = stringr::str_c("eu_", .x),
            age = .x * 500
          )
      ) |>
      purrr::list_rbind()

    res <-
      build_association_pair_table(
        data_records = data_records_many,
        vec_group_columns = "continent_id",
        separation_column = "age"
      )

    testthat::expect_equal(base::nrow(res), 45L)
    testthat::expect_true(base::all(dplyr::pull(res, separation) > 0))
  }
)

testthat::test_that(
  "build_association_pair_table() validates its arguments",
  {
    data_records <-
      build_association_records_fixture()

    testthat::expect_error(
      build_association_pair_table(
        data_records = dplyr::select(data_records, -"lambda_cov"),
        vec_group_columns = "continent_id",
        separation_column = "age"
      ),
      "lambda_cov"
    )

    testthat::expect_error(
      build_association_pair_table(
        data_records = dplyr::bind_rows(data_records, data_records),
        vec_group_columns = "continent_id",
        separation_column = "age"
      ),
      "unique"
    )

    testthat::expect_error(
      build_association_pair_table(
        data_records = data_records,
        vec_group_columns = "continent_id",
        separation_column = "model_source"
      ),
      "numeric"
    )
  }
)
