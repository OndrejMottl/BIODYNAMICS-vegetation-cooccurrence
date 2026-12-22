# A recovery configuration for the source-record fixture: all three stages,
#   two variants, two replicate seeds and one pass-through control
build_association_recovery_config_fixture <- function() {
  res <-
    base::list(
      stages = base::c("temporal", "regional", "local"),
      selection = base::list(
        resolution_id = "genus",
        min_n_taxa = 10L
      ),
      variants = base::list(
        no_penalty = base::list(lambda_cov = 0, alpha_cov = 0.5),
        ridge = base::list(lambda_cov = 0.1, alpha_cov = 1)
      ),
      control_record_ids = "paleo_temporal__europe__genus__timeslice_14000",
      seeds = base::c(11L, 12L),
      production_seed = 10L,
      config_target_names = base::list(
        paleo_temporal = "config_model_fitting",
        paleo_spatial = "config_model_fitting_genus"
      )
    )

  return(res)
}
