testthat::test_that(
  "fit_association_site_group_model() fits the kept sites only",
  {
    list_store <-
      build_association_replicate_store_fixture()

    data_design_row <-
      tibble::tibble(
        replicate_id = "europe_6000__sites_1__group_1__without_region_2",
        source_model_id = "europe_6000",
        replicate_type = "site_group_region_left_out",
        continent_id = "europe",
        split_type = "sites",
        division = 1L,
        site_group = 1L,
        region_left_out = 2L,
        seed = 900723L,
        subset_fraction = NA_real_,
        subset_seed = NA_integer_,
        store_path = "Data/targets/temporal",
        target_suffix = "timeslice_6000",
        config_target_name = "config_model_fitting",
        selection_target_name =
          "data_sjsdm_regularization_selection_for_fit_timeslice_6000"
      )

    # Group 1 holds sites a, c and d; region 2 holds site c.
    data_site_groups <-
      tibble::tibble(
        continent_id = "europe",
        split_type = "sites",
        division = 1L,
        dataset_name = stringr::str_c("site_", base::c("a", "b", "c", "d")),
        site_group = base::c(1L, 2L, 1L, 1L),
        site_region = base::c(1L, 1L, 2L, 3L)
      )

    list_fit_arguments <- NULL

    res <-
      fit_association_site_group_model(
        data_design_row = data_design_row,
        data_site_groups = data_site_groups,
        device = "cpu",
        read_target_fn = function(name, store) {
          purrr::chuck(list_store, name)
        },
        fit_fn = function(...) {
          list_fit_arguments <<- base::list(...)
          list_store[["mod_jsdm_selected_timeslice_6000"]]
        }
      )

    # Three samples per site: 1-3 of site a and 10-12 of site d.
    vec_rows_expected <-
      base::c(1:3, 10:12)

    data_expected <-
      prepare_association_site_group_input(
        data_model_input = list_store[["data_model_input_timeslice_6000"]],
        vec_sample_index = vec_rows_expected
      )

    testthat::expect_identical(
      list_fit_arguments[["data_to_fit"]],
      data_expected
    )
    testthat::expect_equal(list_fit_arguments[["seed"]], 900723L)
    testthat::expect_equal(list_fit_arguments[["lambda_cov"]], 0)

    testthat::expect_identical(base::nrow(res), 1L)
    testthat::expect_identical(dplyr::pull(res, "n_sites"), 2L)
    testthat::expect_identical(dplyr::pull(res, "n_samples"), 6L)
    testthat::expect_identical(
      dplyr::pull(res, "model_source"),
      "association_site_groups"
    )

    mat_expected <-
      data_expected[["data_community_to_fit"]]

    testthat::expect_equal(
      dplyr::pull(res, "vec_n_minority")[[1L]],
      base::pmin(
        base::colSums(mat_expected),
        6 - base::colSums(mat_expected)
      )
    )
  }
)

testthat::test_that(
  "fit_association_site_group_model() keeps all regions when none is out",
  {
    list_store <-
      build_association_replicate_store_fixture()

    res <-
      fit_association_site_group_model(
        data_design_row = tibble::tibble(
          replicate_id = "europe_6000__sites_1__group_1",
          source_model_id = "europe_6000",
          replicate_type = "site_group",
          continent_id = "europe",
          split_type = "sites",
          division = 1L,
          site_group = 1L,
          region_left_out = NA_integer_,
          seed = 900723L,
          subset_fraction = NA_real_,
          subset_seed = NA_integer_,
          store_path = "Data/targets/temporal",
          target_suffix = "timeslice_6000",
          config_target_name = "config_model_fitting",
          selection_target_name =
            "data_sjsdm_regularization_selection_for_fit_timeslice_6000"
        ),
        data_site_groups = tibble::tibble(
          continent_id = "europe",
          split_type = "sites",
          division = 1L,
          dataset_name = stringr::str_c(
            "site_",
            base::c("a", "b", "c", "d")
          ),
          site_group = base::c(1L, 2L, 1L, 1L),
          site_region = base::c(1L, 1L, 2L, 3L)
        ),
        device = "cpu",
        read_target_fn = function(name, store) purrr::chuck(list_store, name),
        fit_fn = function(...) {
          list_store[["mod_jsdm_selected_timeslice_6000"]]
        }
      )

    testthat::expect_identical(dplyr::pull(res, "n_sites"), 3L)
  }
)

testthat::test_that(
  "fit_association_site_group_model() stops on sites without a group",
  {
    list_store <-
      build_association_replicate_store_fixture()

    data_design_row <-
      tibble::tibble(
        replicate_id = "europe_6000__sites_1__group_1",
        continent_id = "europe",
        split_type = "sites",
        division = 1L,
        site_group = 1L,
        region_left_out = NA_integer_,
        store_path = "Data/targets/temporal",
        target_suffix = "timeslice_6000"
      )

    testthat::expect_error(
      fit_association_site_group_model(
        data_design_row = data_design_row,
        data_site_groups = tibble::tibble(
          continent_id = "europe",
          split_type = "sites",
          division = 1L,
          dataset_name = "site_a",
          site_group = 1L,
          site_region = 1L
        ),
        read_target_fn = function(name, store) purrr::chuck(list_store, name)
      ),
      "no group"
    )
    testthat::expect_error(
      fit_association_site_group_model(
        data_design_row = dplyr::select(data_design_row, -"division"),
        data_site_groups = tibble::tibble()
      ),
      "division"
    )
  }
)
