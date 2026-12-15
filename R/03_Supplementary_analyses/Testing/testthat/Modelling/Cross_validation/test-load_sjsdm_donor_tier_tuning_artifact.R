testthat::test_that(
  "load_sjsdm_donor_tier_tuning_artifact() returns empty without donor",
  {
    data_context <-
      tibble::tibble(
        tier_id = "tier_receiver",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    res <-
      load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = NULL,
        data_model_context = data_context,
        read_target_function = function(name, store) {
          base::stop("The reader must not be called without a donor.")
        }
      )

    testthat::expect_s3_class(res, "data.frame")
    testthat::expect_equal(base::nrow(res), 0L)
    testthat::expect_equal(
      base::colnames(res),
      base::colnames(build_sjsdm_empty_tier_regularization_selection())
    )
  }
)

testthat::test_that(
  "load_sjsdm_donor_tier_tuning_artifact() validates arguments",
  {
    data_context <-
      tibble::tibble(
        tier_id = "tier_receiver",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    testthat::expect_error(
      load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = base::c("a", "b"),
        data_model_context = data_context
      ),
      regexp = "donor_profile"
    )

    testthat::expect_error(
      load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = "project_donor",
        data_model_context = dplyr::select(data_context, -"tier_id")
      ),
      regexp = "data_model_context"
    )

    testthat::expect_error(
      load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = "project_donor",
        data_model_context = data_context,
        config_file = base::tempfile(fileext = ".yml")
      ),
      regexp = "config_file"
    )

    testthat::expect_error(
      load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = "project_donor",
        data_model_context = data_context,
        read_target_function = "targets::tar_read_raw"
      ),
      regexp = "read_target_function"
    )
  }
)

testthat::test_that(
  "load_sjsdm_donor_tier_tuning_artifact() needs the donor tier",
  {
    file_config <-
      base::tempfile(fileext = ".yml")

    base::writeLines(
      text = base::c(
        "default:",
        "  target_store: Data/targets/default_store",
        "project_donor:",
        "  target_store: Data/targets/donor_store"
      ),
      con = file_config
    )

    testthat::expect_error(
      load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = "project_donor",
        data_model_context = tibble::tibble(
          tier_id = "tier_receiver",
          taxonomic_resolution = "genus",
          response_family = "binomial",
          predictor_structure = "spatial",
          candidate_table_hash = "hash_1"
        ),
        config_file = file_config,
        read_target_function = function(name, store) {
          base::stop("The reader must not be called without a donor tier.")
        }
      ),
      regexp = "tier_id"
    )
  }
)

testthat::test_that(
  "load_sjsdm_donor_tier_tuning_artifact() reads the donor tier",
  {
    file_config <-
      base::tempfile(fileext = ".yml")

    base::writeLines(
      text = base::c(
        "default:",
        "  target_store: Data/targets/default_store",
        "project_donor:",
        "  target_store: Data/targets/donor_store",
        "  model_fitting:",
        "    cross_validation:",
        "      tier_id: tier_donor"
      ),
      con = file_config
    )

    data_tuning_summary <-
      tidyr::crossing(
        source_id = base::c("id_a", "id_b"),
        repeat_id = 1:2,
        candidate_id = base::c("candidate_001", "candidate_002")
      ) |>
      dplyr::mutate(
        tier_id = "tier_donor",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1",
        alpha_cov = 0.5,
        alpha_coef = 0.5,
        alpha_spatial = 0.5,
        lambda_cov = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_001",
          0.1,
          0.2
        ),
        lambda_coef = 0.1,
        lambda_spatial = 0.1,
        n_response_values = 100L,
        negative_log_likelihood_per_response = dplyr::if_else(
          .data[["candidate_id"]] == "candidate_001",
          0.2,
          0.5
        ),
        summary_status = "ok"
      )

    list_tier_artifacts <-
      build_sjsdm_tier_tuning_artifacts(
        data_tuning_summary = data_tuning_summary,
        created_at = base::as.POSIXct("2026-12-13 12:00:00", tz = "UTC")
      )

    list_artifact <-
      build_sjsdm_artifact_envelope(
        artifact_type = "sjsdm_tier_tuning",
        payload = base::list(
          list_round_decisions = base::list(),
          data_regularization_selection =
            list_tier_artifacts[["data_artifacts"]] |>
            dplyr::mutate(artifact_schema_version = "2.0.0"),
          data_source_candidate_loss =
            list_tier_artifacts[["data_source_candidate_loss"]],
          data_candidate_aggregation =
            list_tier_artifacts[["data_candidate_aggregation"]],
          data_selection_sensitivity =
            list_tier_artifacts[["data_selection_sensitivity"]]
        ),
        provenance = build_sjsdm_artifact_provenance(
          pipeline_id = "pipeline_sjsdm_tier_tuning",
          configuration_profile = "project_donor"
        )
      )

    data_context <-
      tibble::tibble(
        tier_id = "tier_receiver",
        taxonomic_resolution = "genus",
        response_family = "binomial",
        predictor_structure = "spatial",
        candidate_table_hash = "hash_1"
      )

    environment_reads <-
      base::new.env(parent = base::emptyenv())

    res <-
      load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = "project_donor",
        data_model_context = data_context,
        config_file = file_config,
        read_target_function = function(name, store) {
          environment_reads[["store"]] <- store
          return(list_artifact)
        }
      )

    res_other_hash <-
      load_sjsdm_donor_tier_tuning_artifact(
        donor_profile = "project_donor",
        data_model_context = dplyr::mutate(
          data_context,
          candidate_table_hash = "hash_other"
        ),
        config_file = file_config,
        read_target_function = function(name, store) {
          return(list_artifact)
        }
      )

    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(dplyr::pull(res, "candidate_id"), "candidate_001")
    testthat::expect_equal(dplyr::pull(res, "tier_id"), "tier_donor")
    testthat::expect_equal(dplyr::pull(res, "source_tier"), "tier_donor")
    testthat::expect_true(
      stringr::str_ends(
        environment_reads[["store"]],
        "Data/targets/donor_store/pipeline_sjsdm_tier_tuning"
      )
    )
    testthat::expect_equal(base::nrow(res_other_hash), 0L)
  }
)
