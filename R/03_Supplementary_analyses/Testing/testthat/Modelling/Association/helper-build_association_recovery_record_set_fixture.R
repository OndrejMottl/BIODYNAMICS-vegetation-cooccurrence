# Production records of six slices (one unpenalised, five penalised),
#   the recovery records of their refits and the ceiling summary. Under
#   the ridge variant only slice_b qualifies: slice_c has a low ceiling on
#   union_zero (but a sound one on shared), slice_d too few converged
#   seeds, slice_e a production-seed refit that did not converge, and
#   slice_f was not refitted. Under no_penalty slice_b and slice_c qualify.
build_association_recovery_record_set_fixture <- function() {
  vec_taxa <-
    base::c("taxon_1", "taxon_2", "taxon_3")

  mat_identity <-
    base::matrix(
      data = base::c(1, 0, 0, 0, 1, 0, 0, 0, 1),
      nrow = 3L,
      dimnames = base::list(vec_taxa, vec_taxa)
    )

  mat_structured <-
    base::matrix(
      data = base::c(1, 0.4, -0.3, 0.4, 1, 0.2, -0.3, 0.2, 1),
      nrow = 3L,
      dimnames = base::list(vec_taxa, vec_taxa)
    )

  vec_slices <-
    stringr::str_c("slice_", base::c("a", "b", "c", "d", "e", "f"))

  data_production_records <-
    tibble::tibble(
      record_id = vec_slices,
      continent_id = "europe",
      age = base::c(1000, 13000, 13500, 14000, 14500, 15000),
      lambda_cov = base::c(0, 0.1, 0.1, 0.1, 0.1, 0.1),
      alpha_cov = 0.5,
      candidate_id = base::c(
        "candidate_004",
        base::rep("candidate_008", 5L)
      ),
      regularization_source = "unit_cv",
      n_taxa = 3L,
      vec_taxon_names = base::rep(base::list(vec_taxa), 6L),
      mat_residual_correlation = base::c(
        base::list(mat_structured),
        base::rep(base::list(mat_identity), 5L)
      )
    )

  data_recovery_records <-
    tidyr::expand_grid(
      source_model_id = stringr::str_c(
        "slice_",
        base::c("b", "c", "d", "e")
      ),
      regularization_variant = base::c("no_penalty", "ridge"),
      replicate_type = base::c("production_seed", "seed")
    ) |>
    dplyr::mutate(
      record_id = stringr::str_c(
        .data[["source_model_id"]],
        "__",
        .data[["regularization_variant"]],
        "__",
        .data[["replicate_type"]]
      ),
      flag_converged = !(
        .data[["source_model_id"]] == "slice_e" &
          .data[["replicate_type"]] == "production_seed"
      ),
      vec_taxon_names = base::list(vec_taxa),
      mat_residual_correlation = base::list(mat_structured),
      n_taxa = 3L,
      candidate_id = stringr::str_c(
        "recovery_",
        .data[["regularization_variant"]]
      ),
      alpha_cov = dplyr::if_else(
        condition = .data[["regularization_variant"]] == "ridge",
        true = 1,
        false = 0.5
      ),
      lambda_cov = dplyr::if_else(
        condition = .data[["regularization_variant"]] == "ridge",
        true = 0.1,
        false = 0
      ),
      regularization_source = "recovery_override"
    )

  data_ceiling_summary <-
    tidyr::expand_grid(
      source_model_id = stringr::str_c(
        "slice_",
        base::c("b", "c", "d", "e")
      ),
      regularization_variant = base::c("no_penalty", "ridge"),
      method = base::c("union_zero", "shared")
    ) |>
    dplyr::mutate(
      ceiling_median = dplyr::case_when(
        .data[["source_model_id"]] == "slice_c" &
          .data[["regularization_variant"]] == "ridge" &
          .data[["method"]] == "union_zero" ~ 0.5,
        .data[["source_model_id"]] == "slice_d" &
          .data[["regularization_variant"]] == "no_penalty" ~ 0.4,
        .data[["source_model_id"]] == "slice_e" &
          .data[["regularization_variant"]] == "no_penalty" ~ 0.4,
        .default = 0.95
      ),
      n_seed_replicates = dplyr::if_else(
        condition = .data[["source_model_id"]] == "slice_d",
        true = 6L,
        false = 10L
      )
    )

  res <-
    base::list(
      data_production_records = data_production_records,
      data_recovery_records = data_recovery_records,
      data_ceiling_summary = data_ceiling_summary
    )

  return(res)
}
