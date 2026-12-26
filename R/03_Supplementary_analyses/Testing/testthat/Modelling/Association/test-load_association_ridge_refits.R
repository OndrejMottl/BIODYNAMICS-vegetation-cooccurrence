testthat::test_that(
  "load_association_ridge_refits() loads the production-seed refits",
  {
    list_store <-
      build_association_ridge_store_fixture()

    vec_targets_read <-
      base::character()

    res <-
      load_association_ridge_refits(
        store_path = "store",
        read_target_fn = function(name, store) {
          vec_targets_read <<-
            base::c(vec_targets_read, name)
          purrr::chuck(list_store, "list_targets", name)
        },
        meta_fn = function(fields, complete_only, store) {
          purrr::chuck(list_store, "data_meta")
        }
      )

    testthat::expect_type(res, "list")
    testthat::expect_named(
      res,
      base::c("data_refits", "data_rescore_comparison")
    )
    testthat::expect_equal(
      purrr::chuck(res, "data_rescore_comparison"),
      purrr::chuck(
        list_store,
        "list_targets",
        "data_penalised_ridge_rescore_comparison"
      )
    )

    data_refits <-
      purrr::chuck(res, "data_refits")

    testthat::expect_equal(
      dplyr::pull(data_refits, "replicate_id"),
      base::c(
        "unit_a__ridge__production_seed",
        "unit_b__ridge__production_seed",
        "unit_a__no_penalty__production_seed",
        "unit_b__no_penalty__production_seed"
      )
    )
    testthat::expect_equal(
      dplyr::pull(data_refits, "refit_target_name"),
      stringr::str_c(
        "data_penalised_ridge_fit_",
        base::c("a", "c", "d", "e")
      )
    )
    testthat::expect_equal(
      dplyr::pull(data_refits, "refit_target_hash"),
      base::c("hash_1", "hash_3", "hash_4", "hash_5")
    )
    testthat::expect_s3_class(
      dplyr::pull(data_refits, "refit_built_at"),
      "POSIXct"
    )
    testthat::expect_equal(
      dplyr::pull(data_refits, "list_variance_partition")[[2L]],
      base::list(results = 3L)
    )

    # Seed replicates and controls are not read.
    testthat::expect_false(
      base::any(
        base::c(
          "data_penalised_ridge_fit_b",
          "data_penalised_ridge_fit_f"
        ) %in%
          vec_targets_read
      )
    )
  }
)

testthat::test_that(
  "load_association_ridge_refits() loads the requested variants only",
  {
    list_store <-
      build_association_ridge_store_fixture()

    res <-
      load_association_ridge_refits(
        store_path = "store",
        vec_regularization_variants = "ridge",
        read_target_fn = function(name, store) {
          purrr::chuck(list_store, "list_targets", name)
        },
        meta_fn = function(fields, complete_only, store) {
          purrr::chuck(list_store, "data_meta")
        }
      )

    testthat::expect_equal(
      purrr::chuck(res, "data_refits") |>
        dplyr::pull("regularization_variant"),
      base::c("ridge", "ridge")
    )
  }
)

testthat::test_that(
  "load_association_ridge_refits() stops on an inconsistent store",
  {
    list_store <-
      build_association_ridge_store_fixture()

    data_meta <-
      purrr::chuck(list_store, "data_meta")

    vec_branch_names <-
      dplyr::pull(data_meta, "children")[[1L]]

    # Fewer branches than design rows.
    testthat::expect_error(
      load_association_ridge_refits(
        store_path = "store",
        read_target_fn = function(name, store) {
          purrr::chuck(list_store, "list_targets", name)
        },
        meta_fn = function(fields, complete_only, store) {
          dplyr::mutate(
            data_meta,
            children = base::c(
              base::list(utils::head(vec_branch_names, 5L)),
              base::rep(base::list(NA_character_), 6L)
            )
          )
        }
      ),
      regexp = "5 branches"
    )

    # Branches in another order than the design rows.
    testthat::expect_error(
      load_association_ridge_refits(
        store_path = "store",
        read_target_fn = function(name, store) {
          purrr::chuck(list_store, "list_targets", name)
        },
        meta_fn = function(fields, complete_only, store) {
          dplyr::mutate(
            data_meta,
            children = base::c(
              base::list(base::rev(vec_branch_names)),
              base::rep(base::list(NA_character_), 6L)
            )
          )
        }
      ),
      regexp = "design row"
    )

    # A failed branch.
    testthat::expect_error(
      load_association_ridge_refits(
        store_path = "store",
        read_target_fn = function(name, store) {
          purrr::chuck(list_store, "list_targets", name)
        },
        meta_fn = function(fields, complete_only, store) {
          dplyr::mutate(
            data_meta,
            error = dplyr::if_else(
              condition = .data[["name"]] == "data_penalised_ridge_fit_c",
              true = "out of memory",
              false = NA_character_
            )
          )
        }
      ),
      regexp = "data_penalised_ridge_fit_c"
    )
  }
)

testthat::test_that(
  "load_association_ridge_refits() validates its inputs",
  {
    list_store <-
      build_association_ridge_store_fixture()

    testthat::expect_error(
      load_association_ridge_refits(store_path = 1),
      regexp = "store_path"
    )

    testthat::expect_error(
      load_association_ridge_refits(
        store_path = "store",
        vec_regularization_variants = base::character()
      ),
      regexp = "vec_regularization_variants"
    )

    testthat::expect_error(
      load_association_ridge_refits(
        store_path = "store",
        read_target_fn = "read"
      ),
      regexp = "read_target_fn"
    )

    testthat::expect_error(
      load_association_ridge_refits(
        store_path = "store",
        meta_fn = "meta"
      ),
      regexp = "meta_fn"
    )

    testthat::expect_error(
      load_association_ridge_refits(
        store_path = "store",
        vec_regularization_variants = base::c("ridge", "lasso"),
        read_target_fn = function(name, store) {
          purrr::chuck(list_store, "list_targets", name)
        },
        meta_fn = function(fields, complete_only, store) {
          purrr::chuck(list_store, "data_meta")
        }
      ),
      regexp = "lasso"
    )
  }
)
