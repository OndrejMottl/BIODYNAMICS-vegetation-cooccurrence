# Targets of one small production model, named as a store would hold them
#   for the target suffix "timeslice_6000": the model input of 12 samples
#   from 4 sites and 12 taxa, the environment formula, the fitting
#   configuration, the selected regularisation, the sample identifiers and
#   the selected model (an sjSDM stub with a converged loss history)
build_association_replicate_store_fixture <- function(
  selection_status = "selected"
) {
  vec_taxon_names <-
    stringr::str_c("taxon_", base::sprintf("%02d", base::seq_len(12L)))

  vec_sample_names <-
    stringr::str_c(
      "site_",
      base::rep(base::c("a", "b", "c", "d"), each = 3L),
      "__",
      base::seq_len(12L)
    )

  mat_community <-
    withr::with_seed(
      seed = 900723L,
      code = base::matrix(
        data = stats::rbinom(n = 12L * 12L, size = 1L, prob = 0.5),
        nrow = 12L,
        dimnames = base::list(vec_sample_names, vec_taxon_names)
      )
    )

  data_model_input <-
    base::list(
      data_community_to_fit = mat_community,
      data_abiotic_to_fit = base::data.frame(
        bio1 = base::seq(-1, 1, length.out = 12L)
      ),
      scale_attributes = base::list(),
      data_spatial_to_fit = base::data.frame(
        mev_1 = base::seq(1, -1, length.out = 12L)
      ),
      spatial_scale_attributes = base::list()
    )

  config_model_fitting <-
    base::list(
      n_cores = 2L,
      n_iter = 50L,
      n_sampling = 10L,
      n_step_size = NULL,
      n_early_stopping = NULL,
      error_family = "binomial",
      use_spatial = TRUE
    )

  data_selection <-
    tibble::tibble(
      candidate_id = "candidate_004",
      alpha_cov = 0.5,
      alpha_coef = 0.5,
      alpha_spatial = 0.5,
      lambda_cov = 0,
      lambda_coef = 0.1,
      lambda_spatial = 0.1,
      regularization_source = "unit_cv",
      selection_status = selection_status
    )

  data_sample_ids <-
    tibble::tibble(
      dataset_name = base::rep(
        stringr::str_c("site_", base::c("a", "b", "c", "d")),
        each = 3L
      ),
      age = 6000
    )

  mod_selected <-
    base::structure(
      base::list(
        sigma = withr::with_seed(
          seed = 900724L,
          code = base::matrix(data = stats::rnorm(n = 36L), nrow = 12L)
        ),
        species = vec_taxon_names,
        history = base::c(base::seq(100, 51, by = -1), base::rep(50, 50L)),
        seed = 900723L
      ),
      class = base::c("sjSDM", "linear", "spatial")
    )

  res <-
    base::list(
      data_model_input_timeslice_6000 = data_model_input,
      formula_jsdm_environment_timeslice_6000 = stats::as.formula(~bio1),
      config_model_fitting = config_model_fitting,
      data_sjsdm_regularization_selection_for_fit_timeslice_6000 =
        data_selection,
      data_sample_ids_timeslice_6000 = data_sample_ids,
      mod_jsdm_selected_timeslice_6000 = mod_selected
    )

  return(res)
}
