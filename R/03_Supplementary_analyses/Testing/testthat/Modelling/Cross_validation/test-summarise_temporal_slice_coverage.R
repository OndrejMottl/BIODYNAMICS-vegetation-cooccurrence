testthat::test_that(
  "summarise_temporal_slice_coverage() validates inputs",
  {
    data_feasibility <-
      tibble::tibble(
        n_locations = 20L,
        n_samples = 20L,
        n_taxa = 3L,
        cv_feasibility_status = "full_model_infeasible"
      )

    data_regularization <-
      tibble::tibble(
        selection_status = "selected",
        regularization_source = "borrowed_tier",
        source_tier = "tier_b",
        candidate_id = "candidate_008"
      )

    mat_community <-
      base::matrix(
        data = 0,
        nrow = 2L,
        ncol = 9L
      )

    testthat::expect_error(
      summarise_temporal_slice_coverage(
        slice_id = 500,
        age = 500,
        data_feasibility = data_feasibility,
        data_feasibility_low_coverage = data_feasibility,
        data_regularization_low_coverage = data_regularization,
        data_community_matrix = mat_community
      ),
      regexp = "slice_id"
    )

    testthat::expect_error(
      summarise_temporal_slice_coverage(
        slice_id = "timeslice_500",
        age = "500",
        data_feasibility = data_feasibility,
        data_feasibility_low_coverage = data_feasibility,
        data_regularization_low_coverage = data_regularization,
        data_community_matrix = mat_community
      ),
      regexp = "age"
    )

    testthat::expect_error(
      summarise_temporal_slice_coverage(
        slice_id = "timeslice_500",
        age = 500,
        data_feasibility = dplyr::select(data_feasibility, -"n_taxa"),
        data_feasibility_low_coverage = data_feasibility,
        data_regularization_low_coverage = data_regularization,
        data_community_matrix = mat_community
      ),
      regexp = "data_feasibility"
    )

    testthat::expect_error(
      summarise_temporal_slice_coverage(
        slice_id = "timeslice_500",
        age = 500,
        data_feasibility = data_feasibility,
        data_feasibility_low_coverage = data_feasibility,
        data_regularization_low_coverage = dplyr::select(
          data_regularization,
          -"selection_status"
        ),
        data_community_matrix = mat_community
      ),
      regexp = "data_regularization_low_coverage"
    )

    testthat::expect_error(
      summarise_temporal_slice_coverage(
        slice_id = "timeslice_500",
        age = 500,
        data_feasibility = data_feasibility,
        data_feasibility_low_coverage = data_feasibility,
        data_regularization_low_coverage = data_regularization,
        data_community_matrix = base::list()
      ),
      regexp = "data_community_matrix"
    )
  }
)

testthat::test_that(
  "summarise_temporal_slice_coverage() reports a low-coverage model",
  {
    res <-
      summarise_temporal_slice_coverage(
        slice_id = "timeslice_6500",
        age = 6500,
        data_feasibility = tibble::tibble(
          n_locations = 22L,
          n_samples = 22L,
          n_taxa = 5L,
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_feasibility_low_coverage = tibble::tibble(
          n_locations = 22L,
          n_samples = 22L,
          n_taxa = 6L,
          cv_feasibility_status = "tier_pooled_regularization_required"
        ),
        data_regularization_low_coverage = tibble::tibble(
          selection_status = "selected",
          regularization_source = "borrowed_tier",
          source_tier = "tier_b",
          candidate_id = "candidate_008"
        ),
        data_community_matrix = base::matrix(
          data = 0,
          nrow = 22L,
          ncol = 9L
        )
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(base::nrow(res), 1L)
    testthat::expect_equal(
      base::colnames(res),
      base::c(
        "slice_id",
        "age",
        "n_locations",
        "n_samples",
        "n_taxa_total",
        "n_taxa_informative",
        "n_taxa_informative_low_coverage",
        "cv_feasibility_status",
        "cv_feasibility_status_low_coverage",
        "selection_status_low_coverage",
        "model_source",
        "regularization_source_low_coverage",
        "source_tier_low_coverage",
        "candidate_id_low_coverage"
      )
    )
    testthat::expect_equal(dplyr::pull(res, "slice_id"), "timeslice_6500")
    testthat::expect_equal(dplyr::pull(res, "age"), 6500)
    testthat::expect_equal(dplyr::pull(res, "n_locations"), 22L)
    testthat::expect_equal(dplyr::pull(res, "n_taxa_total"), 9L)
    testthat::expect_equal(dplyr::pull(res, "n_taxa_informative"), 5L)
    testthat::expect_equal(
      dplyr::pull(res, "n_taxa_informative_low_coverage"),
      6L
    )
    testthat::expect_equal(dplyr::pull(res, "model_source"), "low_coverage")
    testthat::expect_equal(
      dplyr::pull(res, "regularization_source_low_coverage"),
      "borrowed_tier"
    )
    testthat::expect_equal(
      dplyr::pull(res, "source_tier_low_coverage"),
      "tier_b"
    )
    testthat::expect_equal(
      dplyr::pull(res, "candidate_id_low_coverage"),
      "candidate_008"
    )
  }
)

testthat::test_that(
  "summarise_temporal_slice_coverage() maps the model source",
  {
    vec_selection_status <-
      base::c(
        "main_route",
        "selected",
        "full_model_infeasible",
        "regularization_unavailable"
      )

    vec_model_source <-
      vec_selection_status |>
      purrr::map_chr(
        .f = ~ summarise_temporal_slice_coverage(
          slice_id = "timeslice_0",
          age = 0,
          data_feasibility = tibble::tibble(
            n_locations = 30L,
            n_samples = 30L,
            n_taxa = 9L,
            cv_feasibility_status = "grouped_kfold_feasible"
          ),
          data_feasibility_low_coverage = tibble::tibble(
            n_locations = 30L,
            n_samples = 30L,
            n_taxa = 14L,
            cv_feasibility_status = "tier_pooled_regularization_required"
          ),
          data_regularization_low_coverage = tibble::tibble(
            selection_status = .x,
            regularization_source = "none",
            source_tier = NA_character_,
            candidate_id = NA_character_
          ),
          data_community_matrix = base::matrix(
            data = 0,
            nrow = 30L,
            ncol = 33L
          )
        ) |>
          dplyr::pull("model_source")
      )

    testthat::expect_equal(
      vec_model_source,
      base::c("main", "low_coverage", "none", "none")
    )
  }
)
