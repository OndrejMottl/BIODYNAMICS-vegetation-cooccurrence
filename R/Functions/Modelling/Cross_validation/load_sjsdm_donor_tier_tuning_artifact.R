#' @title Load the Tier Artifact of a Donor Configuration Profile
#' @description
#' Reads the pooled tier regularization of another configuration profile,
#' for units whose own tier has no pooled artifact. The donor's target
#' store and tier identifier are read from the donor profile.
#' @param donor_profile
#' Character scalar naming the donor configuration profile, or `NULL` when
#' no donor is configured.
#' @param data_model_context
#' One-row model-context table of the receiving unit, with `tier_id`,
#' `taxonomic_resolution`, `response_family`, `predictor_structure`, and
#' `candidate_table_hash`.
#' @param config_file
#' Path to an existing project configuration file. Defaults to the root
#' `config.yml`.
#' @param read_target_function
#' Function. Injectable target reader passed to
#' [load_sjsdm_tier_tuning_artifact()]. Defaults to
#' [targets::tar_read_raw()].
#' @return
#' The donor's matching tier-artifact row, or the typed-empty table from
#' [build_sjsdm_empty_tier_regularization_selection()] when `donor_profile`
#' is `NULL`, the donor store is unavailable, or the donor has no artifact
#' for the receiving unit's context with the donor tier.
#' @details
#' The artifact is looked up in
#' `<donor target_store>/pipeline_sjsdm_tier_tuning` with the receiving
#' context whose `tier_id` is replaced by the donor's
#' `model_fitting.cross_validation.tier_id`. The other four context columns
#' must therefore match, so the donor's candidate table is the receiving
#' unit's candidate table.
#' A donor profile without `target_store` or
#' `model_fitting.cross_validation.tier_id` raises an error.
#' @seealso [load_sjsdm_tier_tuning_artifact()],
#'   [resolve_sjsdm_low_coverage_regularization()]
#' @examples
#' \dontrun{
#' load_sjsdm_donor_tier_tuning_artifact(
#'   donor_profile = "project_paleo_temporal_america",
#'   data_model_context = data_sjsdm_model_context
#' )
#' }
#' @export
load_sjsdm_donor_tier_tuning_artifact <- function(
    donor_profile = NULL,
    data_model_context = NULL,
    config_file = here::here("config.yml"),
    read_target_function = targets::tar_read_raw) {
  vec_context_columns <-
    base::c(
      "tier_id",
      "taxonomic_resolution",
      "response_family",
      "predictor_structure",
      "candidate_table_hash"
    )

  assertthat::assert_that(
    base::is.null(donor_profile) ||
      (
        assertthat::is.string(donor_profile) &&
          !base::is.na(donor_profile) &&
          base::nzchar(donor_profile)
      ),
    msg = "donor_profile must be NULL or one non-empty profile identifier."
  )

  assertthat::assert_that(
    base::is.data.frame(data_model_context),
    base::nrow(data_model_context) == 1L,
    base::all(
      vec_context_columns %in% base::colnames(data_model_context)
    ),
    msg = "data_model_context must contain one complete context row."
  )

  assertthat::assert_that(
    assertthat::is.string(config_file),
    base::file.exists(config_file),
    msg = "config_file must be the path of one existing configuration file."
  )

  assertthat::assert_that(
    base::is.function(read_target_function),
    msg = "read_target_function must be a function."
  )

  if (
    base::is.null(donor_profile)
  ) {
    res_empty <-
      build_sjsdm_empty_tier_regularization_selection()
    return(res_empty)
  }

  store_donor <-
    base::tryCatch(
      expr = load_config_value(
        config_id = donor_profile,
        value = "target_store",
        file = config_file
      ),
      error = function(condition) NULL
    )

  tier_id_donor <-
    base::tryCatch(
      expr = load_config_value(
        config_id = donor_profile,
        value = base::c("model_fitting", "cross_validation", "tier_id"),
        file = config_file
      ),
      error = function(condition) NULL
    )

  if (
    !assertthat::is.string(store_donor) ||
      !assertthat::is.string(tier_id_donor)
  ) {
    cli::cli_abort(
      message = base::c(
        "The donor profile {.val {donor_profile}} cannot lend its tier.",
        "i" = stringr::str_c(
          "It must define {.field target_store} and",
          " {.field model_fitting.cross_validation.tier_id}."
        )
      )
    )
  }

  data_model_context_donor <-
    data_model_context |>
    dplyr::mutate(tier_id = tier_id_donor)

  res <-
    load_sjsdm_tier_tuning_artifact(
      store_path = here::here(store_donor, "pipeline_sjsdm_tier_tuning"),
      data_model_context = data_model_context_donor,
      read_target_function = read_target_function
    )

  return(res)
}
