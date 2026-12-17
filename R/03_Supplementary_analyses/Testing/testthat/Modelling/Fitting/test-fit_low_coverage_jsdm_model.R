testthat::test_that(
  "fit_low_coverage_jsdm_model() returns NULL without a selected fit",
  {
    list_config_fitting <-
      base::list(
        use_spatial = TRUE,
        error_family = "binomial",
        n_cores = 2L,
        n_sampling = 100L,
        n_iter = 50L,
        n_step_size = 10L,
        n_early_stopping = 5L,
        cross_validation = base::list(
          fit_seed = 4321L,
          fit_device = "cpu"
        )
      )

    res_null <-
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = NULL,
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting,
        config_sjsdm_cv_fitting = base::list(n_iter = 50L),
        fit_model_function = function(...) {
          base::stop("The fitter must not be called.")
        }
      )

    res_main_route <-
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = tibble::tibble(
          selection_status = "main_route",
          alpha_cov = NA_real_,
          alpha_coef = NA_real_,
          alpha_spatial = NA_real_,
          lambda_cov = NA_real_,
          lambda_coef = NA_real_,
          lambda_spatial = NA_real_
        ),
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting,
        config_sjsdm_cv_fitting = base::list(n_iter = 50L),
        fit_model_function = function(...) {
          base::stop("The fitter must not be called.")
        }
      )

    testthat::expect_null(res_null)
    testthat::expect_null(res_main_route)
  }
)

testthat::test_that(
  "fit_low_coverage_jsdm_model() passes the selection and settings",
  {
    list_config_fitting <-
      base::list(
        use_spatial = TRUE,
        error_family = "binomial",
        n_cores = 2L,
        n_sampling = 100L,
        n_iter = 50L,
        n_step_size = 10L,
        n_early_stopping = 5L,
        cross_validation = base::list(
          fit_seed = 4321L,
          fit_device = "cpu"
        )
      )

    data_selection <-
      tibble::tibble(
        selection_status = "selected",
        alpha_cov = 0.1,
        alpha_coef = 0.2,
        alpha_spatial = 0.3,
        lambda_cov = 0.01,
        lambda_coef = 0.02,
        lambda_spatial = 0.03
      )

    res <-
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(id = "slice_input"),
        data_regularization_selection = data_selection,
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting,
        config_sjsdm_cv_fitting = base::list(n_iter = 50L),
        fit_model_function = function(...) {
          base::list(...)
        }
      )

    testthat::expect_equal(res[["data_to_fit"]][["id"]], "slice_input")
    testthat::expect_equal(res[["sel_abiotic_formula"]], ~ 0 + x)
    testthat::expect_equal(res[["abiotic_method"]], "linear")
    testthat::expect_equal(res[["spatial_method"]], "linear")
    testthat::expect_equal(res[["sel_spatial_formula"]], ~ 0 + .)
    testthat::expect_equal(res[["error_family"]], "binomial")
    testthat::expect_equal(res[["device"]], "cpu")
    testthat::expect_equal(res[["parallel"]], 2L)
    testthat::expect_equal(res[["sampling"]], 100L)
    testthat::expect_equal(res[["iter"]], 50L)
    testthat::expect_equal(res[["step_size"]], 10L)
    testthat::expect_equal(res[["n_early_stopping"]], 5L)
    testthat::expect_equal(res[["seed"]], 4321L)
    testthat::expect_true(res[["verbose"]])
    testthat::expect_false(res[["compute_se"]])
    testthat::expect_equal(res[["alpha_cov"]], 0.1)
    testthat::expect_equal(res[["alpha_coef"]], 0.2)
    testthat::expect_equal(res[["alpha_spatial"]], 0.3)
    testthat::expect_equal(res[["lambda_cov"]], 0.01)
    testthat::expect_equal(res[["lambda_coef"]], 0.02)
    testthat::expect_equal(res[["lambda_spatial"]], 0.03)
  }
)

testthat::test_that(
  "fit_low_coverage_jsdm_model() drops the spatial term and passes verbose",
  {
    list_config_fitting <-
      base::list(
        use_spatial = FALSE,
        error_family = "binomial",
        n_cores = 2L,
        n_sampling = 100L,
        n_iter = 50L,
        n_step_size = 10L,
        n_early_stopping = 5L,
        cross_validation = base::list(
          fit_seed = 4321L,
          fit_device = "cpu"
        )
      )

    res <-
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = tibble::tibble(
          selection_status = "selected",
          alpha_cov = 0.1,
          alpha_coef = 0.2,
          alpha_spatial = 0.3,
          lambda_cov = 0.01,
          lambda_coef = 0.02,
          lambda_spatial = 0.03
        ),
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting,
        config_sjsdm_cv_fitting = base::list(n_iter = 50L),
        fit_model_function = function(...) {
          base::list(...)
        },
        verbose = FALSE
      )

    testthat::expect_equal(res[["spatial_method"]], "none")
    testthat::expect_false(res[["verbose"]])
  }
)

testthat::test_that(
  "fit_low_coverage_jsdm_model() validates arguments",
  {
    list_config_fitting <-
      base::list(
        use_spatial = TRUE,
        error_family = "binomial",
        n_cores = 2L,
        n_sampling = 100L,
        n_iter = 50L,
        n_step_size = 10L,
        n_early_stopping = 5L,
        cross_validation = base::list(
          fit_seed = 4321L,
          fit_device = "cpu"
        )
      )

    data_selection <-
      tibble::tibble(
        selection_status = base::c("selected", "selected"),
        alpha_cov = 0.1,
        alpha_coef = 0.2,
        alpha_spatial = 0.3,
        lambda_cov = 0.01,
        lambda_coef = 0.02,
        lambda_spatial = 0.03
      )

    testthat::expect_error(
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = data_selection,
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting,
        config_sjsdm_cv_fitting = base::list(n_iter = 50L),
        fit_model_function = function(...) {
          base::list(...)
        }
      ),
      regexp = "data_regularization_selection"
    )

    testthat::expect_error(
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = NULL,
        formula_environment = ~ 0 + x,
        config_model_fitting = "not a list",
        config_sjsdm_cv_fitting = base::list(n_iter = 50L)
      ),
      regexp = "config_model_fitting"
    )

    testthat::expect_error(
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = NULL,
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting,
        config_sjsdm_cv_fitting = NULL
      ),
      regexp = "config_sjsdm_cv_fitting"
    )

    testthat::expect_error(
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = NULL,
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting,
        config_sjsdm_cv_fitting = base::list(n_iter = 50L),
        fit_model_function = "fit_jsdm_model"
      ),
      regexp = "fit_model_function"
    )

    testthat::expect_error(
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = NULL,
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting[
          base::setdiff(base::names(list_config_fitting), "cross_validation")
        ],
        config_sjsdm_cv_fitting = base::list(n_iter = 50L)
      ),
      regexp = "fit_seed"
    )

    testthat::expect_error(
      fit_low_coverage_jsdm_model(
        data_to_fit = base::list(),
        data_regularization_selection = NULL,
        formula_environment = ~ 0 + x,
        config_model_fitting = list_config_fitting,
        config_sjsdm_cv_fitting = base::list(n_iter = 50L),
        verbose = "yes"
      ),
      regexp = "verbose"
    )
  }
)
