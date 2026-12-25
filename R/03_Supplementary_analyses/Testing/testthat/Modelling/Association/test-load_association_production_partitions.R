testthat::test_that(
  "load_association_production_partitions() validates its inputs",
  {
    testthat::expect_error(
      load_association_production_partitions(data_design = "design"),
      regexp = "data_design"
    )

    testthat::expect_error(
      load_association_production_partitions(
        data_design = tibble::tibble(source_model_id = "a")
      ),
      regexp = "model_route"
    )

    testthat::expect_error(
      load_association_production_partitions(
        data_design = tibble::tibble(
          source_model_id = "a",
          store_path = "store",
          target_suffix = "genus",
          model_route = "other"
        ),
        read_target_fn = function(
          name,
          store
        ) {
          NULL
        }
      ),
      regexp = "route"
    )

    testthat::expect_error(
      load_association_production_partitions(
        data_design = tibble::tibble(
          source_model_id = "a",
          store_path = "store",
          target_suffix = "genus",
          model_route = "main"
        ),
        read_target_fn = "read"
      ),
      regexp = "read_target_fn"
    )
  }
)

testthat::test_that(
  "load_association_production_partitions() reads the route's partition",
  {
    vec_targets_read <-
      base::character()

    data_design <-
      tibble::tibble(
        source_model_id = base::c("model_a", "model_a", "model_b"),
        store_path = base::c("store_a", "store_a", "store_b"),
        target_suffix = base::c("genus", "genus", "timeslice_1500"),
        model_route = base::c("main", "main", "low_coverage")
      )

    res <-
      load_association_production_partitions(
        data_design = data_design,
        read_target_fn = function(
          name,
          store
        ) {
          vec_targets_read <<-
            base::c(vec_targets_read, stringr::str_c(store, "/", name))
          base::structure(
            base::list(results = base::data.frame(models = name)),
            class = "sjSDManova"
          )
        }
      )

    testthat::expect_equal(base::nrow(res), 2L)
    testthat::expect_named(
      res,
      base::c(
        "source_model_id",
        "partition_target_name",
        "list_variance_partition"
      )
    )
    testthat::expect_equal(
      dplyr::pull(res, "partition_target_name"),
      base::c(
        "list_jsdm_variance_partition_genus",
        "list_low_coverage_jsdm_variance_partition_timeslice_1500"
      )
    )
    testthat::expect_setequal(
      vec_targets_read,
      base::c(
        "store_a/list_jsdm_variance_partition_genus",
        "store_b/list_low_coverage_jsdm_variance_partition_timeslice_1500"
      )
    )
    testthat::expect_s3_class(
      dplyr::pull(res, "list_variance_partition")[[2L]],
      "sjSDManova"
    )
  }
)
