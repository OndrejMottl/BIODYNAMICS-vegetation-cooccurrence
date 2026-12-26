#' @title Build the Design of the Ridge Refits of Penalised Models
#' @description
#' Selects every fitted fossil-pollen model whose residual covariance was
#' penalised, at every configured taxonomic resolution, and turns it into
#' one row per refit: per variant one refit with the production seed and,
#' for variants with seed replicates and models with enough taxa, one per
#' replicate seed. Pass-through controls add one refit with the production
#' regularisation and the production seed.
#' @param data_source_records
#' A data frame of association records, one row per production model, as
#' [build_association_recovery_design()] requires it, with `n_taxa` and
#' `selection_status`.
#' @param list_config
#' A list with the elements:
#' * `stages`: character vector, the stages to include, from `"temporal"`,
#'   `"regional"` and `"local"`;
#' * `min_n_taxa`: number, the smallest number of taxa of a selected model;
#' * `min_n_taxa_seed_replicates`: number, the smallest number of taxa of a
#'   model that gets seed replicates;
#' * `record_ids`: optional character vector; when given, only these
#'   records are selected;
#' * `variants`: a named list, one element per variant, each with
#'   `lambda_cov`, `alpha_cov`, `stages` (the stages it applies to) and
#'   `flag_seed_replicates` (logical);
#' * `seeds`: integer vector of replicate seeds;
#' * `production_seed`: the seed of the production fits;
#' * `resolutions`: a named list, one element per taxonomic resolution,
#'   each with `config_target_names` (one fitting-configuration target
#'   name per model family) and `control_record_ids` (may be empty).
#' @param verbose
#' Logical. If `TRUE` (default), a warning names the models that are left
#' out because of their selection status.
#' @return
#' A tibble with one row per refit and the columns of
#' [build_association_recovery_design()], with `n_seed_replicates` set to
#' the seed replicates the model has under its variant, plus
#' `resolution_id`, `n_taxa_source` (the number of taxa of the production
#' model) and `flag_variance_partition` (`TRUE` for every refit with the
#' production seed).
#' @details
#' For each resolution with at least one selected record, the function
#' calls [build_association_recovery_design()] unchanged with all variants
#' and seeds, and then keeps:
#' * rows of a variant only in the stages the variant applies to;
#' * seed-replicate rows only for variants with `flag_seed_replicates` and
#'   models with at least `min_n_taxa_seed_replicates` taxa;
#' * every control row.
#'
#' A record is selected when it is fitted, has the selection status
#' `"selected"`, the resolution, a `lambda_cov` above 0, at least
#' `min_n_taxa` taxa and an included stage. A model with another selection
#' status (for example `"selected_after_incomplete_unit_cv"`) cannot be
#' replicated by [fit_association_replicate_model()], so it is left out
#' and keeps its production fit; a warning names it.
#' A variant with a penalty (`lambda_cov` above 0) keeps the selected
#' penalty strength, so the function aborts when a selected model's
#' `lambda_cov` differs from it. It also aborts when no record is
#' selected at any resolution.
#' @seealso [build_association_recovery_design()],
#'   [fit_association_penalised_ridge_model()]
#' @examples
#' \dontrun{
#' build_association_penalised_ridge_design(
#'   data_source_records = data_association_matrix_records,
#'   list_config = load_active_config_value(
#'     base::c("penalised_ridge", "design")
#'   )
#' )
#' }
#' @export
build_association_penalised_ridge_design <- function(
  data_source_records,
  list_config,
  verbose = TRUE
) {
  assertthat::assert_that(
    assertthat::is.flag(verbose),
    !base::is.na(verbose),
    msg = "`verbose` must be TRUE or FALSE."
  )

  vec_required_columns <-
    base::c(
      "record_id",
      "model_family",
      "tier",
      "resolution_id",
      "record_status",
      "n_taxa",
      "lambda_cov",
      "selection_status"
    )

  assertthat::assert_that(
    base::is.data.frame(data_source_records) &&
      base::all(vec_required_columns %in% base::names(data_source_records)),
    msg = stringr::str_c(
      "`data_source_records` must be a data frame with at least the ",
      "columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  vec_required_elements <-
    base::c(
      "stages",
      "min_n_taxa",
      "min_n_taxa_seed_replicates",
      "variants",
      "seeds",
      "production_seed",
      "resolutions"
    )

  assertthat::assert_that(
    base::is.list(list_config) &&
      base::all(vec_required_elements %in% base::names(list_config)),
    msg = stringr::str_c(
      "`list_config` must hold ",
      stringr::str_c(vec_required_elements, collapse = ", "),
      "."
    )
  )

  list_variants <-
    purrr::chuck(list_config, "variants")

  list_resolutions <-
    purrr::chuck(list_config, "resolutions")

  assertthat::assert_that(
    base::is.list(list_variants) &&
      base::length(list_variants) > 0L &&
      !base::is.null(base::names(list_variants)),
    msg = "`variants` must be a non-empty named list."
  )

  assertthat::assert_that(
    base::is.list(list_resolutions) &&
      base::length(list_resolutions) > 0L &&
      !base::is.null(base::names(list_resolutions)),
    msg = "`resolutions` must be a non-empty named list."
  )

  vec_stages <-
    purrr::chuck(list_config, "stages")

  vec_stages_known <-
    base::c("temporal", "regional", "local")

  # A misspelt stage would drop refits without an error.
  vec_stages_configured <-
    list_variants |>
    purrr::map(.f = ~ purrr::chuck(.x, "stages")) |>
    base::unlist(use.names = FALSE) |>
    base::c(vec_stages)

  assertthat::assert_that(
    base::all(vec_stages_configured %in% vec_stages_known),
    msg = stringr::str_c(
      "The `stages` of the design and of every variant must be among ",
      stringr::str_c(vec_stages_known, collapse = ", "),
      "."
    )
  )

  min_n_taxa <-
    purrr::chuck(list_config, "min_n_taxa")

  min_n_taxa_seed_replicates <-
    purrr::chuck(list_config, "min_n_taxa_seed_replicates")

  assertthat::assert_that(
    assertthat::is.number(min_n_taxa),
    !base::is.na(min_n_taxa),
    msg = "`min_n_taxa` must be one number."
  )

  assertthat::assert_that(
    assertthat::is.number(min_n_taxa_seed_replicates),
    !base::is.na(min_n_taxa_seed_replicates),
    msg = "`min_n_taxa_seed_replicates` must be one number."
  )

  vec_record_ids_listed <-
    purrr::pluck(list_config, "record_ids", .default = NULL)

  data_variant_rules <-
    list_variants |>
    purrr::imap(
      .f = ~ tibble::tibble(
        regularization_variant = .y,
        lambda_cov_variant = base::as.numeric(
          purrr::chuck(.x, "lambda_cov")
        ),
        variant_stage = purrr::chuck(.x, "stages"),
        flag_seed_replicates = base::isTRUE(
          purrr::chuck(.x, "flag_seed_replicates")
        )
      )
    ) |>
    purrr::list_rbind()

  # The stages of the recovery design: temporal slices, and regional and
  #   local spatial units.
  data_records_penalised <-
    data_source_records |>
    tibble::as_tibble() |>
    dplyr::mutate(
      stage = dplyr::case_when(
        .data[["model_family"]] == "paleo_temporal" ~ "temporal",
        .data[["model_family"]] == "paleo_spatial" &
          .data[["tier"]] %in% base::c("regional", "local") ~
          .data[["tier"]],
        .default = NA_character_
      )
    ) |>
    dplyr::filter(
      .data[["record_status"]] == "fitted",
      .data[["lambda_cov"]] > 0,
      .data[["n_taxa"]] >= min_n_taxa,
      .data[["stage"]] %in% vec_stages,
      .data[["resolution_id"]] %in% base::names(list_resolutions),
      base::is.null(vec_record_ids_listed) |
        .data[["record_id"]] %in% vec_record_ids_listed
    )

  data_records_left_out <-
    data_records_penalised |>
    dplyr::filter(!.data[["selection_status"]] %in% "selected")

  if (
    verbose && base::nrow(data_records_left_out) > 0L
  ) {
    vec_labels_left_out <-
      stringr::str_c(
        dplyr::pull(data_records_left_out, "record_id"),
        " (",
        tidyr::replace_na(
          dplyr::pull(data_records_left_out, "selection_status"),
          "no selection status"
        ),
        ")"
      )

    cli::cli_warn(
      c(
        "{base::length(vec_labels_left_out)} penalised model{?s} {?is/are}
        not refitted and keep{?s/} the production fit.",
        "x" = "{vec_labels_left_out}"
      )
    )
  }

  data_records_selected <-
    data_records_penalised |>
    dplyr::filter(.data[["selection_status"]] == "selected")

  if (
    base::nrow(data_records_selected) == 0L
  ) {
    cli::cli_abort(
      c(
        "No record meets the selection of the ridge refits.",
        "i" = "Check the stages, the resolutions, `min_n_taxa` and the
        listed record IDs."
      )
    )
  }

  # A penalised variant keeps the selected penalty strength, so every
  #   selected model must have been penalised at that strength.
  vec_lambda_penalised <-
    data_variant_rules |>
    dplyr::filter(.data[["lambda_cov_variant"]] > 0) |>
    dplyr::pull("lambda_cov_variant") |>
    base::unique()

  vec_models_other_strength <-
    data_records_selected |>
    dplyr::filter(
      !(
        .data[["lambda_cov"]] |>
          purrr::map_lgl(
            .f = ~ base::all(base::abs(.x - vec_lambda_penalised) < 1e-12)
          )
      )
    ) |>
    dplyr::pull("record_id")

  if (
    base::length(vec_models_other_strength) > 0L
  ) {
    cli::cli_abort(
      c(
        "The penalty strength of {base::length(vec_models_other_strength)}
        selected model{?s} differs from the variant strength.",
        "x" = "{vec_models_other_strength}"
      )
    )
  }

  vec_control_ids <-
    list_resolutions |>
    purrr::map(
      .f = ~ base::as.character(purrr::chuck(.x, "control_record_ids"))
    ) |>
    base::unlist(use.names = FALSE)

  vec_controls_unselected <-
    base::setdiff(
      vec_control_ids,
      dplyr::pull(data_records_selected, "record_id")
    )

  if (
    base::length(vec_controls_unselected) > 0L
  ) {
    cli::cli_abort(
      c(
        "Every control must be a selected model.",
        "x" = "Not selected: {vec_controls_unselected}"
      )
    )
  }

  vec_resolutions_selected <-
    base::intersect(
      base::names(list_resolutions),
      dplyr::pull(data_records_selected, "resolution_id")
    )

  list_variants_recovery <-
    list_variants |>
    purrr::map(
      .f = ~ base::list(
        lambda_cov = purrr::chuck(.x, "lambda_cov"),
        alpha_cov = purrr::chuck(.x, "alpha_cov")
      )
    )

  # The recovery design of each resolution, with every variant and seed;
  #   the selection is limited to the records chosen above.
  data_design_all <-
    vec_resolutions_selected |>
    purrr::map(
      .f = ~ {
        sel_resolution_id <- .x

        list_resolution <-
          purrr::chuck(list_resolutions, sel_resolution_id)

        build_association_recovery_design(
          data_source_records = data_source_records,
          list_config = base::list(
            stages = vec_stages,
            selection = base::list(
              resolution_id = sel_resolution_id,
              min_n_taxa = min_n_taxa,
              record_ids = data_records_selected |>
                dplyr::filter(
                  .data[["resolution_id"]] == sel_resolution_id
                ) |>
                dplyr::pull("record_id")
            ),
            variants = list_variants_recovery,
            control_record_ids = base::as.character(
              purrr::chuck(list_resolution, "control_record_ids")
            ),
            seeds = purrr::chuck(list_config, "seeds"),
            production_seed = purrr::chuck(list_config, "production_seed"),
            config_target_names = purrr::chuck(
              list_resolution,
              "config_target_names"
            )
          )
        ) |>
          dplyr::mutate(resolution_id = sel_resolution_id)
      }
    ) |>
    purrr::list_rbind()

  data_models <-
    data_records_selected |>
    dplyr::select(
      source_model_id = "record_id",
      n_taxa_source = "n_taxa"
    )

  data_design_models <-
    data_design_all |>
    dplyr::left_join(
      data_models,
      by = dplyr::join_by("source_model_id"),
      relationship = "many-to-one"
    )

  data_variant_stages <-
    data_variant_rules |>
    dplyr::select(
      "regularization_variant",
      stage = "variant_stage",
      "flag_seed_replicates"
    )

  data_design_variants <-
    data_design_models |>
    dplyr::filter(.data[["regularization_variant"]] != "production") |>
    dplyr::inner_join(
      data_variant_stages,
      by = dplyr::join_by("regularization_variant", "stage"),
      relationship = "many-to-one"
    ) |>
    dplyr::filter(
      .data[["replicate_type"]] == "production_seed" |
        (
          .data[["flag_seed_replicates"]] &
            .data[["n_taxa_source"]] >=
              min_n_taxa_seed_replicates
        )
    ) |>
    dplyr::select(-"flag_seed_replicates")

  data_design_control <-
    data_design_models |>
    dplyr::filter(.data[["regularization_variant"]] == "production")

  res <-
    dplyr::bind_rows(data_design_variants, data_design_control) |>
    dplyr::mutate(
      n_seed_replicates = base::sum(.data[["replicate_type"]] == "seed"),
      .by = base::c("source_model_id", "regularization_variant")
    ) |>
    dplyr::mutate(
      flag_variance_partition =
        .data[["replicate_type"]] == "production_seed"
    )

  return(res)
}
