testthat::test_that(
  "run_association_refit_pipeline() runs and returns the store",
  {
    list_run_arguments <- NULL

    res <-
      run_association_refit_pipeline(
        path_pipeline = "pipeline.R",
        vec_production_store_paths = base::c("store_a", "store_b"),
        run_fn = function(...) {
          list_run_arguments <<- base::list(...)
        },
        checksum_fn = function(vec_store_paths) {
          tibble::tibble(store_path = vec_store_paths, meta_md5 = "same")
        },
        store_path = "store_refits",
        verbose = FALSE
      )

    testthat::expect_identical(res, "store_refits")
    testthat::expect_identical(
      list_run_arguments[["sel_script"]],
      "pipeline.R"
    )
  }
)

testthat::test_that(
  "run_association_refit_pipeline() reports a changed production store",
  {
    n_calls <- 0L

    testthat::expect_error(
      run_association_refit_pipeline(
        path_pipeline = "pipeline.R",
        vec_production_store_paths = "store_a",
        # The change is reported even when the pipeline itself failed.
        run_fn = function(...) base::stop("fit failed"),
        checksum_fn = function(vec_store_paths) {
          n_calls <<- n_calls + 1L
          tibble::tibble(
            store_path = vec_store_paths,
            meta_md5 = base::as.character(n_calls)
          )
        },
        store_path = "store_refits",
        verbose = FALSE
      ),
      "production store changed"
    )
  }
)

testthat::test_that(
  "run_association_refit_pipeline() names the failed targets",
  {
    testthat::expect_error(
      run_association_refit_pipeline(
        path_pipeline = "pipeline.R",
        vec_production_store_paths = "store_a",
        run_fn = function(...) base::stop("fit failed"),
        checksum_fn = function(vec_store_paths) {
          tibble::tibble(store_path = vec_store_paths, meta_md5 = "same")
        },
        store_path = "store_refits",
        meta_fn = function(...) tibble::tibble(name = "fit_abc"),
        verbose = FALSE
      ),
      "fit_abc"
    )
  }
)

testthat::test_that(
  "run_association_refit_pipeline() validates its inputs",
  {
    testthat::expect_error(
      run_association_refit_pipeline(
        path_pipeline = "pipeline.R",
        vec_production_store_paths = base::character(0),
        store_path = "store_refits"
      ),
      "one or more paths"
    )
  }
)
