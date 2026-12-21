#' @title Summarise the Reproducibility Ceiling of Association Matrices
#' @description
#' Reduces the pairwise similarities of replicate fits to the
#' reproducibility ceiling of each group (a model, or a pool of models
#' such as the unpenalised slices of a continent): the median similarity
#' of two seed replicates of the same model, its spread, and two checks
#' against the production fit.
#' @param data_pair_similarity
#' A data frame with one row per pair of records of the same model and
#' the columns `record_id_1`, `record_id_2`, `method` and `similarity`
#' (for example from [compute_association_pair_similarity()]).
#' @param data_records
#' A data frame of replicate records with `record_id`, `replicate_type`
#' (`"seed"`, `"production"`, `"production_seed"` or `"taxon_subset"`),
#' `flag_converged` and every column in `vec_group_columns`.
#' @param vec_group_columns
#' Character vector of columns of `data_records` that define a group.
#' Default `"source_model_id"`.
#' @param threshold_sound,threshold_noise
#' Thresholds passed to [resolve_association_ceiling_band()].
#' @return
#' A tibble with one row per group and method and the columns
#' `n_seed_replicates` (converged seed replicates in the ceiling),
#' `n_seed_replicates_not_converged`, `n_pairs_ceiling`, `ceiling_median`,
#' `ceiling_lwr_50`, `ceiling_upr_50` (the interquartile range),
#' `ceiling_min`, `ceiling_max`,
#' `similarity_seed_vs_production_median` (seed replicates against the
#' production fit), `similarity_production_seed_check` (the refit with the
#' production seed against the production fit; the median over the
#' models of a pooled group; `NA` when absent) and `ceiling_band`.
#' @details
#' The ceiling uses only pairs of two converged seed replicates; a pair
#' with a replicate that did not converge is left out and the replicate is
#' counted in `n_seed_replicates_not_converged`. The refit with the
#' production seed is not part of the ceiling, so every model contributes
#' the same number of seeds; it measures whether the replicate refit
#' reproduces the stored production fit. Groups take their values from
#' the first record of each pair, as both records of a pair belong to the
#' same model. A group whose seed replicates give no pair of two
#' converged replicates is kept, with 0 pairs, `NA` ceilings and an `NA`
#' band, so that it is not lost from the summary.
#' @seealso [resolve_association_ceiling_band()],
#'   [compute_association_pair_similarity()]
#' @examples
#' \dontrun{
#' summarise_association_ceiling(
#'   data_pair_similarity = data_association_replicate_pairs,
#'   data_records = data_association_replicate_records
#' )
#' }
#' @export
summarise_association_ceiling <- function(
  data_pair_similarity,
  data_records,
  vec_group_columns = "source_model_id",
  threshold_sound = 0.85,
  threshold_noise = 0.65
) {
  assertthat::assert_that(
    base::is.data.frame(data_pair_similarity) &&
      base::all(
        base::c("record_id_1", "record_id_2", "method", "similarity") %in%
          base::names(data_pair_similarity)
      ),
    msg = stringr::str_c(
      "`data_pair_similarity` must hold `record_id_1`, `record_id_2`, ",
      "`method` and `similarity`."
    )
  )

  vec_record_columns <-
    base::c("record_id", "replicate_type", "flag_converged", vec_group_columns)

  assertthat::assert_that(
    base::is.character(vec_group_columns) &&
      base::length(vec_group_columns) > 0L,
    base::is.data.frame(data_records) &&
      base::all(vec_record_columns %in% base::names(data_records)),
    msg = stringr::str_c(
      "`data_records` must hold `record_id`, `replicate_type`, ",
      "`flag_converged` and the group columns."
    )
  )

  data_record_keys <-
    data_records |>
    dplyr::select(dplyr::all_of(base::unique(vec_record_columns)))

  data_pairs_typed <-
    data_pair_similarity |>
    dplyr::select("record_id_1", "record_id_2", "method", "similarity") |>
    dplyr::inner_join(
      data_record_keys,
      by = dplyr::join_by("record_id_1" == "record_id"),
      relationship = "many-to-one"
    ) |>
    dplyr::rename(
      replicate_type_1 = "replicate_type",
      flag_converged_1 = "flag_converged"
    ) |>
    dplyr::inner_join(
      data_record_keys |>
        dplyr::select("record_id", "replicate_type", "flag_converged"),
      by = dplyr::join_by("record_id_2" == "record_id"),
      relationship = "many-to-one"
    ) |>
    dplyr::rename(
      replicate_type_2 = "replicate_type",
      flag_converged_2 = "flag_converged"
    ) |>
    dplyr::mutate(
      flag_both_converged = .data[["flag_converged_1"]] &
        .data[["flag_converged_2"]],
      pair_type = dplyr::case_when(
        .data[["replicate_type_1"]] == "seed" &
          .data[["replicate_type_2"]] == "seed" ~ "seed_vs_seed",
        (.data[["replicate_type_1"]] == "production" &
          .data[["replicate_type_2"]] == "production_seed") |
          (.data[["replicate_type_1"]] == "production_seed" &
            .data[["replicate_type_2"]] == "production") ~
          "production_seed_check",
        (.data[["replicate_type_1"]] == "production" &
          .data[["replicate_type_2"]] == "seed") |
          (.data[["replicate_type_1"]] == "seed" &
            .data[["replicate_type_2"]] == "production") ~
          "seed_vs_production",
        .default = "other"
      )
    )

  data_ceiling <-
    data_pairs_typed |>
    dplyr::filter(
      .data[["pair_type"]] == "seed_vs_seed",
      .data[["flag_both_converged"]]
    ) |>
    dplyr::summarise(
      n_seed_replicates = dplyr::n_distinct(
        base::c(.data[["record_id_1"]], .data[["record_id_2"]])
      ),
      n_pairs_ceiling = dplyr::n(),
      ceiling_median = stats::median(.data[["similarity"]], na.rm = TRUE),
      ceiling_lwr_50 = stats::quantile(
        .data[["similarity"]],
        probs = 0.25,
        na.rm = TRUE,
        names = FALSE
      ),
      ceiling_upr_50 = stats::quantile(
        .data[["similarity"]],
        probs = 0.75,
        na.rm = TRUE,
        names = FALSE
      ),
      ceiling_min = base::min(.data[["similarity"]], na.rm = TRUE),
      ceiling_max = base::max(.data[["similarity"]], na.rm = TRUE),
      .by = dplyr::all_of(base::c(vec_group_columns, "method"))
    )

  data_not_converged <-
    data_records |>
    dplyr::filter(
      .data[["replicate_type"]] == "seed",
      !.data[["flag_converged"]]
    ) |>
    dplyr::count(
      dplyr::across(dplyr::all_of(vec_group_columns)),
      name = "n_seed_replicates_not_converged"
    )

  data_production_checks <-
    data_pairs_typed |>
    dplyr::summarise(
      similarity_seed_vs_production_median = stats::median(
        .data[["similarity"]][
          .data[["pair_type"]] == "seed_vs_production" &
            .data[["flag_both_converged"]]
        ]
      ),
      similarity_production_seed_check = stats::median(
        .data[["similarity"]][
          .data[["pair_type"]] == "production_seed_check"
        ]
      ),
      .by = dplyr::all_of(base::c(vec_group_columns, "method"))
    )

  # A full join keeps groups that have pairs but no converged seed pair.
  #   The join columns come from the caller, so `by` is a character
  #   vector rather than dplyr::join_by().
  res <-
    data_ceiling |>
    dplyr::full_join(
      data_production_checks,
      by = base::c(vec_group_columns, "method"),
      relationship = "one-to-one"
    ) |>
    dplyr::left_join(
      data_not_converged,
      by = vec_group_columns,
      relationship = "many-to-one"
    ) |>
    dplyr::mutate(
      n_seed_replicates = base::as.integer(
        dplyr::coalesce(.data[["n_seed_replicates"]], 0L)
      ),
      n_pairs_ceiling = base::as.integer(
        dplyr::coalesce(.data[["n_pairs_ceiling"]], 0L)
      ),
      n_seed_replicates_not_converged = base::as.integer(
        dplyr::coalesce(.data[["n_seed_replicates_not_converged"]], 0L)
      ),
      ceiling_band = resolve_association_ceiling_band(
        vec_ceiling = .data[["ceiling_median"]],
        threshold_sound = threshold_sound,
        threshold_noise = threshold_noise
      )
    ) |>
    dplyr::select(
      dplyr::all_of(vec_group_columns),
      "method",
      "n_seed_replicates",
      "n_seed_replicates_not_converged",
      "n_pairs_ceiling",
      "ceiling_median",
      "ceiling_lwr_50",
      "ceiling_upr_50",
      "ceiling_min",
      "ceiling_max",
      "similarity_seed_vs_production_median",
      "similarity_production_seed_check",
      "ceiling_band"
    )

  return(res)
}
