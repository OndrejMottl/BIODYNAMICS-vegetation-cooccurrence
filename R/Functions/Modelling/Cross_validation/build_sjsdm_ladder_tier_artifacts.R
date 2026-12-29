#' @title Build the Pooled Penalty Choice of the Ladder Search
#' @description
#' Chooses the common penalty strength for units that have too little data
#' for their own cross-validation, from units with few sites.
#' @param data_tuning_summary
#' Tuning summaries of the tier from [load_sjsdm_tuning_summaries()].
#' @param data_unit_sites
#' Number of sites per unit from [load_sjsdm_tuning_unit_sites()].
#' @param common_lambda_max
#' Largest strength that is tried on all three parts together.
#' @param n_sites_max,n_units_min
#' Rules of [select_sjsdm_pooled_ladder_units()].
#' @param created_at
#' Single POSIX date-time supplied by the pipeline.
#' @return
#' Named list as from [build_sjsdm_tier_tuning_artifacts()]. The column
#' `normalized_loss_equal_id` and the selection value hold the mean
#' relative loss, and `selection_metric` is `"mean_log_relative_loss"`.
#' @details
#' Units are selected separately for every model context (tier, resolution,
#' response, predictors, table of settings). The number of sites keeps
#' unlike units apart; the relative loss only prevents that a unit weighs
#' more because its losses are large.
#' @seealso [compute_sjsdm_relative_ladder_loss()]
#' @export
build_sjsdm_ladder_tier_artifacts <- function(
  data_tuning_summary,
  data_unit_sites,
  common_lambda_max,
  n_sites_max = 200,
  n_units_min = 3L,
  created_at
) {
  vec_unit_columns <-
    base::c("source_store", "resolution_id", "source_id")

  vec_context_columns <-
    base::c(
      "tier_id",
      "taxonomic_resolution",
      "response_family",
      "predictor_structure",
      "candidate_table_hash"
    )

  assertthat::assert_that(
    base::is.data.frame(data_tuning_summary) &&
      base::all(
        base::c(vec_unit_columns, vec_context_columns) %in% base::colnames(data_tuning_summary)
      ),
    base::is.data.frame(data_unit_sites) &&
      base::all(
        base::c(vec_unit_columns, "n_sites") %in%
          base::colnames(data_unit_sites)
      ),
    msg = "The tuning summaries or the numbers of sites are incomplete."
  )

  data_relative <-
    data_tuning_summary |>
    dplyr::group_by(dplyr::pick(dplyr::all_of(vec_context_columns))) |>
    dplyr::group_split() |>
    purrr::map(
      .f = ~ {
        data_group <-
          compute_sjsdm_relative_ladder_loss(
            data_tuning_summary = .x,
            common_lambda_max = common_lambda_max
          )

        vec_units <-
          data_unit_sites |>
          dplyr::semi_join(
            y = data_group,
            by = dplyr::join_by("source_store", "resolution_id", "source_id")
          ) |>
          select_sjsdm_pooled_ladder_units(
            n_sites_max = n_sites_max,
            n_units_min = n_units_min
          )

        dplyr::filter(
          data_group,
          .data[["source_id"]] %in% .env[["vec_units"]]
        )
      }
    ) |>
    purrr::list_rbind() |>
    dplyr::mutate(
      negative_log_likelihood_per_response = .data[["loss_relative"]]
    ) |>
    dplyr::select(-"loss_relative")

  assertthat::assert_that(
    base::nrow(data_relative) > 0L,
    msg = "No unit can decide the pooled penalty."
  )

  list_artifacts <-
    build_sjsdm_tier_tuning_artifacts(
      data_tuning_summary = data_relative,
      created_at = created_at
    )

  res <-
    list_artifacts |>
    purrr::map_at(
      .at = base::c("data_artifacts", "data_selection_sensitivity"),
      .f = ~ dplyr::mutate(
        .x,
        selection_metric = "mean_log_relative_loss"
      )
    )

  return(res)
}
