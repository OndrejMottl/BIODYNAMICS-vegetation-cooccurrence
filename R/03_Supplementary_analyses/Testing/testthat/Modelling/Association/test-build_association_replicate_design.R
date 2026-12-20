testthat::test_that(
  "build_association_replicate_design() lists one row per refit",
  {
    list_config <-
      base::list(
        models = base::list(
          temporal_europe_6000 = base::list(
            model_family = "paleo_temporal",
            continent_id = "europe",
            tier = "temporal",
            unit_id = "europe",
            age = 6000,
            store_path = "Data/targets/temporal/pipeline_paleo_temporal",
            target_suffix = "timeslice_6000",
            config_target_name = "config_model_fitting",
            model_route = "main",
            covariance_penalty = "unpenalised",
            n_seed_replicates = 3L,
            flag_taxon_subsets = TRUE
          ),
          spatial_local_eu_r005_l006 = base::list(
            model_family = "paleo_spatial",
            continent_id = "europe",
            tier = "local",
            unit_id = "eu_r005_l006",
            age = NULL,
            store_path = "Data/targets/local/pipeline_paleo_spatial",
            target_suffix = "genus",
            config_target_name = "config_model_fitting_genus",
            model_route = "main",
            covariance_penalty = "unpenalised",
            n_seed_replicates = 2L,
            flag_taxon_subsets = FALSE
          )
        ),
        seeds = base::c(11L, 12L, 13L),
        production_seed = 900723L,
        taxon_subset = base::list(
          fractions = base::c(0.5, 0.75),
          seeds = base::c(21L, 22L)
        )
      )

    res <-
      build_association_replicate_design(list_config = list_config)

    testthat::expect_s3_class(res, "tbl_df")

    # temporal: 1 production seed + 3 seeds + 2 fractions x 2 subsets;
    #   spatial: 1 production seed + 2 seeds
    testthat::expect_equal(base::nrow(res), 8L + 3L)
    testthat::expect_equal(
      base::anyDuplicated(dplyr::pull(res, "replicate_id")),
      0L
    )

    data_temporal <-
      dplyr::filter(res, .data[["source_model_id"]] == "temporal_europe_6000")

    testthat::expect_equal(
      base::sort(base::unique(dplyr::pull(data_temporal, "replicate_type"))),
      base::c("production_seed", "seed", "taxon_subset")
    )
    testthat::expect_equal(
      dplyr::pull(
        dplyr::filter(data_temporal, .data[["replicate_type"]] == "seed"),
        "seed"
      ),
      base::c(11L, 12L, 13L)
    )
    testthat::expect_equal(
      dplyr::pull(
        dplyr::filter(
          data_temporal,
          .data[["replicate_type"]] == "production_seed"
        ),
        "seed"
      ),
      900723L
    )
    testthat::expect_true(
      "temporal_europe_6000__subset_050_21" %in%
        dplyr::pull(data_temporal, "replicate_id")
    )

    data_subsets <-
      dplyr::filter(res, .data[["replicate_type"]] == "taxon_subset")

    testthat::expect_equal(
      dplyr::pull(data_subsets, "subset_fraction"),
      base::c(0.5, 0.5, 0.75, 0.75)
    )
    testthat::expect_equal(
      dplyr::pull(data_subsets, "subset_seed"),
      dplyr::pull(data_subsets, "seed")
    )

    data_spatial <-
      dplyr::filter(
        res,
        .data[["source_model_id"]] == "spatial_local_eu_r005_l006"
      )

    testthat::expect_true(base::all(base::is.na(data_spatial[["age"]])))
    testthat::expect_true(
      base::all(base::is.na(data_spatial[["subset_fraction"]]))
    )
    testthat::expect_equal(
      base::unique(dplyr::pull(data_spatial, "config_target_name")),
      "config_model_fitting_genus"
    )
    testthat::expect_equal(
      base::unique(dplyr::pull(data_spatial, "model_target_name")),
      "mod_jsdm_selected_genus"
    )
    testthat::expect_equal(
      base::unique(dplyr::pull(data_temporal, "selection_target_name")),
      "data_sjsdm_regularization_selection_for_fit_timeslice_6000"
    )
  }
)

testthat::test_that(
  "build_association_replicate_design() names the low-coverage targets",
  {
    res <-
      build_association_replicate_design(
        list_config = base::list(
          models = base::list(
            temporal_europe_17000 = base::list(
              model_family = "paleo_temporal",
              continent_id = "europe",
              tier = "temporal",
              unit_id = "europe",
              age = 17000,
              store_path = "Data/targets/temporal/pipeline_paleo_temporal",
              target_suffix = "timeslice_17000",
              config_target_name = "config_model_fitting",
              model_route = "low_coverage",
              covariance_penalty = "unpenalised",
              n_seed_replicates = 1L,
              flag_taxon_subsets = FALSE
            )
          ),
          seeds = 11L,
          production_seed = 900723L,
          taxon_subset = base::list(fractions = 0.5, seeds = 21L)
        )
      )

    testthat::expect_equal(
      base::unique(dplyr::pull(res, "selection_target_name")),
      "data_low_coverage_regularization_selection_timeslice_17000"
    )
    testthat::expect_equal(
      base::unique(dplyr::pull(res, "model_target_name")),
      "mod_low_coverage_jsdm_selected_timeslice_17000"
    )
  }
)

testthat::test_that(
  "build_association_replicate_design() rejects reused or short seeds",
  {
    list_model <-
      base::list(
        model_family = "paleo_temporal",
        continent_id = "europe",
        tier = "temporal",
        unit_id = "europe",
        age = 6000,
        store_path = "Data/targets/temporal/pipeline_paleo_temporal",
        target_suffix = "timeslice_6000",
        config_target_name = "config_model_fitting",
        model_route = "main",
        covariance_penalty = "unpenalised",
        n_seed_replicates = 3L,
        flag_taxon_subsets = FALSE
      )

    testthat::expect_error(
      build_association_replicate_design(
        list_config = base::list(
          models = base::list(temporal_europe_6000 = list_model),
          seeds = base::c(11L, 12L),
          production_seed = 900723L,
          taxon_subset = base::list(fractions = 0.5, seeds = 21L)
        )
      ),
      regexp = "seeds"
    )

    testthat::expect_error(
      build_association_replicate_design(
        list_config = base::list(
          models = base::list(temporal_europe_6000 = list_model),
          seeds = base::c(11L, 12L, 900723L),
          production_seed = 900723L,
          taxon_subset = base::list(fractions = 0.5, seeds = 21L)
        )
      ),
      regexp = "distinct"
    )

    testthat::expect_error(
      build_association_replicate_design(
        list_config = base::list(
          models = base::list(temporal_europe_6000 = list_model),
          seeds = base::c(11L, 12L, 13L),
          production_seed = 900723L,
          taxon_subset = base::list(fractions = 1.5, seeds = 21L)
        )
      ),
      regexp = "fractions"
    )
  }
)
