testthat::test_that(
  "load_association_slice_inputs() reads the model inputs",
  {
    list_store <-
      build_association_replicate_store_fixture()

    list_store[["data_model_input_timeslice_6000"]][[
      "data_abiotic_to_fit"
    ]] <-
      base::data.frame(age = 0, bio1 = 1:12, bio2 = 12:1)

    vec_stores_read <- NULL

    res <-
      load_association_slice_inputs(
        data_models = tibble::tibble(
          continent_id = "europe",
          age = 6000,
          store_path = "Data/targets/europe",
          target_suffix = "timeslice_6000"
        ),
        read_target_fn = function(name, store) {
          vec_stores_read <<- base::c(vec_stores_read, store)
          purrr::chuck(list_store, name)
        }
      )

    testthat::expect_named(
      res,
      base::c(
        "continent_id",
        "age",
        "mat_community",
        "mat_abiotic",
        "vec_sites"
      )
    )
    testthat::expect_identical(
      base::unique(vec_stores_read),
      "Data/targets/europe"
    )
    testthat::expect_identical(
      base::colnames(dplyr::pull(res, "mat_abiotic")[[1L]]),
      base::c("bio1", "bio2")
    )
    testthat::expect_identical(
      dplyr::pull(res, "vec_sites")[[1L]],
      dplyr::pull(
        list_store[["data_sample_ids_timeslice_6000"]],
        "dataset_name"
      )
    )
  }
)

testthat::test_that(
  "load_association_slice_inputs() validates its inputs",
  {
    testthat::expect_error(
      load_association_slice_inputs(data_models = tibble::tibble(age = 1)),
      "continent_id"
    )
  }
)
