testthat::test_that(
  "build_association_penalised_ridge_design() validates its inputs",
  {
    list_config <-
      build_association_penalised_ridge_config_fixture()

    testthat::expect_error(
      build_association_penalised_ridge_design(
        data_source_records = "records",
        list_config = list_config
      ),
      regexp = "data_source_records"
    )

    testthat::expect_error(
      build_association_penalised_ridge_design(
        data_source_records =
          build_association_recovery_source_records_fixture(),
        list_config = list_config[base::c("stages", "seeds")]
      ),
      regexp = "list_config"
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() selects every penalised model",
  {
    res <-
      build_association_penalised_ridge_design(
        data_source_records =
          build_association_recovery_source_records_fixture(),
        list_config = build_association_penalised_ridge_config_fixture()
      )

    data_production_seed <-
      res |>
      dplyr::filter(
        .data[["replicate_type"]] == "production_seed",
        .data[["regularization_variant"]] == "ridge"
      )

    testthat::expect_setequal(
      dplyr::pull(data_production_seed, "source_model_id"),
      base::c(
        "paleo_temporal__europe__genus__timeslice_14000",
        "paleo_temporal__america__genus__timeslice_19500",
        "paleo_temporal__asia__genus__timeslice_1500",
        "paleo_spatial__eu_r004__genus",
        "paleo_spatial__eu_r005_l010__genus",
        "paleo_spatial__eu_r009_l003__genus",
        "paleo_spatial__eu_r004__family"
      )
    )

    testthat::expect_equal(base::nrow(res), 21L)
    testthat::expect_equal(
      base::anyDuplicated(dplyr::pull(res, "replicate_id")),
      0L
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() limits seeds and variants",
  {
    res <-
      build_association_penalised_ridge_design(
        data_source_records =
          build_association_recovery_source_records_fixture(),
        list_config = build_association_penalised_ridge_config_fixture()
      )

    data_seed <-
      dplyr::filter(res, .data[["replicate_type"]] == "seed")

    testthat::expect_setequal(
      base::unique(dplyr::pull(data_seed, "source_model_id")),
      base::c(
        "paleo_temporal__europe__genus__timeslice_14000",
        "paleo_temporal__america__genus__timeslice_19500",
        "paleo_spatial__eu_r004__genus",
        "paleo_spatial__eu_r005_l010__genus",
        "paleo_spatial__eu_r004__family"
      )
    )

    testthat::expect_true(
      base::all(dplyr::pull(data_seed, "regularization_variant") == "ridge")
    )

    data_no_penalty <-
      dplyr::filter(res, .data[["regularization_variant"]] == "no_penalty")

    testthat::expect_setequal(
      dplyr::pull(data_no_penalty, "source_model_id"),
      base::c(
        "paleo_temporal__europe__genus__timeslice_14000",
        "paleo_temporal__america__genus__timeslice_19500",
        "paleo_temporal__asia__genus__timeslice_1500"
      )
    )

    testthat::expect_true(
      base::all(
        dplyr::pull(data_no_penalty, "replicate_type") == "production_seed"
      )
    )

    data_control <-
      dplyr::filter(res, .data[["regularization_variant"]] == "production")

    testthat::expect_equal(
      dplyr::pull(data_control, "source_model_id"),
      "paleo_temporal__europe__genus__timeslice_14000"
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() replicates from 10 taxa on",
  {
    data_source_records <-
      build_association_recovery_source_records_fixture() |>
      dplyr::mutate(
        n_taxa = dplyr::case_when(
          .data[["record_id"]] == "paleo_spatial__eu_r004__genus" ~ 10L,
          .data[["record_id"]] == "paleo_spatial__eu_r005_l010__genus" ~ 9L,
          .default = .data[["n_taxa"]]
        )
      )

    res <-
      build_association_penalised_ridge_design(
        data_source_records = data_source_records,
        list_config = build_association_penalised_ridge_config_fixture()
      )

    vec_models_replicated <-
      res |>
      dplyr::filter(.data[["replicate_type"]] == "seed") |>
      dplyr::pull("source_model_id")

    testthat::expect_true(
      "paleo_spatial__eu_r004__genus" %in% vec_models_replicated
    )
    testthat::expect_false(
      "paleo_spatial__eu_r005_l010__genus" %in% vec_models_replicated
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() adds the model columns",
  {
    res <-
      build_association_penalised_ridge_design(
        data_source_records =
          build_association_recovery_source_records_fixture(),
        list_config = build_association_penalised_ridge_config_fixture()
      )

    testthat::expect_true(
      base::all(
        base::c(
          "resolution_id",
          "n_taxa_source",
          "flag_variance_partition",
          "n_seed_replicates"
        ) %in%
          base::names(res)
      )
    )

    testthat::expect_identical(
      dplyr::pull(res, "flag_variance_partition"),
      dplyr::pull(res, "replicate_type") == "production_seed"
    )

    data_family <-
      dplyr::filter(res, .data[["resolution_id"]] == "family")

    testthat::expect_true(
      base::all(
        dplyr::pull(data_family, "config_target_name") ==
          "config_model_fitting_family"
      )
    )

    testthat::expect_true(
      base::all(dplyr::pull(data_family, "n_taxa_source") == 15L)
    )

    data_replicates <-
      res |>
      dplyr::filter(.data[["regularization_variant"]] != "production") |>
      dplyr::distinct(
        .data[["source_model_id"]],
        .data[["regularization_variant"]],
        .data[["n_seed_replicates"]],
        .data[["n_taxa_source"]]
      )

    testthat::expect_true(
      base::all(
        dplyr::pull(
          dplyr::filter(
            data_replicates,
            .data[["regularization_variant"]] == "ridge",
            .data[["n_taxa_source"]] >= 10L
          ),
          "n_seed_replicates"
        ) == 2L
      )
    )

    testthat::expect_true(
      base::all(
        dplyr::pull(
          dplyr::filter(
            data_replicates,
            .data[["regularization_variant"]] == "no_penalty" |
              .data[["n_taxa_source"]] < 10L
          ),
          "n_seed_replicates"
        ) == 0L
      )
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() skips unselected resolutions",
  {
    list_config <-
      build_association_penalised_ridge_config_fixture()

    list_config[["record_ids"]] <-
      base::c(
        "paleo_temporal__europe__genus__timeslice_14000",
        "paleo_spatial__eu_r005_l010__genus"
      )

    res <-
      build_association_penalised_ridge_design(
        data_source_records =
          build_association_recovery_source_records_fixture(),
        list_config = list_config
      )

    testthat::expect_setequal(
      base::unique(dplyr::pull(res, "source_model_id")),
      list_config[["record_ids"]]
    )

    testthat::expect_true(
      base::all(dplyr::pull(res, "resolution_id") == "genus")
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() aborts on bad selections",
  {
    list_config <-
      build_association_penalised_ridge_config_fixture()

    data_records <-
      build_association_recovery_source_records_fixture()

    data_records_strength <-
      data_records |>
      dplyr::mutate(
        lambda_cov = dplyr::if_else(
          .data[["record_id"]] == "paleo_spatial__eu_r004__genus",
          0.2,
          .data[["lambda_cov"]]
        )
      )

    testthat::expect_error(
      build_association_penalised_ridge_design(
        data_source_records = data_records_strength,
        list_config = list_config
      ),
      regexp = "strength"
    )

    list_config_none <- list_config

    list_config_none[["record_ids"]] <- "no_such_record"

    testthat::expect_error(
      build_association_penalised_ridge_design(
        data_source_records = data_records,
        list_config = list_config_none
      ),
      regexp = "No record"
    )

    list_config_control <- list_config

    list_config_control[["record_ids"]] <-
      "paleo_spatial__eu_r005_l010__genus"

    testthat::expect_error(
      build_association_penalised_ridge_design(
        data_source_records = data_records,
        list_config = list_config_control
      ),
      regexp = "control"
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() skips unreplicable models",
  {
    data_records <-
      build_association_recovery_source_records_fixture() |>
      dplyr::mutate(
        selection_status = dplyr::if_else(
          .data[["record_id"]] == "paleo_spatial__eu_r009_l003__genus",
          "selected_after_incomplete_unit_cv",
          .data[["selection_status"]]
        )
      )

    testthat::expect_warning(
      res <-
        build_association_penalised_ridge_design(
          data_source_records = data_records,
          list_config = build_association_penalised_ridge_config_fixture()
        ),
      regexp = "paleo_spatial__eu_r009_l003__genus"
    )

    testthat::expect_no_warning(
      res_silent <-
        build_association_penalised_ridge_design(
          data_source_records = data_records,
          list_config = build_association_penalised_ridge_config_fixture(),
          verbose = FALSE
        )
    )

    testthat::expect_identical(res_silent, res)

    testthat::expect_false(
      "paleo_spatial__eu_r009_l003__genus" %in%
        dplyr::pull(res, "source_model_id")
    )

    testthat::expect_equal(base::nrow(res), 20L)

    testthat::expect_error(
      build_association_penalised_ridge_design(
        data_source_records = dplyr::select(data_records, -"selection_status"),
        list_config = build_association_penalised_ridge_config_fixture()
      ),
      regexp = "selection_status"
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() needs named settings",
  {
    list_config <-
      build_association_penalised_ridge_config_fixture()

    data_records <-
      build_association_recovery_source_records_fixture()

    base::c("variants", "resolutions") |>
      purrr::walk(
        .f = ~ {
          element <- .x

          list_config_empty <- list_config

          list_config_empty[[element]] <-
            base::list()

          list_config_unnamed <- list_config

          list_config_unnamed[[element]] <-
            base::unname(list_config[[element]])

          base::list(list_config_empty, list_config_unnamed) |>
            purrr::walk(
              .f = ~ testthat::expect_error(
                build_association_penalised_ridge_design(
                  data_source_records = data_records,
                  list_config = .x
                ),
                regexp = stringr::str_c(element, "` must be a non-empty")
              )
            )
        }
      )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() validates its settings",
  {
    list_config <-
      build_association_penalised_ridge_config_fixture()

    data_records <-
      build_association_recovery_source_records_fixture()

    list_config_stages <- list_config

    list_config_stages[["stages"]] <- "temporl"

    list_config_variant_stages <- list_config

    list_config_variant_stages[["variants"]][["no_penalty"]][["stages"]] <-
      "temporl"

    base::list(list_config_stages, list_config_variant_stages) |>
      purrr::walk(
        .f = ~ testthat::expect_error(
          build_association_penalised_ridge_design(
            data_source_records = data_records,
            list_config = .x
          ),
          regexp = "stages"
        )
      )

    base::c("min_n_taxa", "min_n_taxa_seed_replicates") |>
      purrr::walk(
        .f = ~ {
          element <- .x

          base::list("10", base::c(5, 10), NA_real_) |>
            purrr::walk(
              .f = ~ {
                list_config_number <- list_config

                list_config_number[[element]] <- .x

                testthat::expect_error(
                  build_association_penalised_ridge_design(
                    data_source_records = data_records,
                    list_config = list_config_number
                  ),
                  regexp = stringr::str_c(element, "` must be one number")
                )
              }
            )
        }
      )

    testthat::expect_error(
      build_association_penalised_ridge_design(
        data_source_records = data_records,
        list_config = list_config,
        verbose = "yes"
      ),
      regexp = "verbose"
    )
  }
)

testthat::test_that(
  "build_association_penalised_ridge_design() splits the resolutions",
  {
    list_record_ids <-
      base::list()

    # This checks an internal call on purpose: the recovery design filters
    #   by resolution again, so a wrong selection does not show in the
    #   output. The ridge design looks the recovery design up in its own
    #   environment, so a stub there records each selection.
    environment_stub <-
      rlang::env(
        base::globalenv(),
        build_association_recovery_design = function(
          data_source_records,
          list_config
        ) {
          list_selection <-
            purrr::chuck(list_config, "selection")

          list_record_ids[[purrr::chuck(list_selection, "resolution_id")]] <<-
            purrr::chuck(list_selection, "record_ids")

          build_association_recovery_design(
            data_source_records = data_source_records,
            list_config = list_config
          )
        }
      )

    rlang::exec(
      rlang::set_env(
        build_association_penalised_ridge_design,
        environment_stub
      ),
      data_source_records =
        build_association_recovery_source_records_fixture(),
      list_config = build_association_penalised_ridge_config_fixture()
    )

    testthat::expect_equal(
      purrr::chuck(list_record_ids, "family"),
      "paleo_spatial__eu_r004__family"
    )

    testthat::expect_length(purrr::chuck(list_record_ids, "genus"), 6L)
  }
)
