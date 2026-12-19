testthat::test_that(
  "summarise_association_null_by_separation() bins pairs per group",
  {
    data_pairs <-
      tibble::tibble(
        continent_id = base::c(
          "europe", "europe", "europe", "america", "america"
        ),
        separation = base::c(500, 900, 1000, 500, 2500),
        similarity = base::c(0.6, 0.4, 0.3, 0.5, NA),
        null_mean = base::c(0, 0.02, 0.01, -0.01, 0),
        null_upr_95 = base::c(0.1, 0.2, 0.1, 0.1, 0.1),
        flag_exceeds_null = base::c(TRUE, TRUE, TRUE, FALSE, NA)
      )

    res <-
      summarise_association_null_by_separation(
        data_pairs = data_pairs,
        vec_separation_breaks = base::c(0, 1000, 2000),
        vec_group_columns = "continent_id"
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_named(
      res,
      base::c(
        "continent_id",
        "separation_lower",
        "separation_upper",
        "separation_mid",
        "n_pairs",
        "n_exceeding",
        "fraction_exceeding",
        "similarity_mean",
        "null_mean",
        "null_upr_95"
      )
    )
    testthat::expect_equal(base::nrow(res), 3L)

    data_europe_first <-
      res |>
      dplyr::filter(
        .data[["continent_id"]] == "europe",
        .data[["separation_lower"]] == 0
      )

    testthat::expect_equal(dplyr::pull(data_europe_first, n_pairs), 2L)
    testthat::expect_equal(dplyr::pull(data_europe_first, n_exceeding), 2L)
    testthat::expect_equal(
      dplyr::pull(data_europe_first, fraction_exceeding),
      1
    )
    testthat::expect_equal(
      dplyr::pull(data_europe_first, null_upr_95),
      0.15
    )
    testthat::expect_equal(
      dplyr::pull(data_europe_first, separation_mid),
      500
    )

    data_america <-
      res |>
      dplyr::filter(.data[["continent_id"]] == "america")

    testthat::expect_equal(base::nrow(data_america), 1L)
    testthat::expect_equal(dplyr::pull(data_america, fraction_exceeding), 0)
  }
)

testthat::test_that(
  "summarise_association_null_by_separation() works without groups",
  {
    data_pairs <-
      tibble::tibble(
        separation = base::c(500, 1500, 1500),
        similarity = base::c(0.6, 0.4, 0.3),
        null_mean = base::c(0, 0.02, 0.01),
        null_upr_95 = base::c(0.1, 0.2, 0.1),
        flag_exceeds_null = base::c(TRUE, TRUE, FALSE)
      )

    res <-
      summarise_association_null_by_separation(
        data_pairs = data_pairs,
        vec_separation_breaks = base::c(0, 1000, 2000)
      )

    testthat::expect_equal(dplyr::pull(res, n_pairs), base::c(1L, 2L))
    testthat::expect_equal(
      dplyr::pull(res, fraction_exceeding),
      base::c(1, 0.5)
    )
  }
)

testthat::test_that(
  "summarise_association_null_by_separation() validates its arguments",
  {
    data_pairs <-
      tibble::tibble(
        separation = 500,
        similarity = 0.6,
        null_mean = 0,
        null_upr_95 = 0.1,
        flag_exceeds_null = TRUE
      )

    testthat::expect_error(
      summarise_association_null_by_separation(
        data_pairs = data_pairs,
        vec_separation_breaks = base::c(1000, 0)
      ),
      "vec_separation_breaks"
    )

    testthat::expect_error(
      summarise_association_null_by_separation(
        data_pairs = dplyr::select(data_pairs, -"null_mean"),
        vec_separation_breaks = base::c(0, 1000)
      ),
      "null_mean"
    )
  }
)
