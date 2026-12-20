#' @title Build the Design of the Association Replicate Refits
#' @description
#' Turns the `association_ceiling` configuration into one row per refit of
#' a production model: one refit with the production seed, one per seed
#' replicate, and, for models marked for it, the taxon-subset refits.
#' @param list_config
#' A list with the elements:
#' * `models`: a named list, one element per production model, named with
#'   its `source_model_id`; each element holds `model_family`,
#'   `continent_id`, `tier`, `unit_id`, `age` (`NULL` for spatial models),
#'   `store_path`, `target_suffix`, `config_target_name`, `model_route`
#'   (`"main"` or `"low_coverage"`), `covariance_penalty`,
#'   `n_seed_replicates` and `flag_taxon_subsets`;
#' * `seeds`: integer vector of replicate seeds; a model with
#'   `n_seed_replicates = n` uses the first `n`;
#' * `production_seed`: the seed of the production fits;
#' * `taxon_subset`: a list with `fractions` (numeric, each between 0 and 1)
#'   and `seeds` (one seed per subset replicate and fraction).
#' @return
#' A tibble with one row per refit and the columns `replicate_id`,
#' `source_model_id`, `replicate_type` (`"production_seed"`, `"seed"` or
#' `"taxon_subset"`), `seed` (the fit seed), `subset_fraction`,
#' `subset_seed`, `model_family`, `continent_id`, `tier`, `unit_id`, `age`,
#' `covariance_penalty`, `model_route`, `store_path`, `target_suffix`,
#' `config_target_name`, `selection_target_name` and `model_target_name`.
#' @details
#' The replicate identifier is `<source_model_id>__seed_<seed>`,
#' `<source_model_id>__production_seed_<seed>` or
#' `<source_model_id>__subset_<percent>_<seed>`, with the subset fraction
#' as a three-digit percentage. A taxon-subset refit uses its subset seed
#' both for the draw of the taxa and for the fit. The replicate seeds, the
#' subset seeds and the production seed must all differ, so that no refit
#' repeats another.
#'
#' The model route names the production targets that are read: the main
#' route reads `data_sjsdm_regularization_selection_for_fit_<suffix>` and
#' `mod_jsdm_selected_<suffix>`; the low-coverage route (temporal slices
#' fitted without their own cross-validation, issue #231) reads
#' `data_low_coverage_regularization_selection_<suffix>` and
#' `mod_low_coverage_jsdm_selected_<suffix>`.
#' @seealso [fit_association_replicate_model()]
#' @examples
#' \dontrun{
#' build_association_replicate_design(
#'   list_config = load_active_config_value("association_ceiling")
#' )
#' }
#' @export
build_association_replicate_design <- function(list_config) {
  assertthat::assert_that(
    base::is.list(list_config),
    base::all(
      base::c("models", "seeds", "production_seed", "taxon_subset") %in%
        base::names(list_config)
    ),
    msg = stringr::str_c(
      "`list_config` must hold `models`, `seeds`, `production_seed` and ",
      "`taxon_subset`."
    )
  )

  list_models <-
    purrr::chuck(list_config, "models")

  assertthat::assert_that(
    base::is.list(list_models) &&
      base::length(list_models) > 0L &&
      !base::is.null(base::names(list_models)) &&
      base::all(base::nzchar(base::names(list_models))) &&
      base::anyDuplicated(base::names(list_models)) == 0L,
    msg = "`models` must be a non-empty list with unique names."
  )

  vec_seeds <-
    purrr::chuck(list_config, "seeds")

  production_seed <-
    purrr::chuck(list_config, "production_seed")

  vec_subset_fractions <-
    purrr::chuck(list_config, "taxon_subset", "fractions")

  vec_subset_seeds <-
    purrr::chuck(list_config, "taxon_subset", "seeds")

  assertthat::assert_that(
    base::is.numeric(vec_seeds) &&
      base::length(vec_seeds) > 0L &&
      !base::anyNA(vec_seeds),
    base::is.numeric(production_seed) &&
      base::length(production_seed) == 1L &&
      !base::is.na(production_seed),
    base::is.numeric(vec_subset_seeds) &&
      !base::anyNA(vec_subset_seeds),
    msg = "The `seeds`, `production_seed` and subset `seeds` must be numbers."
  )

  assertthat::assert_that(
    base::is.numeric(vec_subset_fractions) &&
      !base::anyNA(vec_subset_fractions) &&
      base::all(vec_subset_fractions > 0 & vec_subset_fractions < 1),
    msg = "The subset `fractions` must lie strictly between 0 and 1."
  )

  vec_all_seeds <-
    base::c(vec_seeds, production_seed, vec_subset_seeds)

  assertthat::assert_that(
    base::anyDuplicated(vec_all_seeds) == 0L,
    msg = stringr::str_c(
      "The replicate seeds, the subset seeds and the production seed must ",
      "be distinct."
    )
  )

  vec_required_model_fields <-
    base::c(
      "model_family",
      "continent_id",
      "tier",
      "unit_id",
      "store_path",
      "target_suffix",
      "config_target_name",
      "model_route",
      "covariance_penalty",
      "n_seed_replicates",
      "flag_taxon_subsets"
    )

  data_models <-
    list_models |>
    purrr::imap(
      .f = ~ {
        vec_missing_fields <-
          base::setdiff(vec_required_model_fields, base::names(.x))

        if (
          base::length(vec_missing_fields) > 0L
        ) {
          cli::cli_abort(
            c(
              "Model `{.y}` lacks the fields
              {.val {vec_missing_fields}}."
            )
          )
        }

        if (
          !purrr::chuck(.x, "model_route") %in%
            base::c("main", "low_coverage")
        ) {
          cli::cli_abort(
            c(
              "Model `{.y}` has the unknown route
              {.val {purrr::chuck(.x, 'model_route')}}.",
              "i" = "Use \"main\" or \"low_coverage\"."
            )
          )
        }

        if (
          purrr::chuck(.x, "n_seed_replicates") > base::length(vec_seeds)
        ) {
          cli::cli_abort(
            c(
              "Model `{.y}` asks for
              {purrr::chuck(.x, 'n_seed_replicates')} seed replicates,
              but only {base::length(vec_seeds)} seeds are configured."
            )
          )
        }

        tibble::tibble(
          source_model_id = .y,
          model_family = purrr::chuck(.x, "model_family"),
          continent_id = purrr::chuck(.x, "continent_id"),
          tier = purrr::chuck(.x, "tier"),
          unit_id = purrr::chuck(.x, "unit_id"),
          age = purrr::pluck(.x, "age", .default = NA_real_) |>
            base::as.numeric(),
          covariance_penalty = purrr::chuck(.x, "covariance_penalty"),
          store_path = purrr::chuck(.x, "store_path"),
          target_suffix = purrr::chuck(.x, "target_suffix"),
          config_target_name = purrr::chuck(.x, "config_target_name"),
          model_route = purrr::chuck(.x, "model_route"),
          n_seed_replicates = base::as.integer(
            purrr::chuck(.x, "n_seed_replicates")
          ),
          flag_taxon_subsets = base::isTRUE(
            purrr::chuck(.x, "flag_taxon_subsets")
          )
        )
      }
    ) |>
    purrr::list_rbind() |>
    dplyr::mutate(
      selection_target_name = dplyr::if_else(
        condition = .data[["model_route"]] == "main",
        true = "data_sjsdm_regularization_selection_for_fit_",
        false = "data_low_coverage_regularization_selection_"
      ) |>
        stringr::str_c(.data[["target_suffix"]]),
      model_target_name = dplyr::if_else(
        condition = .data[["model_route"]] == "main",
        true = "mod_jsdm_selected_",
        false = "mod_low_coverage_jsdm_selected_"
      ) |>
        stringr::str_c(.data[["target_suffix"]])
    )

  data_production_seed <-
    data_models |>
    dplyr::mutate(
      replicate_type = "production_seed",
      seed = base::as.integer(production_seed),
      subset_fraction = NA_real_,
      subset_seed = NA_integer_
    )

  data_seed <-
    data_models |>
    dplyr::mutate(
      seed = purrr::map(
        .x = .data[["n_seed_replicates"]],
        .f = ~ base::as.integer(vec_seeds[base::seq_len(.x)])
      )
    ) |>
    tidyr::unnest_longer(col = "seed") |>
    dplyr::mutate(
      replicate_type = "seed",
      subset_fraction = NA_real_,
      subset_seed = NA_integer_
    )

  data_subset <-
    data_models |>
    dplyr::filter(.data[["flag_taxon_subsets"]]) |>
    tidyr::expand_grid(
      subset_fraction = base::as.numeric(vec_subset_fractions),
      subset_seed = base::as.integer(vec_subset_seeds)
    ) |>
    dplyr::mutate(
      replicate_type = "taxon_subset",
      seed = .data[["subset_seed"]]
    )

  vec_replicate_type_order <-
    base::c("production_seed", "seed", "taxon_subset")

  res <-
    dplyr::bind_rows(data_production_seed, data_seed, data_subset) |>
    dplyr::mutate(
      replicate_id = dplyr::case_when(
        .data[["replicate_type"]] == "production_seed" ~ stringr::str_c(
          .data[["source_model_id"]],
          "__production_seed_",
          .data[["seed"]]
        ),
        .data[["replicate_type"]] == "seed" ~ stringr::str_c(
          .data[["source_model_id"]],
          "__seed_",
          .data[["seed"]]
        ),
        .default = stringr::str_c(
          .data[["source_model_id"]],
          "__subset_",
          base::sprintf(
            "%03d",
            base::as.integer(base::round(.data[["subset_fraction"]] * 100))
          ),
          "_",
          .data[["subset_seed"]]
        )
      ),
      source_model_order = base::match(
        .data[["source_model_id"]],
        base::names(list_models)
      ),
      replicate_type_order = base::match(
        .data[["replicate_type"]],
        vec_replicate_type_order
      )
    ) |>
    dplyr::arrange(
      .data[["source_model_order"]],
      .data[["replicate_type_order"]],
      .data[["subset_fraction"]],
      .data[["seed"]]
    ) |>
    dplyr::select(
      "replicate_id",
      "source_model_id",
      "replicate_type",
      "seed",
      "subset_fraction",
      "subset_seed",
      "model_family",
      "continent_id",
      "tier",
      "unit_id",
      "age",
      "covariance_penalty",
      "model_route",
      "store_path",
      "target_suffix",
      "config_target_name",
      "selection_target_name",
      "model_target_name"
    )

  return(res)
}
