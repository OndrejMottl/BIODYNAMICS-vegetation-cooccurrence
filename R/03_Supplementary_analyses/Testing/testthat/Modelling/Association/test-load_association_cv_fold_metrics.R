testthat::test_that(
  "load_association_cv_fold_metrics() reads each model once",
  {
    list_fold_metrics <-
      build_association_ridge_cv_fold_metrics_fixture()

    list_store <-
      base::list(
        store_a = base::list(
          data_sjsdm_candidate_fold_metrics_timeslice_14000 =
            purrr::chuck(list_fold_metrics, "data_production") |>
            dplyr::filter(.data[["source_model_id"]] == "model_a") |>
            dplyr::select(-"source_model_id")
        ),
        store_b = base::list(
          data_sjsdm_candidate_fold_metrics_genus =
            purrr::chuck(list_fold_metrics, "data_production") |>
            dplyr::filter(.data[["source_model_id"]] == "model_b") |>
            dplyr::select(-"source_model_id")
        )
      )

    n_reads <-
      0L

    res <-
      load_association_cv_fold_metrics(
        data_design = tibble::tibble(
          source_model_id = base::c("model_a", "model_a", "model_b"),
          store_path = base::c("store_a", "store_a", "store_b"),
          target_suffix = base::c("timeslice_14000", "timeslice_14000", "genus")
        ),
        read_target_fn = function(
          name,
          store
        ) {
          n_reads <<-
            n_reads + 1L
          purrr::chuck(list_store, store, name)
        }
      )

    testthat::expect_s3_class(res, "tbl_df")
    testthat::expect_equal(n_reads, 2L)
    testthat::expect_equal(base::names(res)[[1L]], "source_model_id")
    testthat::expect_equal(
      base::nrow(res),
      base::nrow(
        purrr::chuck(list_fold_metrics, "data_production") |>
          dplyr::filter(
            .data[["source_model_id"]] %in% base::c("model_a", "model_b")
          )
      )
    )
  }
)

testthat::test_that(
  "load_association_cv_fold_metrics() rejects invalid input",
  {
    testthat::expect_error(
      load_association_cv_fold_metrics(
        data_design = tibble::tibble(source_model_id = "model_a")
      ),
      regexp = "data_design"
    )

    testthat::expect_error(
      load_association_cv_fold_metrics(
        data_design = tibble::tibble(
          source_model_id = base::c("model_a", "model_a"),
          store_path = base::c("store_a", "store_b"),
          target_suffix = "genus"
        ),
        read_target_fn = function(
          name,
          store
        ) {
          NULL
        }
      ),
      regexp = "more than one store"
    )

    testthat::expect_error(
      load_association_cv_fold_metrics(
        data_design = tibble::tibble(
          source_model_id = "model_a",
          store_path = "store_a",
          target_suffix = "genus"
        ),
        read_target_fn = "not a function"
      ),
      regexp = "read_target_fn"
    )
  }
)
