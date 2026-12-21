testthat::test_that(
  "summarise_association_ceiling() reduces replicate pairs per model",
  {
    data_records <-
      tibble::tibble(
        record_id = base::c(
          "m1__seed_11",
          "m1__seed_12",
          "m1__seed_13",
          "m1__seed_14",
          "m1__production",
          "m1__production_seed_900723"
        ),
        source_model_id = "m1",
        continent_id = "europe",
        replicate_type = base::c(
          "seed",
          "seed",
          "seed",
          "seed",
          "production",
          "production_seed"
        ),
        flag_converged = base::c(TRUE, TRUE, TRUE, FALSE, TRUE, TRUE)
      )

    data_pair_similarity <-
      tidyr::expand_grid(
        record_id_1 = dplyr::pull(data_records, "record_id"),
        record_id_2 = dplyr::pull(data_records, "record_id")
      ) |>
      dplyr::filter(.data[["record_id_1"]] < .data[["record_id_2"]]) |>
      dplyr::mutate(
        method = "union_zero",
        similarity = dplyr::case_when(
          .data[["record_id_1"]] == "m1__production" &
            .data[["record_id_2"]] == "m1__production_seed_900723" ~ 0.9999,
          .data[["record_id_1"]] == "m1__production" ~ 0.8,
          .data[["record_id_2"]] == "m1__seed_14" ~ 0.1,
          .data[["record_id_1"]] == "m1__seed_11" &
            .data[["record_id_2"]] == "m1__seed_12" ~ 0.9,
          .data[["record_id_1"]] == "m1__seed_11" &
            .data[["record_id_2"]] == "m1__seed_13" ~ 0.8,
          .data[["record_id_1"]] == "m1__seed_12" &
            .data[["record_id_2"]] == "m1__seed_13" ~ 0.7,
          .default = 0.5
        )
      )

    res <-
      summarise_association_ceiling(
        data_pair_similarity = data_pair_similarity,
        data_records = data_records,
        vec_group_columns = "source_model_id",
        threshold_sound = 0.85,
        threshold_noise = 0.65
      )

    testthat::expect_equal(base::nrow(res), 1L)

    # The non-converged seed (seed 14) is left out of the ceiling
    testthat::expect_equal(dplyr::pull(res, "n_seed_replicates"), 3L)
    testthat::expect_equal(
      dplyr::pull(res, "n_seed_replicates_not_converged"),
      1L
    )
    testthat::expect_equal(dplyr::pull(res, "n_pairs_ceiling"), 3L)
    testthat::expect_equal(dplyr::pull(res, "ceiling_median"), 0.8)
    testthat::expect_equal(dplyr::pull(res, "ceiling_min"), 0.7)
    testthat::expect_equal(dplyr::pull(res, "ceiling_max"), 0.9)
    testthat::expect_equal(dplyr::pull(res, "ceiling_lwr_50"), 0.75)
    testthat::expect_equal(dplyr::pull(res, "ceiling_upr_50"), 0.85)
    testthat::expect_equal(dplyr::pull(res, "ceiling_band"), "usable")
    testthat::expect_equal(
      dplyr::pull(res, "similarity_production_seed_check"),
      0.9999
    )
    testthat::expect_equal(
      dplyr::pull(res, "similarity_seed_vs_production_median"),
      0.8
    )
  }
)

testthat::test_that(
  "summarise_association_ceiling() pools models of a group",
  {
    data_records <-
      tibble::tibble(
        record_id = base::c("a__seed_1", "a__seed_2", "b__seed_1", "b__seed_2"),
        source_model_id = base::c("a", "a", "b", "b"),
        continent_id = "europe",
        replicate_type = "seed",
        flag_converged = TRUE
      )

    data_pair_similarity <-
      tibble::tibble(
        record_id_1 = base::c("a__seed_1", "b__seed_1"),
        record_id_2 = base::c("a__seed_2", "b__seed_2"),
        method = "shared",
        similarity = base::c(0.9, 0.5)
      )

    res <-
      summarise_association_ceiling(
        data_pair_similarity = data_pair_similarity,
        data_records = data_records,
        vec_group_columns = "continent_id"
      )

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(dplyr::pull(res, "n_seed_replicates"), 4L)
    testthat::expect_equal(dplyr::pull(res, "ceiling_median"), 0.7)
    testthat::expect_true(
      base::is.na(dplyr::pull(res, "similarity_production_seed_check"))
    )
  }
)

testthat::test_that(
  "summarise_association_ceiling() keeps a model without converged pairs",
  {
    data_records <-
      tibble::tibble(
        record_id = base::c(
          "a__seed_1",
          "a__seed_2",
          "b__seed_1",
          "b__seed_2"
        ),
        source_model_id = base::c("a", "a", "b", "b"),
        replicate_type = "seed",
        flag_converged = base::c(TRUE, TRUE, TRUE, FALSE)
      )

    data_pair_similarity <-
      tibble::tibble(
        record_id_1 = base::c("a__seed_1", "b__seed_1"),
        record_id_2 = base::c("a__seed_2", "b__seed_2"),
        method = "union_zero",
        similarity = base::c(0.9, 0.5)
      )

    res <-
      summarise_association_ceiling(
        data_pair_similarity = data_pair_similarity,
        data_records = data_records
      )

    testthat::expect_equal(
      dplyr::pull(res, "source_model_id"),
      base::c("a", "b")
    )

    data_model_b <-
      dplyr::filter(res, .data[["source_model_id"]] == "b")

    testthat::expect_equal(dplyr::pull(data_model_b, "n_seed_replicates"), 0L)
    testthat::expect_equal(dplyr::pull(data_model_b, "n_pairs_ceiling"), 0L)
    testthat::expect_equal(
      dplyr::pull(data_model_b, "n_seed_replicates_not_converged"),
      1L
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(data_model_b, "ceiling_median"))
    )
    testthat::expect_true(
      base::is.na(dplyr::pull(data_model_b, "ceiling_band"))
    )
  }
)

testthat::test_that(
  "summarise_association_ceiling() validates its inputs",
  {
    data_records <-
      tibble::tibble(
        record_id = "a__seed_1",
        source_model_id = "a",
        replicate_type = "seed",
        flag_converged = TRUE
      )

    testthat::expect_error(
      summarise_association_ceiling(
        data_pair_similarity = tibble::tibble(record_id_1 = "a__seed_1"),
        data_records = data_records
      ),
      "data_pair_similarity"
    )

    testthat::expect_error(
      summarise_association_ceiling(
        data_pair_similarity = tibble::tibble(
          record_id_1 = "a__seed_1",
          record_id_2 = "a__seed_2",
          method = "shared",
          similarity = 0.9
        ),
        data_records = dplyr::select(data_records, -"flag_converged")
      ),
      "data_records"
    )
  }
)
