# Targets and metadata of a small store of ridge refits: a design of two
#   models with a ridge and an unpenalised production-seed refit, one seed
#   replicate and one pass-through control, one branch per design row, and
#   the cross-validation comparison
build_association_ridge_store_fixture <- function() {
  data_design <-
    tibble::tibble(
      source_model_id = base::c(
        "unit_a", "unit_a", "unit_b", "unit_a", "unit_b", "unit_b"
      ),
      regularization_variant = base::c(
        "ridge", "ridge", "ridge", "no_penalty", "no_penalty", "production"
      ),
      replicate_type = base::c(
        "production_seed",
        "seed",
        base::rep("production_seed", 4L)
      )
    ) |>
    dplyr::mutate(
      replicate_id = stringr::str_c(
        .data[["source_model_id"]],
        "__",
        .data[["regularization_variant"]],
        "__",
        .data[["replicate_type"]]
      )
    )

  vec_branch_names <-
    stringr::str_c(
      "data_penalised_ridge_fit_",
      base::c("a", "b", "c", "d", "e", "f")
    )

  list_branches <-
    base::seq_len(6L) |>
    purrr::map(
      .f = ~ data_design |>
        dplyr::slice(.x) |>
        dplyr::mutate(
          flag_converged = TRUE,
          list_variance_partition = base::list(base::list(results = .x))
        )
    ) |>
    rlang::set_names(vec_branch_names)

  data_meta <-
    tibble::tibble(
      name = base::c("data_penalised_ridge_fit", vec_branch_names),
      error = NA_character_,
      data = base::c("hash_pattern", stringr::str_c("hash_", 1:6)),
      time = base::as.POSIXct("2026-12-24 08:00:00", tz = "UTC"),
      children = base::c(
        base::list(vec_branch_names),
        base::rep(base::list(NA_character_), 6L)
      )
    )

  res <-
    base::list(
      list_targets = base::c(
        base::list(
          data_penalised_ridge_design = data_design,
          data_penalised_ridge_rescore_comparison = tibble::tibble(
            source_model_id = base::c("unit_a", "unit_b"),
            n_repeats_paired = 3L
          )
        ),
        list_branches
      ),
      data_meta = data_meta
    )

  return(res)
}
