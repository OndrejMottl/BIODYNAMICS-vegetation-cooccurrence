# Association records, production-seed refits and cross-validation
#   comparison of eight models, one per rule of the penalty form:
#   unit_a has no covariance penalty; unit_b and unit_c have three CV
#   repeats and ridge is supported (b) or not (c); unit_d and unit_e have
#   one repeat and ridge is no worse (d) or worse (e); unit_f has a pooled
#   penalty; unit_g has no ridge refit; unit_h is not fitted. Every
#   penalised model with a refit also has one without a penalty.
build_association_ridge_substitution_fixture <- function() {
  vec_taxa <-
    base::c("taxon_1", "taxon_2")

  mat_production <-
    base::matrix(
      data = base::c(1, 0.001, 0.001, 1),
      nrow = 2L,
      dimnames = base::list(vec_taxa, vec_taxa)
    )

  mat_ridge <-
    base::matrix(
      data = base::c(1, 0.2, 0.2, 1),
      nrow = 2L,
      dimnames = base::list(vec_taxa, vec_taxa)
    )

  mat_no_penalty <-
    base::matrix(
      data = base::c(1, 0.6, 0.6, 1),
      nrow = 2L,
      dimnames = base::list(vec_taxa, vec_taxa)
    )

  vec_units <-
    stringr::str_c("unit_", base::c("a", "b", "c", "d", "e", "f", "g"))

  data_records_fitted <-
    tibble::tibble(
      record_id = vec_units,
      store_path = stringr::str_c("Data/targets/", vec_units),
      record_status = "fitted",
      model_target_name = "mod_jsdm_selected_genus",
      vec_taxon_names = base::rep(base::list(vec_taxa), 7L),
      mat_residual_correlation = base::rep(
        base::list(mat_production),
        7L
      ),
      n_sites = 12L,
      n_samples = 20L,
      n_taxa = 2L,
      model_seed = 900723,
      candidate_id = base::c("candidate_004", base::rep("candidate_008", 6L)),
      lambda_cov = base::c(0, base::rep(0.1, 6L)),
      alpha_cov = 0.5,
      lambda_coef = 0.1,
      lambda_spatial = 0.1,
      regularization_source = base::c(
        base::rep("unit_cv", 5L),
        "tier_pooled",
        "tier_pooled"
      ),
      model_target_hash = stringr::str_c("hash_", vec_units),
      model_built_at = base::as.POSIXct("2026-12-10 12:00:00", tz = "UTC")
    )

  data_records_unfitted <-
    tibble::tibble(
      record_id = "unit_h",
      store_path = "Data/targets/unit_h",
      record_status = "model_null",
      model_target_name = "mod_jsdm_selected_genus",
      vec_taxon_names = base::list(NULL),
      mat_residual_correlation = base::list(NULL),
      n_sites = NA_integer_,
      n_samples = NA_integer_,
      n_taxa = NA_integer_,
      model_seed = NA_real_,
      candidate_id = NA_character_,
      lambda_cov = NA_real_,
      alpha_cov = NA_real_,
      lambda_coef = NA_real_,
      lambda_spatial = NA_real_,
      regularization_source = NA_character_,
      model_target_hash = "hash_unit_h",
      model_built_at = base::as.POSIXct("2026-12-10 12:00:00", tz = "UTC")
    )

  # Partition with an association share that tells the variants apart.
  list_partition_by_variant <-
    base::list(ridge = 0.4, no_penalty = 0.8) |>
    purrr::map(
      .f = ~ base::structure(
        base::list(
          results = base::data.frame(
            models = base::c(
              "F_A", "F_B", "F_S", "F_AB", "F_AS", "F_BS", "F_ABS"
            ),
            r2 = base::c(0.2, .x, 0.4, 0, 0, 0, 0)
          ) |>
            rlang::set_names(base::c("models", "R2 Nagelkerke"))
        ),
        class = "sjSDManova"
      )
    )

  data_ridge_refits <-
    tidyr::expand_grid(
      regularization_variant = base::c("ridge", "no_penalty"),
      source_model_id = stringr::str_c(
        "unit_",
        base::c("b", "c", "d", "e", "f")
      )
    ) |>
    dplyr::mutate(
      replicate_type = "production_seed",
      seed = 900723L,
      flag_converged = TRUE,
      vec_taxon_names = base::list(vec_taxa),
      mat_residual_correlation = dplyr::if_else(
        condition = .data[["regularization_variant"]] == "ridge",
        true = base::list(mat_ridge),
        false = base::list(mat_no_penalty)
      ),
      n_sites = 12L,
      n_samples = 20L,
      n_taxa = 2L,
      candidate_id = stringr::str_c(
        "recovery_",
        .data[["regularization_variant"]]
      ),
      lambda_cov = dplyr::if_else(
        condition = .data[["regularization_variant"]] == "ridge",
        true = 0.1,
        false = 0
      ),
      alpha_cov = dplyr::if_else(
        condition = .data[["regularization_variant"]] == "ridge",
        true = 1,
        false = 0.5
      ),
      lambda_coef = 0.1,
      lambda_spatial = 0.1,
      list_variance_partition = base::unname(
        list_partition_by_variant[.data[["regularization_variant"]]]
      ),
      refit_target_name = stringr::str_c(
        "refit_",
        .data[["source_model_id"]],
        "_",
        .data[["regularization_variant"]]
      ),
      refit_target_hash = stringr::str_c(
        "hash_",
        .data[["refit_target_name"]]
      ),
      refit_built_at = base::as.POSIXct("2026-12-24 08:00:00", tz = "UTC")
    )

  data_rescore_comparison <-
    tibble::tibble(
      source_model_id = stringr::str_c(
        "unit_",
        base::c("b", "c", "d", "e")
      ),
      n_repeats_paired = base::c(3L, 3L, 1L, 1L),
      difference_ridge = base::c(0.001, 0.02, 0, 0.003),
      flag_ridge_supported = base::c(TRUE, FALSE, NA, NA)
    )

  res <-
    base::list(
      data_records = dplyr::bind_rows(
        data_records_fitted,
        data_records_unfitted
      ),
      data_ridge_refits = data_ridge_refits,
      data_rescore_comparison = data_rescore_comparison
    )

  return(res)
}
