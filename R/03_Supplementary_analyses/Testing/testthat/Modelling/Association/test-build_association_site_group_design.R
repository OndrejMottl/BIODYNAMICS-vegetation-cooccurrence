testthat::test_that(
  "build_association_site_group_design() lists every refit",
  {
    list_fixture <-
      build_association_site_group_fixture()

    res <-
      build_association_site_group_design(
        data_source_records = list_fixture[["data_source_records"]],
        list_config = list_fixture[["list_config"]]
      )

    # 6 slices x 2 groups x (2 divisions x (1 + 4 regions) + 1 division).
    testthat::expect_identical(base::nrow(res), 132L)
    testthat::expect_identical(
      base::anyDuplicated(dplyr::pull(res, "replicate_id")),
      0L
    )

    # Regions are left out only where the split type asks for it, and the
    #   refits on whole groups come first.
    data_blocks <-
      dplyr::filter(res, .data[["split_type"]] == "blocks")

    testthat::expect_true(
      base::all(base::is.na(dplyr::pull(data_blocks, "region_left_out")))
    )
    testthat::expect_true(
      base::all(
        base::is.na(dplyr::pull(res, "region_left_out")[1:36])
      )
    )
    testthat::expect_identical(
      base::unique(dplyr::pull(res, "seed")),
      900723L
    )
    testthat::expect_identical(
      base::unique(dplyr::pull(res, "config_target_name")),
      "config_model_fitting"
    )
  }
)

testthat::test_that(
  "build_association_site_group_design() restricts the refitted ages",
  {
    list_fixture <-
      build_association_site_group_fixture()

    list_config <-
      base::c(
        list_fixture[["list_config"]],
        base::list(ages_refitted = 2000)
      )

    res <-
      build_association_site_group_design(
        data_source_records = list_fixture[["data_source_records"]],
        list_config = list_config
      )

    testthat::expect_identical(
      base::unique(dplyr::pull(res, "age")),
      2000
    )
    testthat::expect_identical(base::nrow(res), 44L)
  }
)

testthat::test_that(
  "build_association_site_group_design() refuses unsuitable models",
  {
    list_fixture <-
      build_association_site_group_fixture()

    testthat::expect_error(
      build_association_site_group_design(
        data_source_records = dplyr::mutate(
          list_fixture[["data_source_records"]],
          lambda_cov = dplyr::if_else(.data[["age"]] == 1000, 0.1, 0)
        ),
        list_config = list_fixture[["list_config"]]
      ),
      "no covariance penalty"
    )
    testthat::expect_error(
      build_association_site_group_design(
        data_source_records = dplyr::mutate(
          list_fixture[["data_source_records"]],
          record_status = "error"
        ),
        list_config = list_fixture[["list_config"]]
      ),
      "one fitted production model"
    )
    testthat::expect_error(
      build_association_site_group_design(
        data_source_records = tibble::tibble(age = 1000),
        list_config = list_fixture[["list_config"]]
      ),
      "record_id"
    )
  }
)
