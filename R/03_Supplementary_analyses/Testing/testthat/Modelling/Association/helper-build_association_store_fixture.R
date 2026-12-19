# Targets and metadata of a small spatial store: a fitted genus model on
#   three sites and four samples, a family model that is NULL by design, a
#   functional-type model that errors, one errored target related to the
#   genus model and one obsolete error record of a retired target
build_association_store_fixture <- function() {
  mod_genus <-
    base::structure(
      base::list(
        sigma = base::matrix(
          data = base::c(1, 0, 0.5, 0, 1, -0.5),
          nrow = 3L
        ),
        species = base::c("Alnus", "Betula", "Corylus"),
        seed = 900723L
      ),
      class = base::c("sjSDM", "linear", "spatial")
    )

  mat_community <-
    base::matrix(
      data = base::c(
        1L, 0L, 1L, 1L,
        0L, 1L, 1L, 0L,
        1L, 1L, 0L, 1L
      ),
      nrow = 4L,
      dimnames = base::list(
        base::c(
          "site_a__500",
          "site_a__1000",
          "site_b__500",
          "site_c__500"
        ),
        base::c("Alnus", "Betula", "Corylus")
      )
    )

  data_regularization_genus <-
    tibble::tibble(
      candidate_id = "candidate_008",
      alpha_cov = 0.5,
      alpha_coef = 0.5,
      alpha_spatial = 0.5,
      lambda_cov = 0.1,
      lambda_coef = 0.1,
      lambda_spatial = 0.1,
      regularization_source = "unit_cv",
      source_tier = NA_character_,
      selection_status = "selected"
    )

  list_targets <-
    base::list(
      mod_jsdm_selected_genus = mod_genus,
      data_model_input_genus = base::list(
        data_community_to_fit = mat_community
      ),
      data_sample_ids_genus = tibble::tibble(
        dataset_name = base::c("site_a", "site_a", "site_b", "site_c"),
        age = base::c(500, 1000, 500, 500)
      ),
      data_coords = base::data.frame(
        coord_long = base::c(14.1, 14.5, 15.2, 16.0),
        coord_lat = base::c(49.1, 49.5, 50.2, 51.0),
        row.names = base::c("site_a", "site_b", "site_c", "site_d")
      ),
      data_sjsdm_regularization_selection_for_fit_genus =
        data_regularization_genus,
      mod_jsdm_selected_family = NULL,
      data_sjsdm_regularization_selection_for_fit_family =
        dplyr::mutate(
          data_regularization_genus,
          candidate_id = NA_character_,
          selection_status = "full_model_infeasible"
        )
    )

  data_meta <-
    tibble::tibble(
      name = base::c(
        "mod_jsdm_selected_genus",
        "data_model_input_genus",
        "data_sample_ids_genus",
        "data_coords",
        "data_sjsdm_regularization_selection_for_fit_genus",
        "list_jsdm_evaluation_fitted_genus",
        "mod_jsdm_selected_family",
        "data_sjsdm_regularization_selection_for_fit_family",
        "mod_jsdm_selected_functional_type",
        "data_community_taxa_classification_"
      ),
      error = base::c(
        NA_character_,
        NA_character_,
        NA_character_,
        NA_character_,
        NA_character_,
        "evaluation failed",
        NA_character_,
        NA_character_,
        "data_to_fit must be a list",
        "retired target failed"
      ),
      data = base::c(
        "hash_genus_model",
        "hash_input",
        "hash_ids",
        "hash_coords",
        "hash_reg",
        NA_character_,
        "hash_family_model",
        "hash_reg_family",
        NA_character_,
        NA_character_
      ),
      time = base::as.POSIXct(
        base::rep("2026-12-12 05:58:57", 10L),
        tz = "UTC"
      )
    )

  res <-
    base::list(
      list_targets = list_targets,
      data_meta = data_meta
    )

  return(res)
}
