#' @title Build the Design of the Association Recovery Refits
#' @description
#' Selects the fitted production models whose residual covariance was
#' penalised and turns them into one row per recovery refit: for every
#' recovery variant, one refit with the production seed and one per seed
#' replicate. Pass-through controls add one refit with the production
#' regularisation and the production seed.
#' @param data_source_records
#' A data frame of association records, one row per production model,
#' with at least `record_id`, `model_family`, `continent_id`, `tier`,
#' `unit_id`, `age`, `resolution_id`, `model_source` (`"main"` or
#' `"low_coverage"`), `record_status`, `store_path`,
#' `related_target_suffix`, `regularization_target_name`,
#' `model_target_name`, `n_taxa` and `lambda_cov`.
#' @param list_config
#' A list with the elements:
#' * `stages`: character vector, the stages to include, from `"temporal"`,
#'   `"regional"` and `"local"`;
#' * `selection`: a list with `resolution_id` (character scalar),
#'   `min_n_taxa` (number) and, optionally, `record_ids` (character
#'   vector; when given, only these records are selected);
#' * `variants`: a named list, one element per recovery variant, each with
#'   `lambda_cov` (at least 0) and `alpha_cov` (0 to 1); the name
#'   `"production"` is reserved for the controls;
#' * `control_record_ids`: character vector of fitted records refitted as
#'   pass-through controls (may be empty);
#' * `seeds`: integer vector of replicate seeds;
#' * `production_seed`: the seed of the production fits;
#' * `config_target_names`: a named list giving, per model family, the
#'   name of the fitting-configuration target of its store.
#' @return
#' A tibble with one row per refit and the columns of
#' [build_association_replicate_design()] (`source_model_id` is the
#' `record_id` of the production model and `covariance_penalty` is
#' `"penalised"` for every selected model), plus `stage`,
#' `regularization_variant`, `lambda_cov_override` and
#' `alpha_cov_override`. Rows are ordered by stage, then model, variant,
#' refit type and seed.
#' @details
#' A record is selected when it is fitted, has the configured resolution,
#' a `lambda_cov` above 0 and at least `min_n_taxa` taxa, and belongs to an
#' included stage. The stage is `"temporal"` for the model family
#' `paleo_temporal` and the tier (`"regional"` or `"local"`) for the
#' family `paleo_spatial`; other records belong to no stage.
#'
#' The replicate identifier is
#' `<source_model_id>__<variant>__seed_<seed>` or
#' `<source_model_id>__<variant>__production_seed_<seed>`. A control has
#' the variant `"production"`, `NA` overrides and only the production-seed
#' refit; it is built whatever its penalty or stage.
#'
#' The function aborts when no record is selected, when a control record
#' is not among the fitted records, or when the selection or model target
#' derived from the route differs from the one the record names, because
#' the refit would then read a different target than the production model.
#' @seealso [build_association_replicate_design()],
#'   [fit_association_recovery_model()]
#' @examples
#' \dontrun{
#' build_association_recovery_design(
#'   data_source_records = data_association_matrix_records,
#'   list_config = load_active_config_value("association_recovery")
#' )
#' }
#' @export
build_association_recovery_design <- function(
  data_source_records,
  list_config
) {
  vec_required_columns <-
    base::c(
      "record_id",
      "model_family",
      "continent_id",
      "tier",
      "unit_id",
      "age",
      "resolution_id",
      "model_source",
      "record_status",
      "store_path",
      "related_target_suffix",
      "regularization_target_name",
      "model_target_name",
      "n_taxa",
      "lambda_cov"
    )

  assertthat::assert_that(
    base::is.data.frame(data_source_records) &&
      base::all(vec_required_columns %in% base::names(data_source_records)),
    msg = stringr::str_c(
      "`data_source_records` must be a data frame with the columns ",
      stringr::str_c(vec_required_columns, collapse = ", "),
      "."
    )
  )

  vec_required_elements <-
    base::c(
      "stages",
      "selection",
      "variants",
      "control_record_ids",
      "seeds",
      "production_seed",
      "config_target_names"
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

  vec_stages_known <-
    base::c("temporal", "regional", "local")

  vec_stages <-
    purrr::chuck(list_config, "stages")

  assertthat::assert_that(
    base::is.character(vec_stages) &&
      base::length(vec_stages) > 0L &&
      base::all(vec_stages %in% vec_stages_known),
    msg = stringr::str_c(
      "`stages` must name one or more of ",
      stringr::str_c(vec_stages_known, collapse = ", "),
      "."
    )
  )

  list_variants <-
    purrr::chuck(list_config, "variants")

  assertthat::assert_that(
    base::is.list(list_variants) &&
      base::length(list_variants) > 0L &&
      !base::is.null(base::names(list_variants)) &&
      base::all(base::nzchar(base::names(list_variants))) &&
      base::anyDuplicated(base::names(list_variants)) == 0L,
    msg = "`variants` must be a non-empty list with unique names."
  )

  assertthat::assert_that(
    !"production" %in% base::names(list_variants),
    msg = "The variant name \"production\" is reserved for the controls."
  )

  data_variants <-
    list_variants |>
    purrr::imap(
      .f = ~ tibble::tibble(
        regularization_variant = .y,
        lambda_cov_override = base::as.numeric(
          purrr::chuck(.x, "lambda_cov")
        ),
        alpha_cov_override = base::as.numeric(
          purrr::chuck(.x, "alpha_cov")
        )
      )
    ) |>
    purrr::list_rbind()

  assertthat::assert_that(
    base::all(
      base::is.finite(dplyr::pull(data_variants, "lambda_cov_override")) &
        dplyr::pull(data_variants, "lambda_cov_override") >= 0
    ),
    msg = "Every variant's `lambda_cov` must be a finite number of at least 0."
  )

  assertthat::assert_that(
    base::all(
      base::is.finite(dplyr::pull(data_variants, "alpha_cov_override")) &
        dplyr::pull(data_variants, "alpha_cov_override") >= 0 &
        dplyr::pull(data_variants, "alpha_cov_override") <= 1
    ),
    msg = "Every variant's `alpha_cov` must be a number between 0 and 1."
  )

  list_selection <-
    purrr::chuck(list_config, "selection")

  resolution_id_selected <-
    purrr::chuck(list_selection, "resolution_id")

  min_n_taxa <-
    purrr::chuck(list_selection, "min_n_taxa")

  vec_record_ids_listed <-
    purrr::pluck(list_selection, "record_ids", .default = NULL)

  vec_control_record_ids <-
    purrr::chuck(list_config, "control_record_ids") |>
    base::as.character()

  list_config_target_names <-
    purrr::chuck(list_config, "config_target_names")

  data_records_staged <-
    data_source_records |>
    tibble::as_tibble() |>
    dplyr::mutate(
      stage = dplyr::case_when(
        .data[["model_family"]] == "paleo_temporal" ~ "temporal",
        .data[["model_family"]] == "paleo_spatial" &
          .data[["tier"]] %in% base::c("regional", "local") ~
          .data[["tier"]],
        .default = NA_character_
      ),
      stage_order = base::match(.data[["stage"]], vec_stages_known)
    )

  data_records_fitted <-
    data_records_staged |>
    dplyr::filter(.data[["record_status"]] == "fitted")

  vec_controls_missing <-
    base::setdiff(
      vec_control_record_ids,
      dplyr::pull(data_records_fitted, "record_id")
    )

  if (
    base::length(vec_controls_missing) > 0L
  ) {
    cli::cli_abort(
      c(
        "The control record{?s} {.val {vec_controls_missing}} {?is/are} not
        among the fitted records."
      )
    )
  }

  data_records_selected <-
    data_records_fitted |>
    dplyr::filter(
      .data[["resolution_id"]] == resolution_id_selected,
      .data[["lambda_cov"]] > 0,
      .data[["n_taxa"]] >= min_n_taxa,
      .data[["stage"]] %in% vec_stages
    )

  data_records_listed <-
    if (
      base::is.null(vec_record_ids_listed)
    ) {
      data_records_selected
    } else {
      dplyr::filter(
        data_records_selected,
        .data[["record_id"]] %in% vec_record_ids_listed
      )
    }

  if (
    base::nrow(data_records_listed) == 0L
  ) {
    cli::cli_abort(
      c(
        "No record meets the recovery selection.",
        "i" = "Check the stages, the resolution, `min_n_taxa` and the
        listed record IDs."
      )
    )
  }

  data_records_controls <-
    data_records_fitted |>
    dplyr::filter(.data[["record_id"]] %in% vec_control_record_ids)

  vec_families_missing <-
    base::setdiff(
      base::unique(
        dplyr::pull(
          dplyr::bind_rows(data_records_listed, data_records_controls),
          "model_family"
        )
      ),
      base::names(list_config_target_names)
    )

  if (
    base::length(vec_families_missing) > 0L
  ) {
    cli::cli_abort(
      c(
        "`config_target_names` has no entry for the model famil{?y/ies}
        {.val {vec_families_missing}}."
      )
    )
  }

  list_replicate_config <-
    base::list(
      seeds = purrr::chuck(list_config, "seeds"),
      production_seed = purrr::chuck(list_config, "production_seed"),
      taxon_subset = base::list(fractions = 0.5, seeds = base::integer())
    )

  # The replicate design of the selected models (production seed and seed
  #   replicates) and of the controls (production seed only), with the
  #   identifiers and target names of the reproducibility-ceiling refits.
  data_design_base <-
    base::list(
      selected = data_records_listed |>
        dplyr::arrange(
          .data[["stage_order"]],
          .data[["continent_id"]],
          .data[["age"]],
          .data[["unit_id"]]
        ),
      control = data_records_controls
    ) |>
    purrr::imap(
      .f = ~ {
        if (
          base::nrow(.x) == 0L
        ) {
          return(NULL)
        }

        list_models <-
          .x |>
          dplyr::mutate(
            config_target_name = base::unlist(
              list_config_target_names[.data[["model_family"]]],
              use.names = FALSE
            )
          ) |>
          dplyr::select(
            "record_id",
            "model_family",
            "continent_id",
            "tier",
            "unit_id",
            "age",
            "store_path",
            target_suffix = "related_target_suffix",
            "config_target_name",
            model_route = "model_source"
          ) |>
          dplyr::mutate(
            covariance_penalty = "penalised",
            n_seed_replicates = base::length(
              purrr::chuck(list_config, "seeds")
            ),
            flag_taxon_subsets = FALSE
          ) |>
          base::split(f = ~record_id) |>
          purrr::map(
            .f = ~ base::as.list(dplyr::select(.x, -"record_id"))
          )

        list_models_ordered <-
          list_models[dplyr::pull(.x, "record_id")]

        data_design_type <-
          build_association_replicate_design(
            list_config = base::c(
              base::list(models = list_models_ordered),
              list_replicate_config
            )
          ) |>
          dplyr::mutate(design_part = .y)

        return(data_design_type)
      }
    ) |>
    purrr::list_rbind()

  data_records_keys <-
    dplyr::bind_rows(data_records_listed, data_records_controls) |>
    dplyr::select(
      source_model_id = "record_id",
      "stage",
      "stage_order",
      record_selection_target = "regularization_target_name",
      record_model_target = "model_target_name"
    ) |>
    dplyr::distinct()

  data_design_keyed <-
    data_design_base |>
    dplyr::left_join(
      data_records_keys,
      by = dplyr::join_by("source_model_id"),
      relationship = "many-to-one"
    )

  vec_models_mismatched <-
    data_design_keyed |>
    dplyr::filter(
      .data[["selection_target_name"]] != .data[["record_selection_target"]] |
        .data[["model_target_name"]] != .data[["record_model_target"]]
    ) |>
    dplyr::pull("source_model_id") |>
    base::unique()

  if (
    base::length(vec_models_mismatched) > 0L
  ) {
    cli::cli_abort(
      c(
        "The targets derived from the route differ from those the record
        names for {base::length(vec_models_mismatched)}
        model{?s}.",
        "x" = "{vec_models_mismatched}"
      )
    )
  }

  data_design_selected <-
    data_design_keyed |>
    dplyr::filter(.data[["design_part"]] == "selected") |>
    tidyr::expand_grid(data_variants)

  data_design_control <-
    data_design_keyed |>
    dplyr::filter(
      .data[["design_part"]] == "control",
      .data[["replicate_type"]] == "production_seed"
    ) |>
    dplyr::mutate(
      regularization_variant = "production",
      lambda_cov_override = NA_real_,
      alpha_cov_override = NA_real_
    )

  vec_variant_order <-
    base::c(dplyr::pull(data_variants, "regularization_variant"), "production")

  vec_replicate_type_order <-
    base::c("production_seed", "seed")

  res <-
    dplyr::bind_rows(data_design_selected, data_design_control) |>
    dplyr::mutate(
      replicate_id = stringr::str_c(
        .data[["source_model_id"]],
        "__",
        .data[["regularization_variant"]],
        "__",
        stringr::str_sub(
          .data[["replicate_id"]],
          start = stringr::str_length(.data[["source_model_id"]]) + 3L
        )
      ),
      model_order = base::match(
        .data[["source_model_id"]],
        base::unique(.data[["source_model_id"]])
      ),
      variant_order = base::match(
        .data[["regularization_variant"]],
        vec_variant_order
      ),
      replicate_type_order = base::match(
        .data[["replicate_type"]],
        vec_replicate_type_order
      )
    ) |>
    dplyr::arrange(
      .data[["stage_order"]],
      .data[["model_order"]],
      .data[["variant_order"]],
      .data[["replicate_type_order"]],
      .data[["seed"]]
    ) |>
    dplyr::select(
      -"design_part",
      -"stage_order",
      -"record_selection_target",
      -"record_model_target",
      -"model_order",
      -"variant_order",
      -"replicate_type_order"
    )

  assertthat::assert_that(
    base::anyDuplicated(dplyr::pull(res, "replicate_id")) == 0L,
    msg = "The recovery design holds duplicated replicate identifiers."
  )

  return(res)
}
