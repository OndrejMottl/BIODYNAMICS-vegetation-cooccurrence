# A design configuration of the ridge refits for the recovery source-record
#   fixture: all three stages, every penalised model, a ridge variant with
#   two replicate seeds for models with at least 10 taxa, a no-penalty
#   variant for the temporal stage only, genus and family resolutions and
#   one pass-through control
build_association_penalised_ridge_config_fixture <- function() {
  res <-
    base::list(
      stages = base::c("temporal", "regional", "local"),
      min_n_taxa = 1L,
      min_n_taxa_seed_replicates = 10L,
      variants = base::list(
        ridge = base::list(
          lambda_cov = 0.1,
          alpha_cov = 1,
          stages = base::c("temporal", "regional", "local"),
          flag_seed_replicates = TRUE
        ),
        no_penalty = base::list(
          lambda_cov = 0,
          alpha_cov = 0.5,
          stages = "temporal",
          flag_seed_replicates = FALSE
        )
      ),
      seeds = base::c(11L, 12L),
      production_seed = 10L,
      resolutions = base::list(
        genus = base::list(
          config_target_names = base::list(
            paleo_temporal = "config_model_fitting",
            paleo_spatial = "config_model_fitting_genus"
          ),
          control_record_ids =
            "paleo_temporal__europe__genus__timeslice_14000"
        ),
        family = base::list(
          config_target_names = base::list(
            paleo_spatial = "config_model_fitting_family"
          ),
          control_record_ids = base::character()
        )
      )
    )

  return(res)
}
